<#
.SYNOPSIS
    Chapter 18's point-in-time recovery drill, end to end, on throwaway containers.

.DESCRIPTION
    Builds a small archiving server, takes a base backup, makes a mistake at a
    known time, and restores a second server to the moment before it:

      1. start <Name> with archive_mode = on and the chapter's archive_command
      2. create drill_ticket (1,000 rows); pg_basebackup; pg_verifybackup
      3. 500 more rows AFTER the backup (they exist only in the WAL)
      4. note the time, then DELETE without a WHERE; switch WAL so the segment
         holding the mistake reaches the archive
      5. stop <Name>; copy the base backup into a fresh data directory, add
         restore_command + recovery_target_time, create recovery.signal
      6. start <Name>-restore: it replays the archive and pauses at the target
      7. check the rows are back (1,500), then pg_promote() onto timeline 2

    Nothing here touches the book's own lumina-db container or its volume. The
    image is read from docker-compose.yml, so the drill runs on the same pinned
    build as every other listing.

.PARAMETER Name
    Prefix for the two containers and two volumes the drill creates.

.PARAMETER Incremental
    Also take an incremental backup after step 3 (with 250 further rows after
    it), and restore with pg_combinebackup instead of a plain copy. Expect
    1,750 rows.

.PARAMETER NoPromote
    Stop after step 6 and leave the restored server paused in recovery, so you
    can inspect it and run pg_promote() yourself.

.PARAMETER Cleanup
    Remove the drill's containers and volumes, then exit.

.EXAMPLE
    .\tools\ch18-pitr-drill.ps1
    .\tools\ch18-pitr-drill.ps1 -Incremental
    .\tools\ch18-pitr-drill.ps1 -NoPromote
    .\tools\ch18-pitr-drill.ps1 -Cleanup
#>
[CmdletBinding()]
param(
    [string]$Name = 'lumina-pitr',
    [switch]$Incremental,
    [switch]$NoPromote,
    [switch]$Cleanup
)

$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$compose = Get-Content (Join-Path $repo 'docker-compose.yml') -Raw
if ($compose -notmatch 'image:\s*(pgvector/pgvector\S+)') {
    throw 'Could not read the database image from docker-compose.yml.'
}
$image = $Matches[1]

$primary = $Name
$restore = "$Name-restore"
$backups = "$Name-backups"     # /backups: base backup(s) and the WAL archive
$restored = "$Name-restored"   # the restored server's data directory

function Assert-Ok([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)." }
}

function Invoke-Sql([string]$Container, [string]$Sql) {
    $out = docker exec $Container psql -U postgres -X -q -A -t -v ON_ERROR_STOP=1 -c $Sql
    Assert-Ok "psql on $Container"
    return ("$out").Trim()
}

function Wait-Until([string]$What, [scriptblock]$Test) {
    foreach ($i in 1..60) {
        if (& $Test) { return }
        Start-Sleep -Seconds 1
    }
    throw "Timed out waiting for $What."
}

function Wait-Ready([string]$Container) {
    # Over TCP, not the socket: the image's first start runs a temporary,
    # socket-only server during initdb, and that one must not count as ready.
    Wait-Until "$Container to accept connections" {
        docker exec $Container pg_isready -q -h 127.0.0.1
        $LASTEXITCODE -eq 0
    }
}

function Remove-Drill {
    $ErrorActionPreference = 'Continue'
    docker rm -f -v $primary $restore 2>$null | Out-Null
    docker volume rm $backups $restored 2>$null | Out-Null
}

if ($Cleanup) {
    Remove-Drill
    Write-Host "Removed $primary, $restore and their volumes."
    exit 0
}

Remove-Drill   # a re-run starts clean
$ErrorActionPreference = 'Stop'

# -- 1. An archiving server ----------------------------------------------
Write-Host "[1/7] Starting $primary with WAL archiving on ..."
docker run -d --name $primary -e POSTGRES_PASSWORD=lumina `
    -v "${backups}:/backups" $image `
    postgres -c archive_mode=on -c summarize_wal=on `
    -c 'archive_command=test ! -f /backups/wal/%f && cp %p /backups/wal/%f' | Out-Null
Assert-Ok 'docker run'
# The volume arrives owned by root; the server runs as postgres.
docker exec -u root $primary sh -c 'mkdir -p /backups/wal && chown -R postgres:postgres /backups'
Assert-Ok 'preparing /backups'
Wait-Ready $primary

# -- 2. Data, then the base backup ---------------------------------------
Write-Host '[2/7] Creating drill_ticket (1,000 rows) and taking the base backup ...'
Invoke-Sql $primary 'CREATE TABLE drill_ticket (id integer PRIMARY KEY, subject text NOT NULL)' | Out-Null
Invoke-Sql $primary "INSERT INTO drill_ticket (id, subject) SELECT n, 'ticket ' || n FROM generate_series(1, 1000) AS n" | Out-Null
docker exec -u postgres $primary pg_basebackup -D /backups/base -Xs -c fast
Assert-Ok 'pg_basebackup'
docker exec -u postgres $primary pg_verifybackup /backups/base
Assert-Ok 'pg_verifybackup'

# -- 3. Work that exists only in the WAL ---------------------------------
Write-Host '[3/7] Adding 500 rows after the backup ...'
Invoke-Sql $primary "INSERT INTO drill_ticket (id, subject) SELECT n, 'ticket ' || n FROM generate_series(1001, 1500) AS n" | Out-Null
$expectedRows = 1500

if ($Incremental) {
    Write-Host '      -Incremental: incremental backup, then 250 more rows ...'
    docker exec -u postgres $primary pg_basebackup -D /backups/incr -Xs -c fast `
        --incremental=/backups/base/backup_manifest
    Assert-Ok 'pg_basebackup --incremental'
    docker exec -u postgres $primary pg_verifybackup /backups/incr
    Assert-Ok 'pg_verifybackup (incremental)'
    Invoke-Sql $primary "INSERT INTO drill_ticket (id, subject) SELECT n, 'ticket ' || n FROM generate_series(1501, 1750) AS n" | Out-Null
    $expectedRows = 1750
}

