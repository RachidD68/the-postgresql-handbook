<#
ch20-failover-drill.ps1 - Chapter 20's manual failover, end to end.

Runs on the `db` service and the `replica` compose profile:

  setup     open pg_hba.conf for replication, start the standby
  failover  kill the primary, promote the standby, reconnect a client
  rejoin    bring the old primary back as a standby with pg_rewind
  failback  switch back, so `db` is the primary again, and remove the standby

    tools\ch20-failover-drill.ps1                  # all four, in order
    tools\ch20-failover-drill.ps1 -Step failover   # one at a time

Between `failover` and `failback` the server on port 5432 is down or read-only,
so finish the drill before you go back to the listings. If a step fails halfway
and you would rather start over than debug, `docker compose down -v` followed by
`docker compose up -d` and scripts\reset-to-chapter.ps1 rebuilds everything.

The password is taken from $env:POSTGRES_PASSWORD, or `lumina` when it is unset.
#>
param(
    [ValidateSet('all', 'setup', 'failover', 'rejoin', 'failback')]
    [string]$Step = 'all',
    [string]$ComposeFile = (Join-Path (Split-Path $PSScriptRoot -Parent) 'docker-compose.yml'),
    [string]$Project = '',
    [string]$ReplicaVolume = 'lumina-replica-data'
)

$ErrorActionPreference = 'Stop'
$password = if ($env:POSTGRES_PASSWORD) { $env:POSTGRES_PASSWORD } else { 'lumina' }
$pgdata = '/var/lib/postgresql/19/docker'

$base = @('compose', '-f', $ComposeFile)
if ($Project) { $base += @('-p', $Project) }

