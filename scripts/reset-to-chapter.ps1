<#
.SYNOPSIS
    Reset the lumina database to the exact state a given chapter expects.

.DESCRIPTION
    ENTRY-STATE SEMANTICS: -Chapter N produces the state you need to BEGIN
    chapter N, so a chapter's own DDL runs as its listings, not as pre-applied
    state. The core schema is Chapter 2's work product - it exists from
    Chapter 3 onward. Migrations apply when their chapter is STRICTLY BELOW N.
    One exception: Chapter 23's migration (pgvector + kb_article) IS pre-applied
    at N=23, because its embedded corpus cannot be a listing.

    CONNECTION: uses a psql found on this machine (or $env:PSQL) via the
    standard libpq variables (PGHOST, PGPORT, PGUSER, PGPASSWORD; defaults
    localhost:5432 as postgres). If no host psql exists, it falls back to
    running psql INSIDE the book's Docker container (lumina-db) - so a
    Docker-only reader needs nothing installed beyond Docker itself.

.PARAMETER Chapter
    Target chapter state, 1-23. Default 23 (everything).

.PARAMETER Bulk
    Force-load seed-bulk.sql even below Chapter 15 (it loads automatically at 15+).

.PARAMETER Force
    Proceed even though the server holds databases other than lumina,
    lumina_replica and postgres. Only Lumina's databases, roles (lumina_api,
    lumina_app, lumina_readonly, support_agent), subscriptions and logical
    slots are ever removed; -Force just skips the safety stop.

.EXAMPLE
    .\reset-to-chapter.ps1 -Chapter 9
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 23)]
    [int]$Chapter = 23,
    [switch]$Bulk,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

# -- Locate a way to run psql: host binary, or the book's container ----
$psql = $env:PSQL
if (-not $psql) {
    $candidates = @(
        'C:\Program Files\PostgreSQL\19\bin\psql.exe',
        'C:\Program Files\PostgreSQL\18\bin\psql.exe',
        (Get-Command psql -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    )
    $psql = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}

$useDocker = $false
if (-not $psql) {
    $dockerOk = $false
    try {
        $state = docker inspect -f '{{.State.Running}}' lumina-db 2>$null
        if ("$state".Trim() -eq 'true') { $dockerOk = $true }
    } catch { }
    if ($dockerOk) {
        $useDocker = $true
    } else {
        throw ("No psql found and the lumina-db container is not running. Either " +
               "start the container (docker compose up -d), install the psql client " +
               "(Appendix A), or set the PSQL environment variable.")
    }
}

if (-not $env:PGHOST) { $env:PGHOST = 'localhost' }
if (-not $env:PGPORT) { $env:PGPORT = '5432' }
if (-not $env:PGUSER) { $env:PGUSER = 'postgres' }

$repo = Split-Path $PSScriptRoot -Parent
$schemaDir = Join-Path $repo 'schema'
$seedDir = Join-Path $repo 'seed'

function Invoke-Sql {
    <# Run one SQL command or file against a database, via host psql or the
       container. In container mode the file is COPIED in (docker cp) rather
       than piped: Windows PowerShell 5.1 reads a BOM-less UTF-8 file as
       ANSI and pipes text to native programs as ASCII, which turned every
       em dash in the seed data into '?'. docker cp moves bytes, not text,
       so the data matches the book in every PowerShell edition. #>
    param([string]$Db, [string]$Command, [string]$File)

    if ($useDocker) {
        if ($File) {
            $inside = '/tmp/lumina-reset.sql'
            docker cp $File "lumina-db:$inside" | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "docker cp failed (exit $LASTEXITCODE): $File" }
            docker exec lumina-db psql -X -q -v ON_ERROR_STOP=1 -U postgres -d $Db -f $inside
        } else {
            docker exec -i lumina-db psql -X -q -v ON_ERROR_STOP=1 -U postgres -d $Db -c $Command
        }
    } else {
        if ($File) { & $psql -X -q -v ON_ERROR_STOP=1 -d $Db -f $File }
        else       { & $psql -X -q -v ON_ERROR_STOP=1 -d $Db -c $Command }
    }
    if ($LASTEXITCODE -ne 0) {
        $what = if ($File) { $File } else { $Command }
        throw "psql failed (exit $LASTEXITCODE): $what"
    }
}

# -- Connectivity check ------------------------------------------------
try {
    Invoke-Sql -Db postgres -Command "SELECT 1;" | Out-Null
} catch {
    throw ("Cannot reach PostgreSQL. Docker readers: docker compose up -d. " +
           "Native readers: check the service and PGPASSWORD (or pgpass.conf). " +
           "Details: $($_.Exception.Message)")
}

