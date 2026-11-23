<#
.SYNOPSIS
    Execute every SQL listing of a chapter against a fresh chapter-state database.

.DESCRIPTION
    Reads sql/manifests/ChNN.listings.json (the manifest render.js emits),
    resets the database to State(N), then runs each generated listing file:

      run = exec      self-contained; must succeed
      run = fragment  wrapped in BEGIN ... ROLLBACK so it cannot mutate state
      run = skip      intentionally invalid; must FAIL with its declared SQLSTATE
      run = exec-tolerant  runs without ON_ERROR_STOP; every error it raises
                      must carry its declared SQLSTATE, and it must raise one
                      (a listing that is supposed to fail and quietly succeeds is
                      a book bug too)

    Exit code is non-zero unless 100% of listings behave as declared. No chapter
    is done until this is green — see CLAUDE.md.

.EXAMPLE
    .\verify-listings.ps1 -Chapter 7
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateRange(1, 23)]
    [int]$Chapter,
    [switch]$SkipReset
)

$ErrorActionPreference = 'Stop'
$nn = '{0:D2}' -f $Chapter

$repo = Split-Path $PSScriptRoot -Parent
$projectRoot = Split-Path $repo -Parent
# Prefer the manifest shipped inside this repository, so a reader who cloned
# only the companion code can run the harness. Fall back to the authoring
# tree's copy when this script runs from the book's own working directory.
$manifestPath = Join-Path $repo "sql\manifests\Ch$nn.listings.json"
if (-not (Test-Path $manifestPath)) {
    $manifestPath = Join-Path $projectRoot "Book\chapters\Ch$nn\Ch$nn.listings.json"
}
$sqlDir = Join-Path $repo "sql\ch$nn"

if (-not (Test-Path $manifestPath)) {
    throw "No manifest for chapter $nn (looked in sql\manifests and the authoring tree)."
}
$manifest = Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$sqlEntries = @($manifest | Where-Object { $_.kind -eq 'sql' })
if (-not $sqlEntries.Count) {
    Write-Host "Ch$nn declares no executable listings. Nothing to verify."
    exit 0
}