# Print a docker compose command the way you would type it, then run it.
function Invoke-Compose {
    $shown = ($args | ForEach-Object {
        if ("$_" -match '\$') { "'$_'" } elseif ("$_" -match '\s') { "`"$_`"" } else { "$_" }
    }) -join ' '
    Write-Host "`n> docker compose $shown" -ForegroundColor Cyan
    & docker @base @args
    if ($LASTEXITCODE -ne 0) { throw "docker compose $shown failed (exit $LASTEXITCODE)" }
}

function Wait-Ready([string]$service) {
    foreach ($i in 1..60) {
        & docker @base exec -T $service pg_isready -U postgres -q
        if ($LASTEXITCODE -eq 0) { return }
        Start-Sleep -Seconds 1
    }
    throw "$service did not accept connections within 60 s"
}

function Invoke-Sql([string]$service, [string]$sql) {
    Invoke-Compose exec -T $service psql -U postgres -d lumina -c $sql
}

function Step-Setup {
    Write-Host "`n== setup: let a standby in, then start it ==" -ForegroundColor Yellow
    # Append the replication line once; a second run finds it and does nothing.
    Invoke-Compose exec -T db bash -c ('grep -q ^host.replication.all.all $PGDATA/pg_hba.conf || ' +
        'echo host replication all all scram-sha-256 >> $PGDATA/pg_hba.conf')
    Invoke-Sql db 'SELECT pg_reload_conf()'
    Invoke-Compose --profile replica up -d --wait replica
    Start-Sleep -Seconds 2
    Invoke-Sql db 'SELECT application_name, state, replay_lag FROM pg_stat_replication'
}

function Step-Failover {
    Write-Host "`n== failover: the primary dies, the standby takes over ==" -ForegroundColor Yellow
    Invoke-Compose kill db
    Invoke-Sql replica 'SELECT pg_promote()'
    Invoke-Sql replica 'SELECT pg_is_in_recovery(), pg_walfile_name(pg_current_wal_lsn())'
    # A client that lists both hosts finds whichever one accepts writes.
    Invoke-Compose exec -T replica psql `
        'host=db,replica dbname=lumina user=postgres target_session_attrs=read-write' `
        -c 'SELECT inet_server_addr(), pg_is_in_recovery()'
}

function Step-Rejoin {
    Write-Host "`n== rejoin: the old primary comes back, and must not stay a primary ==" -ForegroundColor Yellow
    Invoke-Compose start db
    Wait-Ready db
    # It still believes it is the primary, and it takes a write nobody else will see.
    Invoke-Sql db "UPDATE lumina.ticket SET subject = 'Written to the wrong primary' WHERE id = 1"
    Invoke-Compose stop db
    # The new primary keeps WAL for its new standby in a slot of the same name.
    Invoke-Sql replica "SELECT pg_create_physical_replication_slot('standby_a')"
    Invoke-Compose run --rm --no-deps --user postgres `
        -e PGUSER=postgres -e "PGPASSWORD=$password" -e PGDATABASE=postgres `
        db pg_rewind -D $pgdata --source-server=host=replica -R -P
    Invoke-Compose start db
    Wait-Ready db
    Start-Sleep -Seconds 3
    Invoke-Sql replica 'SELECT application_name, state FROM pg_stat_replication'
    Invoke-Sql db 'SELECT pg_is_in_recovery(), subject FROM lumina.ticket WHERE id = 1'
}

# Run a query on a service and return its single value, without echoing it.
function Get-Scalar([string]$service, [string]$sql) {
    $value = & docker @base exec -T $service psql -U postgres -d lumina -qAt -c $sql
    if ($LASTEXITCODE -ne 0) { throw "query on $service failed: $sql" }
    return "$value".Trim()
}

function Step-Failback {
    Write-Host "`n== failback: a planned switch, so nothing is lost ==" -ForegroundColor Yellow
    # "Nothing is lost" has a precondition: the standby must be connected and
    # streaming when the primary stops. Check before stopping anything.
    $streaming = Get-Scalar replica "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming'"
    if ($streaming -ne '1') {
        throw "db is not streaming from replica (found $streaming standbys); a switch now could lose commits. Nothing was stopped."
    }
    # A clean stop sends the standby every last byte of WAL before it exits.
    Invoke-Compose stop replica
    # Proof, before anything is promoted or deleted: the stopped server's final
    # checkpoint must be inside the WAL that db has received.
    $control = & docker @base run --rm --no-deps --user postgres replica "pg_controldata -D $pgdata"
    if ($LASTEXITCODE -ne 0) { throw 'pg_controldata on the stopped primary failed' }
    $state = ($control | Select-String 'Database cluster state:\s+(.+)$').Matches[0].Groups[1].Value.Trim()
    $checkpoint = ($control | Select-String 'Latest checkpoint location:\s+(\S+)').Matches[0].Groups[1].Value
    $received = Get-Scalar db 'SELECT pg_last_wal_receive_lsn()'
    $caughtUp = Get-Scalar db "SELECT pg_last_wal_receive_lsn() > '$checkpoint'::pg_lsn"
    Write-Host "`nold primary: $state, final checkpoint at $checkpoint; db has received up to $received"
    if ($state -ne 'shut down' -or $caughtUp -ne 't') {
        throw "db has not received the old primary's final checkpoint. Nothing was promoted or deleted: start replica again (docker compose --profile replica start replica) and retry."
    }
    Invoke-Sql db 'SELECT pg_promote()'
    Invoke-Sql db 'SELECT pg_is_in_recovery(), pg_walfile_name(pg_current_wal_lsn())'
    # The old standby is now a timeline behind. Remove it; `setup` builds a new one.
    Invoke-Compose rm -sf replica
    Write-Host "`n> docker volume rm $ReplicaVolume" -ForegroundColor Cyan
    & docker volume rm $ReplicaVolume
    Invoke-Compose exec -T db psql -U postgres -c 'ALTER SYSTEM RESET primary_conninfo' `
        -c 'ALTER SYSTEM RESET primary_slot_name' -c 'SELECT pg_reload_conf()'
    Invoke-Sql db 'SELECT slot_name, active FROM pg_replication_slots'
}

switch ($Step) {
    'setup'    { Step-Setup }
    'failover' { Step-Failover }
    'rejoin'   { Step-Rejoin }
    'failback' { Step-Failback }
    'all'      { Step-Setup; Step-Failover; Step-Rejoin; Step-Failback }
}