# -- 4. The mistake, at a known time -------------------------------------
$target = Invoke-Sql $primary 'SELECT clock_timestamp()'
Start-Sleep -Seconds 2
Write-Host "[4/7] Last good moment: $target. Now the mistake: DELETE FROM drill_ticket;"
Invoke-Sql $primary 'DELETE FROM drill_ticket' | Out-Null
Write-Host "      rows left on the server: $(Invoke-Sql $primary 'SELECT count(*) FROM drill_ticket')"
# Recovery can only replay what was archived: close the current segment and
# wait for it to land.
$segment = Invoke-Sql $primary 'SELECT pg_walfile_name(pg_switch_wal())'
Wait-Until "segment $segment to be archived" {
    docker exec $primary test -f "/backups/wal/$segment"
    $LASTEXITCODE -eq 0
}
Write-Host "      archived through $segment"

# -- 5. Build the restored data directory --------------------------------
Write-Host "[5/7] Stopping $primary and restoring the base backup into a new data directory ..."
docker stop $primary | Out-Null
Assert-Ok 'docker stop'

$copy = if ($Incremental) {
    'pg_combinebackup /backups/base /backups/incr -o $PGDATA'
} else {
    'mkdir -p $PGDATA && cp -a /backups/base/. $PGDATA/'
}
# A one-shot container fills the new volume. $1 and $2 are the two recovery
# settings (echo keeps their single quotes); the last step hands the directory
# to the postgres user, as the server insists.
$prepare = $copy + ' && echo $1 >> $PGDATA/postgresql.auto.conf' +
    ' && echo $2 >> $PGDATA/postgresql.auto.conf' +
    ' && touch $PGDATA/recovery.signal' +
    ' && chown -R postgres:postgres /var/lib/postgresql && chmod 700 $PGDATA'
docker run --rm -v "${restored}:/var/lib/postgresql" -v "${backups}:/backups" $image `
    sh -c $prepare sh `
    "restore_command = 'cp /backups/wal/%f %p'" `
    "recovery_target_time = '$target'"
Assert-Ok 'preparing the restored data directory'

# -- 6. Recover ----------------------------------------------------------
Write-Host "[6/7] Starting ${restore}: replaying the archive up to $target ..."
docker run -d --name $restore -e POSTGRES_PASSWORD=lumina `
    -v "${restored}:/var/lib/postgresql" -v "${backups}:/backups" $image | Out-Null
Assert-Ok 'docker run'
Wait-Ready $restore
Wait-Until 'recovery to pause at the target' {
    (Invoke-Sql $restore 'SELECT pg_get_wal_replay_pause_state()') -eq 'paused'
}
$rows = Invoke-Sql $restore 'SELECT count(*) FROM drill_ticket'
Write-Host "      paused at the target; rows on the restored server: $rows"
if ([int]$rows -ne $expectedRows) { throw "Expected $expectedRows rows, found $rows. The drill FAILED." }

# -- 7. Promote ----------------------------------------------------------
if ($NoPromote) {
    Write-Host ''
    Write-Host "Stopped before step 7: $restore is paused in recovery, read-only, with $rows rows."
    Write-Host "Finish by hand:  docker exec -it $restore psql -U postgres"
    Write-Host '                 SELECT pg_promote();'
    exit 0
}
Write-Host '[7/7] The data is right. Promoting ...'
Invoke-Sql $restore 'SELECT pg_promote()' | Out-Null
$walFile = Invoke-Sql $restore 'SELECT pg_walfile_name(pg_current_wal_lsn())'
$timeline = [int]$walFile.Substring(0, 8)   # the first eight hex digits of a WAL file name
Write-Host "      in recovery: $(Invoke-Sql $restore 'SELECT pg_is_in_recovery()'); now writing WAL file $walFile"
Invoke-Sql $restore "INSERT INTO drill_ticket (id, subject) VALUES (9999, 'written after the restore')" | Out-Null

Write-Host ''
Write-Host "Drill passed: $rows rows recovered to $target, and $restore accepts writes on timeline $timeline."
Write-Host "Look around with:  docker exec -it $restore psql -U postgres"
Write-Host "Clean up with:     .\tools\ch18-pitr-drill.ps1 -Name $Name -Cleanup"