$mode = if ($useDocker) { 'container (lumina-db)' } else { "host ($($env:PGHOST):$($env:PGPORT))" }


# -- Ch20 leftovers: subscriptions and slots block the drops below -----
# The logical-replication demo creates a second database (lumina_replica).
# A database that still holds a subscription refuses DROP DATABASE (FORCE
# only kills sessions), and a leftover logical slot can block dropping
# lumina itself - so detach both first, tolerating absence at every step.
function Invoke-SqlTolerant {
    param([string]$Db, [string]$Command)
    try {
        if ($useDocker) {
            docker exec -i lumina-db psql -X -q -U postgres -d $Db -c $Command 2>$null | Out-Null
        } else {
            & $psql -X -q -d $Db -c $Command 2>$null | Out-Null
        }
    } catch { }
}
function Get-SqlScalarList {
    param([string]$Db, [string]$Command)
    try {
        $out = if ($useDocker) {
            docker exec -i lumina-db psql -X -q -t -A -U postgres -d $Db -c $Command 2>$null
        } else {
            & $psql -X -q -t -A -d $Db -c $Command 2>$null
        }
        # @($out), not "$out": interpolating an array joins its lines with spaces.
        return @(@($out) | ForEach-Object { "$_" -split "`n" } |
                 ForEach-Object { $_.Trim() } | Where-Object { $_ })
    } catch { return @() }
}

# -- Dedicated-cluster check -------------------------------------------
# The reset drops and recreates the lumina and lumina_replica databases and
# four cluster-wide roles. That is harmless on the book's container, but on a
# server that also holds other people's databases it is not something to do by
# accident - so a cluster with any non-Lumina database needs -Force.
$lumDbList = "'lumina', 'lumina_replica'"
$others = Get-SqlScalarList -Db postgres -Command ("SELECT datname FROM pg_database WHERE NOT datistemplate " +
    "AND datname NOT IN ('postgres', $lumDbList) ORDER BY 1;")
if ($others.Count -and -not $Force) {
    throw ("This server holds databases that are not Lumina's: $($others -join ', '). " +
           "The reset drops lumina, lumina_replica and the roles lumina_api, " +
           "lumina_app, lumina_readonly and support_agent, and nothing else; if this is a " +
           "server you share, point PGHOST/PGPORT at a dedicated one instead. " +
           "Re-run with -Force to proceed anyway.")
}

Write-Host "Resetting lumina to chapter state $Chapter via $mode ..."

# SCOPE: only Lumina's own objects are touched - subscriptions that live in the
# two Lumina databases, and logical slots that belong to them. Physical slots
# (the replica profile's standby_a) and anything in another database are left
# alone. The subscription loop runs SERVER-SIDE and quotes every name with
# quote_ident(), so no catalog-derived name ever passes through a command line
# (where Windows argument quoting would mangle a name like "My Sub") or gets
# spliced unquoted into SQL. pg_subscription is a SHARED catalog, hence the
# subdbid filter: each database drops only its own subscriptions.
$dropSubs = 'DO $$DECLARE s record; BEGIN ' +
    'FOR s IN SELECT subname FROM pg_subscription WHERE subdbid = ' +
    '(SELECT oid FROM pg_database WHERE datname = current_database()) LOOP ' +
    'EXECUTE ''ALTER SUBSCRIPTION '' || quote_ident(s.subname) || '' DISABLE''; ' +
    'EXECUTE ''ALTER SUBSCRIPTION '' || quote_ident(s.subname) || '' SET (slot_name = NONE)''; ' +
    'EXECUTE ''DROP SUBSCRIPTION '' || quote_ident(s.subname); ' +
    'END LOOP; END$$;'
foreach ($db in (Get-SqlScalarList -Db postgres -Command "SELECT datname FROM pg_database WHERE datname IN ($lumDbList);")) {
    Invoke-SqlTolerant -Db $db -Command $dropSubs
}
# A logical slot in lumina blocks DROP DATABASE, and an ACTIVE one refuses
# pg_drop_replication_slot - so end only the walsenders serving Lumina's slots,
# then drop those slots. Set-based SQL: no slot name is ever interpolated.
$lumSlots = "slot_type = 'logical' AND database IN ($lumDbList)"
Invoke-SqlTolerant -Db postgres -Command "SELECT pg_terminate_backend(active_pid) FROM pg_replication_slots WHERE $lumSlots AND active_pid IS NOT NULL;"
Invoke-SqlTolerant -Db postgres -Command "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE $lumSlots AND NOT active;"

