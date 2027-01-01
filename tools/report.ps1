# The pages of test-output: an index.md for each watch, each level and all levels together.
# Used by runtests.ps1. Must work in Windows PowerShell 5.1 and in PowerShell 7 on Linux.
#
#   test-output/index.md                    the newest result of every level
#   test-output/<level>/index.md            every watch of a level
#   test-output/<level>/<watch>/index.md    every test or picture of one watch
#
# Each watch folder also has a result.json. The two upper pages are made from those, so running
# one watch again keeps the others.
$outputRoot = Join-Path $root 'test-output'
# From a watch folder up to the project, for links to the source.
$up = '../../..'

function Write-Text([string]$Path, $Lines) {
    # Without a byte order mark, which Out-File would add in 5.1.
    [IO.File]::WriteAllText($Path, ((@($Lines) -join "`n") + "`n"))
}
# A table cell ends at a | and a line break.
function Format-Cell([string]$Text) { return ($Text -replace '\|', '\|' -replace '<', '&lt;' -replace '\s*[\r\n]+\s*', ' ').Trim() }
function Format-Seconds([int]$Seconds) {
    if ($Seconds -lt 60) { return "$Seconds s" }
    return "$([int][Math]::Floor($Seconds / 60)) min $($Seconds % 60) s"
}
# For the Result columns. Written as numbers because 5.1 misreads emoji in a script.
$yes = [string][char]0x2705   # green check mark
$no = [string][char]0x274C    # red cross
$words = @{ passed = 'passed'; failed = 'FAILED'; unfinished = 'DID NOT FINISH' }

# --- what the source says ------------------------------------------------------
# The comment right above something in a file is its description, so each is written once.
function Get-CommentAbove([string[]]$Lines, [int]$At, [string]$Mark) {
    $found = @()
    for ($i = $At - 1; $i -ge 0 -and $Lines[$i].Trim().StartsWith($Mark); $i--) { $found = @($Lines[$i].Trim().Substring($Mark.Length).Trim()) + $found }
    return , $found
}

# Every unit test: module.function -> file, line and what it checks.
function Get-UnitTests {
    $tests = [ordered]@{}
    $bare = @()
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'tests') -Filter '*.mc' | Sort-Object Name) {
        $lines = [IO.File]::ReadAllLines($file.FullName)
        $module = ''
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^module (\w+)') { $module = $Matches[1] }
            if ($lines[$i] -notmatch '^\s+function (\w+)' -or $i -eq 0 -or $lines[$i - 1].Trim() -ne '(:test)') { continue }
            $name = "$module.$($Matches[1])"
            $about = (Get-CommentAbove $lines ($i - 1) '//') -join ' '
            if (-not $about) { $bare += "$name (tests/$($file.Name), line $($i + 1))" }
            $tests[$name] = [pscustomobject]@{ Name = $name; File = "tests/$($file.Name)"; Line = $i + 1; About = $about }
        }
    }
    if ($bare) { Stop-WithError "these tests need a comment above (:test) that says what they check: $($bare -join ', ')" }
    return $tests
}

# Every state in scenarios.local: name -> line, definition, description and unit tests.
function Get-ScenarioNotes {
    $notes = @{}
    $lines = [IO.File]::ReadAllLines((Join-Path $root 'scenarios.local'))
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^([\w-]+)\s*:\s*(.+?)\s*$') { continue }
        $note = [pscustomobject]@{ Name = $Matches[1]; Line = $i + 1; State = $Matches[2]; Shows = ''; Tests = @() }
        $comment = Get-CommentAbove $lines $i '#'
        $note.Shows = @($comment | Where-Object { $_ -notlike 'Tests:*' }) -join ' '
        $note.Tests = @($comment | Where-Object { $_ -like 'Tests:*' } | ForEach-Object { $_.Substring(6).Trim() -split '\s+' })
        $notes[$note.Name] = $note
    }
    return $notes
}

function Assert-TestsExist([string[]]$Names, [string]$Where) {
    foreach ($name in $Names) {
        if (-not $unitTests.Contains($name)) { Stop-WithError "$Where names a unit test '$name' that isn't in tests/" }
    }
}
function Format-TestLink([string]$Name) {
    $test = $unitTests[$Name]
    return "[$Name]($up/$($test.File)#L$($test.Line))"
}

