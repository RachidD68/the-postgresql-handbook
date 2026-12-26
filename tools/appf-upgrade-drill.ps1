<#
.SYNOPSIS
    Appendix F's major-version upgrade drill: PostgreSQL 18 to 19 with
    pg_upgrade, end to end, in one throwaway container.

.DESCRIPTION
    Builds a small image that holds both sets of binaries (the book's pinned
    PostgreSQL 19 image plus the postgresql-18 packages from
    apt.postgresql.org), then walks the upgrade the way you would on a server:

      1. build the image <Name>-image (19 from the book's image, 18 from apt)
      2. initdb an 18 cluster, start it, and load a small lumina database:
         100,000 drill_ticket rows, the vector extension, one CREATE STATISTICS
      3. stop 18 cleanly; initdb an empty 19 cluster beside it
      4. pg_upgrade --check   (reads both clusters, changes nothing; run with
         the same mode flag as step 5)
      5. pg_upgrade           (the real run: copy, --link or --swap)
      6. start 19 and look: version, row count, which statistics arrived
      7. the two vacuumdb commands pg_upgrade itself asks for

    Both clusters live in one volume, <Name>-data, mounted at
    /var/lib/postgresql, which is what lets --link and --swap work: hard links
    and renames cannot cross file systems.

    Nothing here touches the book's own lumina-db container or its volume, and
    the container publishes no port.

.PARAMETER Name
    Name of the container; the image is <Name>-image and the volume <Name>-data.

.PARAMETER Mode
    How pg_upgrade moves the data files: copy (the default, old cluster left
    intact), link (hard links) or swap (moves the directories; 18 and later).

.PARAMETER Pg18Version
    Pins the postgresql-18 package to one build, for example 18.7-1.pgdg12+5.
    Left empty (the default), the drill installs the current 18.x build, so
    the minor number it prints may be newer than the one in the book.
    apt.postgresql.org keeps only recent builds; list them with:
    apt-cache madison postgresql-18

.PARAMETER PgvectorVersion
    Pins the postgresql-18-pgvector package, for the old cluster's side of the
    vector extension, in the same way. Left empty, the current build is used.

.PARAMETER Cleanup
    Remove the drill's container, volume and image, then exit.

.EXAMPLE
    .\tools\appf-upgrade-drill.ps1
    .\tools\appf-upgrade-drill.ps1 -Mode link
    .\tools\appf-upgrade-drill.ps1 -Cleanup
#>
[CmdletBinding()]
param(
    [string]$Name = 'lumina-upgrade',
    [ValidateSet('copy', 'link', 'swap')]
    [string]$Mode = 'copy',
    [string]$Pg18Version = '',
    [string]$PgvectorVersion = '',
    [switch]$Cleanup
)

$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$compose = Get-Content (Join-Path $repo 'docker-compose.yml') -Raw
if ($compose -notmatch 'image:\s*(pgvector/pgvector\S+)') {
    throw 'Could not read the database image from docker-compose.yml.'
}
$baseImage = $Matches[1]

$drillImage = "$Name-image"
$volume = "$Name-data"
$old = '/var/lib/postgresql/18/data'
$new = '/var/lib/postgresql/19/data'
$oldBin = '/usr/lib/postgresql/18/bin'
$newBin = '/usr/lib/postgresql/19/bin'

function Assert-Ok([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)." }
}

# Runs a shell command in the drill container as the postgres OS user, from
# /var/lib/postgresql: pg_upgrade needs a writable current directory, and
# leaves delete_old_cluster.sh there. Its logs go under the new data directory,
# in pg_upgrade_output.d, and are deleted when the run succeeds.
function Invoke-Sh([string]$What, [string]$Command) {
    docker exec -u postgres -w /var/lib/postgresql $Name bash -c $Command
    Assert-Ok $What
}

function Invoke-Sql([string]$Sql, [string]$Database = 'lumina') {
    $out = docker exec -u postgres $Name psql -X -q -A -t -v ON_ERROR_STOP=1 -d $Database -c $Sql
    Assert-Ok 'psql'
    return ("$out").Trim()
}

function Remove-Drill([switch]$Image) {
    $ErrorActionPreference = 'Continue'
    docker rm -f -v $Name 2>$null | Out-Null
    docker volume rm $volume 2>$null | Out-Null
    if ($Image) { docker rmi $drillImage 2>$null | Out-Null }
}

if ($Cleanup) {
    Remove-Drill -Image
    Write-Host "Removed $Name, $volume and $drillImage."
    exit 0
}

Remove-Drill   # a re-run starts clean; the image is kept as a build cache
$ErrorActionPreference = 'Stop'

# -- 1. One image, two sets of binaries ----------------------------------
Write-Host "[1/7] Building $drillImage (PostgreSQL 19 from the book's image, 18 from apt.postgresql.org) ..."
# The base image already trusts apt.postgresql.org but lists only the "19"
# component; the 18 packages live in component "18" of the same repository.
$pg18Package = if ($Pg18Version) { "postgresql-18=$Pg18Version" } else { 'postgresql-18' }
$pgvectorPackage = if ($PgvectorVersion) { "postgresql-18-pgvector=$PgvectorVersion" } else { 'postgresql-18-pgvector' }
$dockerfile = @"
FROM $baseImage
RUN sed -i 's/ main 19`$/ main 19 18/' /etc/apt/sources.list.d/pgdg.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      $pg18Package $pgvectorPackage \
 && rm -rf /var/lib/apt/lists/*
"@
$dockerfile | docker build -q -t $drillImage - | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw ("docker build failed (exit code $LASTEXITCODE). If apt could not find a package version, " +
        "the pinned build has left apt.postgresql.org: run without -Pg18Version and -PgvectorVersion " +
        "to install the current builds, or list them with 'apt-cache madison postgresql-18'.")
}

docker run -d --name $Name -v "${volume}:/var/lib/postgresql" $drillImage sleep infinity | Out-Null
Assert-Ok 'docker run'
Invoke-Sh 'listing the binaries' "$oldBin/postgres --version && $newBin/postgres --version"
Invoke-Sh 'listing the 18 packages' "dpkg-query -W -f '      installed: `${Package} `${Version}\n' postgresql-18 postgresql-18-pgvector"

# -- 2. The old cluster ---------------------------------------------------
Write-Host '[2/7] Creating the 18 cluster and loading a small lumina database ...'
# Local connections are trusted in both clusters: pg_upgrade connects to each
# over the socket, and the container publishes no port.
$initdbOptions = '--auth-local=trust --auth-host=scram-sha-256'
Invoke-Sh 'initdb (18)' "$oldBin/initdb -D $old $initdbOptions > /dev/null"
Invoke-Sh 'starting 18' "$oldBin/pg_ctl -D $old -l /var/lib/postgresql/18.log -w start > /dev/null"
Invoke-Sql 'CREATE DATABASE lumina' 'postgres' | Out-Null
Invoke-Sql 'CREATE EXTENSION vector' | Out-Null
Invoke-Sql @'
CREATE TABLE drill_ticket (
    id        integer PRIMARY KEY,
    team_id   integer NOT NULL,
    status    text    NOT NULL,
    subject   text    NOT NULL,
    embedding vector(3)
)
'@ | Out-Null
Invoke-Sql @'
INSERT INTO drill_ticket (id, team_id, status, subject, embedding)
SELECT n, n % 8, CASE WHEN n % 8 < 6 THEN 'open' ELSE 'closed' END, 'ticket ' || n,
       ARRAY[n % 7, n % 11, n % 13]::vector
FROM generate_series(1, 100000) AS n
'@ | Out-Null
# team_id decides status, so the two columns are correlated: the classic case
# for an extended statistics object.
Invoke-Sql 'CREATE STATISTICS drill_ticket_team_status (dependencies, ndistinct) ON team_id, status FROM drill_ticket' | Out-Null
Invoke-Sql 'ANALYZE drill_ticket' | Out-Null

$statsSql = "SELECT (SELECT count(*) FROM pg_stats WHERE tablename = 'drill_ticket') || ' column statistics, ' || " +
    "(SELECT count(*) FROM pg_stats_ext WHERE statistics_name = 'drill_ticket_team_status' AND dependencies IS NOT NULL) || ' extended'"
Write-Host "      old server: $(Invoke-Sql 'SHOW server_version'); rows: $(Invoke-Sql 'SELECT count(*) FROM drill_ticket'); $(Invoke-Sql $statsSql)"

# -- 3. Stop the old server, create the new cluster -----------------------
Write-Host '[3/7] Stopping 18 and creating an empty 19 cluster next to it ...'
Invoke-Sh 'stopping 18' "$oldBin/pg_ctl -D $old -w stop > /dev/null"
# Same initdb choices as the old cluster: pg_upgrade refuses a mismatch in
# data checksums, and it wants the same locale and encoding.
Invoke-Sh 'initdb (19)' "$newBin/initdb -D $new $initdbOptions > /dev/null"

$upgrade = "$newBin/pg_upgrade --old-bindir=$oldBin --new-bindir=$newBin --old-datadir=$old --new-datadir=$new"

# -- 4. The dry run -------------------------------------------------------
# The mode flag goes on the dry run too: with it, --check also makes the
# checks that belong to that mode (one file system for --link and --swap).
$flag = if ($Mode -eq 'copy') { '' } else { " --$Mode" }
Write-Host "[4/7] pg_upgrade --check$flag ..."
Invoke-Sh 'pg_upgrade --check' "$upgrade --check$flag"

# -- 5. The upgrade -------------------------------------------------------
Write-Host "[5/7] pg_upgrade ($Mode mode) ..."
$watch = [System.Diagnostics.Stopwatch]::StartNew()
Invoke-Sh 'pg_upgrade' "$upgrade$flag"
Write-Host "      pg_upgrade took $([int]$watch.Elapsed.TotalSeconds) s"

# -- 6. Start 19 and look -------------------------------------------------
Write-Host '[6/7] Starting 19 ...'
Invoke-Sh 'starting 19' "$newBin/pg_ctl -D $new -l /var/lib/postgresql/19.log -w start > /dev/null"
$rows = Invoke-Sql 'SELECT count(*) FROM drill_ticket'
Write-Host "      new server: $(Invoke-Sql 'SHOW server_version'); rows: $rows; $(Invoke-Sql $statsSql)"
$activitySql = "SELECT 'n_live_tup ' || n_live_tup || ', last analyzed ' || coalesce(last_analyze::time(0)::text, 'never') " +
    "FROM pg_stat_user_tables WHERE relname = 'drill_ticket'"
Write-Host "      vector extension: $(Invoke-Sql "SELECT extversion FROM pg_extension WHERE extname = 'vector'"); activity counters: $(Invoke-Sql $activitySql)"
if ([int]$rows -ne 100000) { throw "Expected 100000 rows, found $rows. The drill FAILED." }

# -- 7. Statistics --------------------------------------------------------
# The first command analyzes only relations that arrived without optimizer
# statistics. The second analyzes everything once, which is what refills the
# activity counters autovacuum decides by: those are never transferred.
Write-Host '[7/7] vacuumdb: the two commands pg_upgrade asked for ...'
Invoke-Sh 'vacuumdb --missing-stats-only' "$newBin/vacuumdb --all --analyze-in-stages --missing-stats-only --quiet"
Invoke-Sh 'vacuumdb --analyze-only' "$newBin/vacuumdb --all --analyze-only --quiet"
Write-Host "      activity counters: $(Invoke-Sql $activitySql)"

Write-Host ''
Write-Host "Drill passed: $rows rows now served by PostgreSQL $(Invoke-Sql 'SHOW server_version') ($Mode mode)."
Write-Host "Look around with:  docker exec -it -u postgres $Name psql -d lumina"
Write-Host "Clean up with:     .\tools\appf-upgrade-drill.ps1 -Name $Name -Cleanup"