# -- Drop and recreate (only the two Lumina databases are dropped) -----
Invoke-Sql -Db postgres -Command "DROP DATABASE IF EXISTS lumina WITH (FORCE);"
# The roles from Chapters 14 and 17 are CLUSTER-level and survive the database drop; remove
# them so State(N) is a true function of N (migration 090 or the chapter's own
# listings recreate them). Safe: the dropped database held all their grants.
Invoke-Sql -Db postgres -Command "DROP ROLE IF EXISTS lumina_api, lumina_app, lumina_readonly, support_agent;"
# Ch20's logical-replication demo creates a second database whose subscription
# would point at the dropped lumina; remove it for a clean State(N).
Invoke-Sql -Db postgres -Command "DROP DATABASE IF EXISTS lumina_replica WITH (FORCE);"
Invoke-Sql -Db postgres -Command "CREATE DATABASE lumina;"

# -- Pin the settings the book's output was captured under -------------
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET jit = off;"
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET work_mem = '16MB';"
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET random_page_cost = 1.1;"
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET max_parallel_workers_per_gather = 2;"
# timestamptz literals and display in the book assume UTC; pin it so a reader
# in any timezone reproduces the captured output byte-for-byte.
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET timezone = 'UTC';"
# Chapter 2 teaches schemas and search_path; from then on listings say `ticket`,
# not `lumina.ticket`.
Invoke-Sql -Db postgres -Command "ALTER DATABASE lumina SET search_path = lumina, public;"

# -- Extensions + core schema (entry-state semantics) ------------------
Invoke-Sql -Db lumina -File (Join-Path $schemaDir '000-extensions.sql')
if ($Chapter -ge 3) {
    Invoke-Sql -Db lumina -File (Join-Path $schemaDir '010-core-schema.sql')
}

# -- Migrations: NNN-chMM-slug.sql, applied where MM < N (23 exception) -
$migrationsDir = Join-Path $schemaDir 'migrations'
$applied = 0
if (Test-Path $migrationsDir) {
    Get-ChildItem $migrationsDir -Filter '*.sql' | Sort-Object Name | ForEach-Object {
        if ($_.Name -match '^\d{3}-ch(\d{2})-') {
            $migCh = [int]$Matches[1]
            # Migrations normally apply STRICTLY BELOW N (entry-state semantics).
            # 110 is the one exception: seed-kb.sql needs the vector column, so
            # the migration must run AT 23 rather than before it.
            if ($migCh -lt $Chapter -or ($migCh -eq 23 -and $Chapter -eq 23)) {
                Invoke-Sql -Db lumina -File $_.FullName
                $script:applied++
            }
        } else {
            throw "Migration filename does not match NNN-chMM-slug.sql: $($_.Name)"
        }
    }
}

# -- Seeds -------------------------------------------------------------
$loaded = @()
if ($Chapter -ge 3) {
    Invoke-Sql -Db lumina -File (Join-Path $seedDir 'seed-core.sql') | Out-Null
    $loaded += 'core'
}
if (($Chapter -ge 15 -or $Bulk) -and (Test-Path (Join-Path $seedDir 'seed-bulk.sql'))) {
    Invoke-Sql -Db lumina -File (Join-Path $seedDir 'seed-bulk.sql') | Out-Null
    $loaded += 'bulk'
}
if ($Chapter -ge 23 -and (Test-Path (Join-Path $seedDir 'seed-kb.sql'))) {
    Invoke-Sql -Db lumina -File (Join-Path $seedDir 'seed-kb.sql') | Out-Null
    $loaded += 'kb'
}

# -- Migrations run BEFORE seeds, so migration 040's custom_fields backfill met
# -- an empty ticket table; re-apply it now that rows exist, so State(N) matches
# -- a reader who ran Ch11's listings on seeded data. The file is written to be
# -- applied twice (IF NOT EXISTS DDL, repeat-safe UPDATEs) - see its header.
if ($Chapter -ge 12) {
    Invoke-Sql -Db lumina -File (Join-Path $schemaDir 'migrations\040-ch11-jsonb.sql') | Out-Null
}

# -- Materialized views run in migrations BEFORE seeds, so they snapshot an
# -- empty ticket table; refresh them so State(N) matches a reader who built
# -- them against live data (Ch13's mv_monthly_stats, from Chapter 14 onward).
if ($Chapter -ge 14) {
    Invoke-Sql -Db lumina -Command "REFRESH MATERIALIZED VIEW lumina.mv_monthly_stats;"
}

# -- Fresh statistics - without this, Chapter 16's plans are noise -----
Invoke-Sql -Db lumina -Command "VACUUM (ANALYZE);"

$seedNote = if ($loaded.Count) { $loaded -join ', ' } else { 'none (schema only)' }
Write-Host "Done. Chapter state $Chapter - migrations applied: $applied, seeds: $seedNote."
