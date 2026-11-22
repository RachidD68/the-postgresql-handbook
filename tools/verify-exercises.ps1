<#
.SYNOPSIS
    Run every exercise solution against the chapter state its header declares.

.DESCRIPTION
    For each exercises/chNN/solutions/*.sql file:

      1. Read the header (the leading comment block):
           -- Run against: scripts/reset-to-chapter.ps1 -Chapter N [-Bulk]
           -- Setup:       sql/chNN/NN-MM-slug.sql      (zero or more lines)
      2. Reset the database to State(N), then run each Setup file (a chapter
         listing or a migration the solution builds on) with ON_ERROR_STOP.
      3. Run the solution through psql WITHOUT ON_ERROR_STOP, the way a
         reader's session behaves, and collect every error psql reports.
      4. Pass only if the errors raised are exactly the errors declared.

    A deliberate failure is declared with a marker in the comment block
    directly above the failing statement:

           -- expect-error 23514
           INSERT INTO attachment (...) VALUES (...);

    One marker covers one statement. The statement must fail with that
    SQLSTATE; a marked statement that succeeds, a wrong SQLSTATE, and any error
    on an unmarked statement all fail the solution.

    A file with no executable SQL (a paper or shell exercise written as
    comments) is reported as notes-only and passes without a reset. A file that
    carries two-connection step markers (-- [A] / -- [B]) runs through
    run-two-conn.py, which enforces its own expect-error steps.

    The C# solutions (Chapters 21 and 22) are COMPILED, never run, by building
    exercises/Exercises.csproj; -SkipCs leaves that out.

    Exit code is non-zero unless every solution behaves as declared.

.EXAMPLE
    .\verify-exercises.ps1                 # all 23 chapters
    .\verify-exercises.ps1 -Chapter 14
    .\verify-exercises.ps1 -SkipCs
#>
[CmdletBinding()]
param(
    [ValidateRange(0, 23)]
    [int]$Chapter = 0,          # 0 = every chapter
    [switch]$SkipCs
)

$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$exercisesDir = Join-Path $repo 'exercises'

# -- psql (same resolution as verify-listings.ps1) ----------------------
$psql = $env:PSQL
if (-not $psql) {
    $candidates = @(
        'C:\Program Files\PostgreSQL\19\bin\psql.exe',
        'C:\Program Files\PostgreSQL\18\bin\psql.exe',
        (Get-Command psql -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    )
    $psql = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}
if (-not $env:PGHOST) { $env:PGHOST = 'localhost' }
if (-not $env:PGUSER) { $env:PGUSER = 'postgres' }

$script:pass = 0
$script:fail = 0

function Write-Result {
    param([bool]$Ok, [string]$Label, [string]$Note, [string[]]$Details)
    if ($Ok) { Write-Host "[ ok ] $Label $Note"; $script:pass++ }
    else     { Write-Host "[FAIL] $Label $Note"; $script:fail++ }
    foreach ($d in $Details) { if ($d) { Write-Host "       $d" } }
}

function Invoke-Native {
    <# Run a native command with stderr merged, returning its lines as plain
       strings. PS 5.1 wraps native stderr in ErrorRecords, which 'Stop' would
       promote to exceptions - wrong for solutions that fail on purpose. #>
    param([string]$Exe, [string[]]$Arguments)
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $lines = & $Exe @Arguments 2>&1 | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { "$_" }
    }
    $script:nativeExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    return @($lines)
}

function Get-CodePart {
    <# A line with single-quoted literals blanked and any trailing -- comment
       removed: enough lexing to find where a statement ends. #>
    param([string]$Line)
    $s = [regex]::Replace($Line, "'[^']*'", "''")
    $i = $s.IndexOf('--')
    if ($i -ge 0) { $s = $s.Substring(0, $i) }
    return $s.Trim()
}

function Get-StatementSpan {
    <# The statement an expect-error marker covers: from the first line of
       SQL below the marker to the line that terminates it (a semicolon
       outside dollar quotes, or a psql \g-family command). 1-based lines. #>
    param([string[]]$Lines, [int]$MarkerIndex)
    $start = -1
    for ($i = $MarkerIndex + 1; $i -lt $Lines.Count; $i++) {
        $t = $Lines[$i].Trim()
        if ($t -and -not $t.StartsWith('--')) { $start = $i; break }
    }
    if ($start -lt 0) { return $null }
    $dollarTag = $null
    for ($i = $start; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        foreach ($m in [regex]::Matches($raw, '\$[A-Za-z_]*\$')) {
            if (-not $dollarTag) { $dollarTag = $m.Value }
            elseif ($m.Value -eq $dollarTag) { $dollarTag = $null }
        }
        if ($dollarTag) { continue }
        $code = Get-CodePart $raw
        if ($code.StartsWith('\') -or $code.EndsWith(';') -or $code -match '\\g\w*(\s|$)') {
            return [pscustomobject]@{ Start = $start + 1; End = $i + 1 }
        }
    }
    return [pscustomobject]@{ Start = $start + 1; End = $Lines.Count }
}

function Test-SqlSolution {
    param([System.IO.FileInfo]$File, [string]$Label)

    $lines = @(Get-Content $File.FullName -Encoding UTF8)

    # Header = the leading comment block.
    $state = 0; $bulk = $false; $setup = @()
    foreach ($line in $lines) {
        if (-not $line.Trim().StartsWith('--')) { break }
        if ($line -match 'Run against:\s*scripts/reset-to-chapter\.ps1\s+-Chapter\s+(\d+)(\s+-Bulk)?') {
            $state = [int]$Matches[1]
            $bulk = [bool]$Matches[2]
        } elseif ($line -match '^--\s*Setup:\s*(\S+)\s*$') {
            $setup += $Matches[1]
        }
    }

    $hasSql = [bool](@($lines | Where-Object { Get-CodePart $_ }).Count)
    if (-not $hasSql) {
        Write-Result $true $Label '(notes only, no SQL to run)'
        return
    }
    if (-not $state) {
        Write-Result $false $Label "- has SQL but no 'Run against: scripts/reset-to-chapter.ps1 -Chapter N' header"
        return
    }

    # Declared failures.
    $markers = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*--\s*expect-error\s+([0-9A-Z]{5})\s*$') {
            $span = Get-StatementSpan $lines $i
            if (-not $span) {
                Write-Result $false $Label "- expect-error marker at line $($i + 1) has no statement below it"
                return
            }
            if ($markers.Count -and $markers[-1].Start -eq $span.Start) {
                Write-Result $false $Label "- two expect-error markers above the statement at line $($span.Start); one marker per statement"
                return
            }
            $markers += [pscustomobject]@{
                Line = $i + 1; Code = $Matches[1]; Start = $span.Start; End = $span.End; Hit = $false
            }
        }
    }

    # State(N), then the declared setup files.
    $note = "(State $state$(if ($bulk) { ' -Bulk' })"
    try {
        if ($bulk) { & (Join-Path $repo 'scripts\reset-to-chapter.ps1') -Chapter $state -Bulk 6>$null | Out-Null }
        else       { & (Join-Path $repo 'scripts\reset-to-chapter.ps1') -Chapter $state 6>$null | Out-Null }
    } catch {
        Write-Result $false $Label "- reset to State $state failed" @("$($_.Exception.Message)")
        return
    }
    foreach ($rel in $setup) {
        $path = Join-Path $repo ($rel -replace '/', '\')
        if (-not (Test-Path $path -PathType Leaf)) {
            # Tolerate a prefix (sql/ch06/06-05): listing slugs are long.
            $found = @(Get-ChildItem "$path*.sql" -ErrorAction SilentlyContinue)
            if ($found.Count -ne 1) {
                Write-Result $false $Label "- Setup file not found (or ambiguous): $rel"
                return
            }
            $path = $found[0].FullName
        }
        $out = Invoke-Native $psql @('-X', '-q', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=verbose',
                                     '-d', 'lumina', '-f', $path)
        if ($script:nativeExit -ne 0) {
            Write-Result $false $Label "- Setup $rel failed (exit $($script:nativeExit))" `
                @($out | Where-Object { $_ -match 'ERROR|FATAL|error:' })
            return
        }
    }
    if ($setup.Count) { $note += " + $($setup.Count) setup" }

    # Two-connection solutions: run-two-conn.py owns the step protocol.
    if (@($lines | Where-Object { $_ -match '^--\s*\[[AB]\]' }).Count) {
        . (Join-Path $PSScriptRoot 'pgpass-env.ps1')
        $out = Invoke-Native 'python' @((Join-Path $PSScriptRoot 'run-two-conn.py'), $File.FullName)
        $ok = ($script:nativeExit -eq 0)
        $details = @()
        if (-not $ok) { $details = @($out | Where-Object { $_ -match 'FAIL|Error|Timeout' }) }
        Write-Result $ok $Label "$note, two-conn)" $details
        return
    }

    # The solution itself. No ON_ERROR_STOP: deliberate failures are part of
    # the answer, and the statements after them prove the resulting state.
    # VERBOSITY=verbose puts the SQLSTATE in the message.
    $out = Invoke-Native $psql @('-X', '-q', '-v', 'VERBOSITY=verbose', '-d', 'lumina', '-f', $File.FullName)
    $exit = $script:nativeExit

    $problems = @()
    foreach ($line in $out) {
        $errLine = 0; $code = $null
        if ($line -match '^psql:.*?:(\d+): (ERROR|FATAL|PANIC|error):\s+(?:([0-9A-Z]{5}):\s)?') {
            $errLine = [int]$Matches[1]; $code = $Matches[3]
        } elseif ($line -match '^(ERROR|FATAL|PANIC):\s+(?:([0-9A-Z]{5}):\s)?' -or $line -match '^psql: (error|fatal):') {
            $code = $Matches[2]
        } else {
            continue
        }
        $m = $null
        if ($code -and $errLine) {
            $m = $markers | Where-Object { -not $_.Hit -and $errLine -ge $_.Start -and $errLine -le $_.End } |
                Select-Object -First 1
        }
        if ($m -and $m.Code -eq $code) {
            $m.Hit = $true
        } elseif ($m) {
            $m.Hit = $true
            $problems += "line $($m.Line) declares $($m.Code), but the statement raised: $line"
        } else {
            $problems += "undeclared error: $line"
        }
    }
    foreach ($m in $markers | Where-Object { -not $_.Hit }) {
        $problems += "line $($m.Line) declares $($m.Code), but the statement at line $($m.Start) raised no error"
    }
    if ($exit -ne 0) { $problems += "psql exited $exit" }

    if ($markers.Count) { $note += "; $($markers.Count) declared error$(if ($markers.Count -ne 1) { 's' })" }
    Write-Result (-not $problems.Count) $Label "$note)" $problems
}

function Test-CsSolutions {
    <# Compile (never run) the C# solutions through exercises/Exercises.csproj.
       One compilation covers every file, so a broken file is excluded and the
       build repeated until the rest is proven clean on its own. #>
    param([System.IO.FileInfo[]]$Files)

    $proj = Join-Path $exercisesDir 'Exercises.csproj'
    if (-not (Test-Path $proj)) {
        foreach ($f in $Files) { Write-Result $false (Get-Label $f) '- exercises\Exercises.csproj is missing' }
        return
    }
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
        foreach ($f in $Files) { Write-Result $false (Get-Label $f) '- dotnet SDK not found (use -SkipCs to skip the C# solutions)' }
        return
    }

    # The project compiles every chNN/solutions/*.cs; report only those asked for.
    $all = @(Get-ChildItem $exercisesDir -Recurse -Filter '*.cs' |
        Where-Object { $_.FullName -match '\\ch\d{2}\\solutions\\[^\\]+\.cs$' })
    $errorsByFile = @{}
    $other = @()
    $excluded = @()
    for ($round = 0; $round -le $all.Count; $round++) {
        $buildArgs = @('build', $proj, '-nologo', '-v:q', '-clp:NoSummary')
        if ($excluded.Count) { $buildArgs += "-p:ExcludeSolutions=$($excluded -join '%3B')" }
        $out = Invoke-Native 'dotnet' $buildArgs
        if ($script:nativeExit -eq 0) { break }

        $newlyBroken = @()
        $errs = @($out | Where-Object { $_ -match ':\s*error\s' } | Select-Object -Unique)
        foreach ($e in $errs) {
            $owner = $null
            if ($e -match '^\s*(.+?\.cs)\((\d+),(\d+)\):\s*(error\s+\w+:\s*.*?)(\s+\[[^\]]+\])?$') {
                $full = [System.IO.Path]::GetFullPath($Matches[1])
                $owner = $all | Where-Object { $_.FullName -eq $full } | Select-Object -First 1
                if ($owner) {
                    $msg = "($($Matches[2]),$($Matches[3])): $($Matches[4])"
                    if (-not $errorsByFile.ContainsKey($owner.FullName)) {
                        $errorsByFile[$owner.FullName] = @()
                        $newlyBroken += $owner
                    }
                    if ($errorsByFile[$owner.FullName] -notcontains $msg) { $errorsByFile[$owner.FullName] += $msg }
                }
            }
            if (-not $owner) { $other += $e }
        }
        if (-not $newlyBroken.Count) {
            # The build fails for a reason no solution file owns (restore,
            # src/, the project itself): nothing below it can be trusted.
            if (-not $other.Count) { $other = @("dotnet build exited $($script:nativeExit) with no parsable error") }
            break
        }
        $other = @()
        foreach ($b in $newlyBroken) {
            $excluded += ($b.FullName.Substring($exercisesDir.Length + 1) -replace '\\', '/')
        }
    }

    foreach ($f in $Files) {
        $label = Get-Label $f
        if ($errorsByFile.ContainsKey($f.FullName)) {
            Write-Result $false $label '(compile)' $errorsByFile[$f.FullName]
        } elseif ($other.Count) {
            Write-Result $false $label '(compile) - the build failed outside the solution files' ($other | Select-Object -First 5)
        } else {
            Write-Result $true $label '(compiles)'
        }
    }
}

function Get-Label {
    param([System.IO.FileInfo]$File)
    return ($File.FullName.Substring($exercisesDir.Length + 1) -replace '\\solutions\\', '/')
}

# -- Collect the solutions ---------------------------------------------
$chapters = if ($Chapter) { @($Chapter) } else { 1..23 }
$sqlFiles = @(); $csFiles = @()
foreach ($n in $chapters) {
    $dir = Join-Path $exercisesDir ("ch{0:D2}\solutions" -f $n)
    if (-not (Test-Path $dir)) { continue }
    # basic, intermediate, challenge: the order the book prints them.
    $order = @{ basic = 0; intermediate = 1; challenge = 2 }
    $files = @(Get-ChildItem $dir -File | Sort-Object { if ($order.ContainsKey($_.BaseName)) { $order[$_.BaseName] } else { 9 } }, Name)
    $sqlFiles += @($files | Where-Object { $_.Extension -eq '.sql' })
    $csFiles += @($files | Where-Object { $_.Extension -eq '.cs' })
}

if ($sqlFiles.Count -and -not $psql) { throw "psql not found. Set the PSQL environment variable." }

foreach ($f in $sqlFiles) { Test-SqlSolution $f (Get-Label $f) }

if ($csFiles.Count) {
    if ($SkipCs) {
        foreach ($f in $csFiles) { Write-Host "[ -- ] $(Get-Label $f) (C# compile skipped: -SkipCs)" }
    } else {
        Test-CsSolutions $csFiles
    }
}

Write-Host ""
Write-Host "exercises: $($script:pass) passed, $($script:fail) failed"
if ($script:fail -gt 0) { exit 1 }