# ── psql (same resolution as reset-to-chapter.ps1) ─────────────────
$psql = $env:PSQL
if (-not $psql) {
    $candidates = @(
        'C:\Program Files\PostgreSQL\19\bin\psql.exe',
        'C:\Program Files\PostgreSQL\18\bin\psql.exe',
        (Get-Command psql -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    )
    $psql = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}
if (-not $psql) { throw "psql not found. Set the PSQL environment variable." }
if (-not $env:PGHOST) { $env:PGHOST = 'localhost' }
if (-not $env:PGUSER) { $env:PGUSER = 'postgres' }

# ── Reset to State(N) ──────────────────────────────────────────────
if (-not $SkipReset) {
    & (Join-Path $repo 'scripts\reset-to-chapter.ps1') -Chapter $Chapter
}

# ── Run the listings in manifest (= render) order ──────────────────
$pass = 0; $fail = 0
foreach ($entry in $sqlEntries) {
    $file = Get-ChildItem $sqlDir -Filter "$($entry.id)*.sql" | Select-Object -First 1
    if (-not $file) {
        Write-Host "[MISS] $($entry.id) — no generated file in $sqlDir (re-run node render.js)"
        $fail++
        continue
    }

    $target = $file.FullName
    $mode = if ($entry.run) { $entry.run } else { 'exec' }

    # 'none' = documented but not executed: environment-level commands the
    # harness state makes impossible or meaningless (CREATE DATABASE against
    # the database we're connected to, \c, docker invocations). Use sparingly.
    if ($mode -eq 'none') {
        Write-Host "[ -- ] $($entry.id) (documented only, not executed)"
        $pass++
        continue
    }

    if ($mode -eq 'two-conn') {
        # Two live sessions with a scripted interleave — Chapter 14's demos.
        # run-two-conn.py owns the step protocol; exit 0 means every step
        # behaved as declared (including expect-error steps).
        . (Join-Path $PSScriptRoot 'pgpass-env.ps1')
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $out = & python (Join-Path $PSScriptRoot 'run-two-conn.py') $target 2>&1 | ForEach-Object {
            if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { "$_" }
        }
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prevEap
        if ($code -eq 0) {
            Write-Host "[ ok ] $($entry.id) (two-conn)"
            $pass++
        } else {
            Write-Host "[FAIL] $($entry.id) (two-conn)"
            $out | Where-Object { "$_" -match 'FAIL|Error|Timeout' } | ForEach-Object { Write-Host "       $_" }
            $fail++
        }
        continue
    }

    if ($mode -eq 'fragment') {
        # Wrap so a fragment can demonstrate anything without mutating State(N).
        $wrapped = Join-Path $env:TEMP "lumina-fragment-$($entry.id).sql"
        # .NET I/O, not Get-Content/Set-Content: on Windows PowerShell 5.1 those read
        # BOM-less UTF-8 as ANSI and write a BOM psql would choke on before BEGIN.
        [IO.File]::WriteAllText($wrapped,
            "BEGIN;`n" + [IO.File]::ReadAllText($target) + "`nROLLBACK;`n",
            [Text.UTF8Encoding]::new($false))
        $target = $wrapped
    }

    # VERBOSITY=verbose puts the SQLSTATE in stderr ("ERROR:  23514: ...") so
    # skip-listings can assert they fail for the DECLARED reason, not just fail.
    # PS 5.1 wraps native stderr in ErrorRecords, which $ErrorActionPreference =
    # 'Stop' promotes to script-killing exceptions — exactly wrong for listings
    # that are SUPPOSED to fail. Relax it for the invocation only.
    # 'exec-tolerant': a mid-script error is part of the LESSON (a SAVEPOINT
    # absorbing a failure) — run without ON_ERROR_STOP, exactly as a reader's
    # interactive session behaves; the listing's final statements prove the state.
    $stopArgs = if ($mode -eq 'exec-tolerant') { @() } else { @('-v', 'ON_ERROR_STOP=1') }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $stderr = & $psql -X -q @stopArgs -v VERBOSITY=verbose -d lumina -f $target 2>&1 |
        Where-Object { $_ -is [System.Management.Automation.ErrorRecord] -or "$_" -match 'ERROR|FATAL' }
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prevEap

    if ($mode -eq 'skip') {
        $expected = $entry.expectError
        if ($code -eq 0) {
            Write-Host "[FAIL] $($entry.id) — declared as failing but SUCCEEDED"
            $fail++
        } elseif ($expected -and -not ("$stderr" -match [regex]::Escape($expected))) {
            Write-Host "[FAIL] $($entry.id) — failed, but not with SQLSTATE $expected"
            Write-Host "       $stderr"
            $fail++
        } else {
            Write-Host "[ ok ] $($entry.id) (failed as declared$(if ($expected) { ": $expected" }))"
            $pass++
        }
    } elseif ($mode -eq 'exec-tolerant') {
        # The absorbed error is part of the lesson, so it must be the one the
        # book declares: at least one ERROR, and every ERROR carrying the
        # declared SQLSTATE. An unrelated failure (a typo, a missing table)
        # is a book bug, not tolerance.
        $expected = $entry.expectError
        $errLines = @($stderr | ForEach-Object { "$_" } | Where-Object { $_ -match 'ERROR:' })
        $foreign  = @($errLines | Where-Object { -not ($_ -match [regex]::Escape("ERROR:  $expected")) })
        if (-not $expected) {
            Write-Host "[FAIL] $($entry.id) - exec-tolerant listing declares no expectError"
            $fail++
        } elseif ($code -ne 0 -or $errLines.Count -eq 0 -or $foreign.Count -gt 0) {
            $why = if ($errLines.Count -eq 0) { "absorbed no error (expected $expected)" }
                   elseif ($foreign.Count) { "raised an error other than $expected" }
                   else { "exit $code" }
            Write-Host "[FAIL] $($entry.id) (exec-tolerant) - $why"
            $errLines | ForEach-Object { Write-Host "       $_" }
            $fail++
        } else {
            Write-Host "[ ok ] $($entry.id) (exec-tolerant: absorbed $expected)"
            $pass++
        }
    } else {
        if ($code -eq 0) {
            Write-Host "[ ok ] $($entry.id) ($mode)"
            $pass++
        } else {
            Write-Host "[FAIL] $($entry.id) ($mode) — exit $code"
            Write-Host "       $stderr"
            $fail++
        }
    }
}

Write-Host ""
Write-Host "Ch$nn listings: $pass passed, $fail failed, $($sqlEntries.Count) total."
if ($fail -gt 0) { exit 1 }