# --- one watch -----------------------------------------------------------------
# Empties a folder of an earlier run and says so, in case this run never gets to its end.
function Start-Result([string]$Name) {
    $folder = Join-Path (Join-Path $outputRoot $Level) $Name
    if (Test-Path -LiteralPath $folder) {
        try { Get-ChildItem -LiteralPath $folder -Force | Remove-Item -Recurse -Force }
        catch { Stop-WithError "can't clear test-output/$Level/${Name}: $($_.Exception.Message) Close what uses it, then run again." }
    }
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    $now = Get-Date
    $result = [pscustomobject]@{
        name = $Name; status = 'unfinished'; summary = 'the run was stopped or crashed'
        when = $now.ToString('MMM d, yyyy, h:mm tt', [Globalization.CultureInfo]::InvariantCulture)
        stamp = [long]($now.ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds
        seconds = 0
    }
    Save-Result $folder $result @('The run was stopped or crashed, or is still going. Nothing here is a result.')
    return [pscustomobject]@{ Folder = $folder; Result = $result; Clock = [Diagnostics.Stopwatch]::StartNew() }
}
function Save-Result([string]$Folder, $Result, [string[]]$Body) {
    $took = if ($Result.status -eq 'unfinished') { '' } else { " It took $(Format-Seconds $Result.seconds)." }
    $top = "# $Level, $($Result.name): $($words[$Result.status])", '',
        "**$($Result.summary)**. Started $($Result.when).$took", '', "[All of $Level](../index.md) | [All levels](../../index.md)", ''
    Write-Text (Join-Path $Folder 'index.md') ($top + $Body)
    Write-Text (Join-Path $Folder 'result.json') (ConvertTo-Json $Result)
    Update-Pages
}
function Complete-Result($Run, [bool]$Passed, [string]$Summary, [string[]]$Body) {
    $Run.Result.status = if ($Passed) { 'passed' } else { 'failed' }
    $Run.Result.summary = $Summary
    $Run.Result.seconds = [int]$Run.Clock.Elapsed.TotalSeconds
    Save-Result $Run.Folder $Run.Result $Body
}
# The lines that say what went wrong, or the last ones if none does.
function Get-Trouble([string[]]$Lines) {
    $errors = @($Lines | Where-Object { $_ -match '\berror\b|exception|timed out|did not finish|unable to|not found' -and $_ -notmatch 'errors=0' })
    if (-not $errors) { $errors = @($Lines | Where-Object { $_.Trim() } | Select-Object -Last 15) }
    return @('```text') + @($errors | Select-Object -First 30) + @('```')
}

# What a failed test said, without the list of calls. That stays in the log.
function Format-Reason([string[]]$Lines, [string]$Name) {
    $reason = @(); $where = ''
    $function = ($Name -split '\.')[-1]
    foreach ($line in $Lines) {
        if ($line -match "^- $function\(\) at .*\.mc:(\d+)") { $where = " (line $($Matches[1]))" }
        if ($line -match '^(Stack:|- )' -or $line -in 'Error: Unhandled Exception', 'Details: Failed invoking <symbol>') { continue }
        $reason += $line -replace '^(Exception: ASSERTION FAILED|Exception|Error|ERROR \([\d:]+\)): ', ''
    }
    return ($reason -join ' ') + $where
}

# Turns the output of a unit test run into a page. Returns whether every test passed.
function Complete-UnitResult($Run, [bool]$Passed, [string[]]$Lines) {
    # The compiler speaks first, then the tests.
    $start = -1
    for ($i = 0; $i -lt $Lines.Count -and $start -lt 0; $i++) { if ($Lines[$i] -match '^(Running tests on|-{20,}|Executing test )') { $start = $i } }
    $built = @($Lines -match 'BUILD SUCCESSFUL').Count -gt 0
    $buildLines = if ($start -lt 0) { $Lines } else { @($Lines | Select-Object -First $start) }
    $testLines = if ($start -lt 0) { @() } else { @($Lines | Select-Object -Skip $start) }
    $logs = Join-Path $Run.Folder 'logs'
    Write-Text (Join-Path $logs 'build.log') $buildLines
    $links = '[Build log](logs/build.log)'
    if ($start -ge 0) {
        Write-Text (Join-Path $logs 'tests.log') $testLines
        $links = "[Test log](logs/tests.log) | $links"
    }
    $note = 'The app in `build/` is a test build: the face with the unit tests in it, which the simulator ran. It is not a release build.'
    if (-not $built) {
        Complete-Result $Run $false 'The build failed, so no test ran' (@($links, '', '## What the compiler said', '') + (Get-Trouble $buildLines))
        return $false
    }

    $found = @{}; $said = @{}; $name = ''
    foreach ($line in $testLines) {
        if ($line -match '^Executing test ([\w.]+?)\.*$') { $name = $Matches[1]; $said[$name] = @() }
        elseif ($line -match '^-{20,}$|^=+$') { $name = '' }
        elseif ($name -and $line -match '^(PASS|FAIL|ERROR)$') { $found[$name] = $Matches[1]; $name = '' }
        elseif ($name -and $line.Trim() -and $line -notmatch '^DEBUG') { $said[$name] += $line.Trim() }
    }
    if ($said.Count -eq 0) {
        Complete-Result $Run $false 'The build worked, but no test started' (@($links, '', '## What the simulator said', '') + (Get-Trouble $(if ($testLines) { $testLines } else { $buildLines })))
        return $false
    }
    $good = @($unitTests.Keys | Where-Object { $found[$_] -eq 'PASS' })
    $bad = @($unitTests.Keys | Where-Object { $found[$_] -ne 'PASS' })
    $allPassed = $Passed -and $bad.Count -eq 0
    $body = @($links, '')
    if ($bad) {
        $body += '## Failed', '', '| Test | Result | What went wrong | What it checks |', '| --- | --- | --- | --- |'
        foreach ($key in $bad) {
            $why = if ($said[$key]) { Format-Reason $said[$key] $key } elseif ($said.ContainsKey($key)) { 'It said nothing. See the test log.' } else { 'Did not run: an earlier test stopped the run' }
            $body += "| $(Format-TestLink $key) | $no | $(Format-Cell $why) | $(Format-Cell $unitTests[$key].About) |"
        }
        $body += ''
    } elseif (-not $Passed) {
        $body += '## What went wrong', '', 'Every test passed, but the run itself failed.', ''
        $body += Get-Trouble $testLines
        $body += ''
    }
    foreach ($group in $good | Group-Object { $unitTests[$_].File }) {
        $body += "## $(Split-Path $group.Name -Leaf)", '', '| Test | Result | What it checks |', '| --- | --- | --- |'
        foreach ($key in $group.Group) { $body += "| $(Format-TestLink $key) | $yes | $(Format-Cell $unitTests[$key].About) |" }
        $body += ''
    }
    Complete-Result $Run $allPassed "$($good.Count) of $($unitTests.Count) tests passed" ($body + $note)
    return $allPassed
}

# Turns the groups of pictures into a page. Returns whether all were saved.
function Complete-PictureResult($Run, [bool]$Built, $Groups, [string[]]$BuildLines, [string[]]$Lines) {
    Write-Text (Join-Path $Run.Folder 'logs/build.log') $BuildLines
    if (-not $Built) {
        Complete-Result $Run $false 'The build failed, so there are no pictures' (@('[Build log](logs/build.log)', '', '## What the compiler said', '') + (Get-Trouble $BuildLines))
        return
    }
    Write-Text (Join-Path $Run.Folder 'logs/pictures.log') $Lines
    $tiles = @($Groups | ForEach-Object { $_.Tiles })
    $missing = @($tiles | Where-Object { -not $_.Saved })
    $broken = @($Groups | Where-Object { -not $_.Passed })
    $body = @('[Picture log](logs/pictures.log) | [Build log](logs/build.log)', '',
        'Saved is not the same as right: **look at them**. The simulator took these, not a watch.', '')
    if ($broken) {
        $body += '## Failed', ''
        foreach ($group in $broken) {
            $names = @($group.Tiles | Where-Object { -not $_.Saved } | ForEach-Object { $_.Label })
            $body += "- **$($group.Overview) was not made.** Missing or empty: $($names -join ', ')"
        }
        $body += ''
    }
    $body += '## Overviews', ''
    foreach ($group in $Groups | Where-Object { $_.Passed }) { $body += "### Overview: $($group.Title)", '', "![$($group.Title)](pictures/$($group.Overview))", '', "[Each picture with its text](#$($group.Name))", '' }
    foreach ($group in $Groups) {
        $body += "## $($group.Title)", ''
        foreach ($tile in $group.Tiles) {
            $body += "### $($tile.Label)", ''
            $body += if ($tile.Saved) { "![$($tile.Label)](pictures/$($group.Name)/$($tile.File))" } else { '**No picture.** See the picture log.' }
            $body += '', "- **Shows:** $($tile.Shows)", "- **Made by:** $($tile.Made), in $($group.Source)"
            if ($tile.Tests) { $body += "- **Related unit test:** $(@($tile.Tests | ForEach-Object { Format-TestLink $_ }) -join ', ')" }
            $body += ''
        }
    }
    $summary = "$($tiles.Count - $missing.Count) of $($tiles.Count) pictures saved"
    Complete-Result $Run ($broken.Count -eq 0) $summary $body
}

# --- the two upper pages ---------------------------------------------------------
function Get-PlannedNames([string]$Name) {
    $wanted = $levels[$Name]
    $names = @()
    if ($wanted.Contains('export')) { $names += 'release' }
    $names += @($wanted['build']) + @($wanted['unit'])
    $names += @($wanted.Keys | Where-Object { $_ -like 'pictures.*' } | ForEach-Object { $_.Substring(9) })
    return @($names | Where-Object { $_ } | Select-Object -Unique)
}

function Update-Pages {
    $top = @('# Test results', '', 'The newest result of every level. Each run replaces only the watches it ran.', '',
        '| Level | Result | Watches | Last run |', '| --- | --- | --- | --- |')
    foreach ($name in $levels.Keys) {
        $folder = Join-Path $outputRoot $name
        $planned = Get-PlannedNames $name
        $results = @{}
        foreach ($file in Get-ChildItem -Path (Join-Path $folder '*/result.json') -ErrorAction SilentlyContinue) {
            $result = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
            $results[[string]$result.name] = $result
        }
        if ($results.Count -eq 0) { $top += "| $name | not run on this computer | $($planned.Count) | |"; continue }

        $extra = @($results.Keys | Where-Object { $_ -notin $planned } | Sort-Object)
        $failed = @($results.Values | Where-Object { $_.status -ne 'passed' })
        $waiting = @($planned | Where-Object { -not $results.ContainsKey($_) })
        $state = if ($failed) { "FAILED, $($failed.Count) of $($results.Count)" } elseif ($waiting) { "passed so far, $($waiting.Count) not run" } else { 'passed' }
        $newest = $results.Values | Sort-Object stamp | Select-Object -Last 1
        $top += "| [$name]($name/index.md) | $(if ($failed) { "$no $($failed.Count) of $($results.Count) failed" } elseif ($waiting) { "$yes $($waiting.Count) not run yet" } else { $yes }) | $($results.Count - $extra.Count) of $($planned.Count) | $($newest.when) |"

        $page = @("# ${name}: $state", '', '[All levels](../index.md)', '', '| Watch | Result | Details | Started | Time |', '| --- | --- | --- | --- | --- |')
        foreach ($watch in $planned + $extra) {
            $label = if ($watch -eq 'release') { 'every watch, release build' } elseif ($watch -in $extra) { "$watch (extra)" } else { $watch }
            $result = $results[$watch]
            if (-not $result) { $page += "| $label | not run | | | |"; continue }
            $word = if ($result.status -eq 'passed') { $yes } else { $no }
            $time = if ($result.status -eq 'unfinished') { '' } else { Format-Seconds $result.seconds }
            $page += "| [$label]($watch/index.md) | $word | $(Format-Cell $result.summary) | $($result.when) | $time |"
        }
        if ($extra) { $page += '', 'Extra: run by name, not part of the level.' }
        Write-Text (Join-Path $folder 'index.md') $page
    }
    Write-Text (Join-Path $outputRoot 'index.md') $top
}
