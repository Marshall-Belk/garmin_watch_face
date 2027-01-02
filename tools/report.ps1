# The pages of test-output: a results.md for each watch, each run and all levels together.
# Used by runtests.ps1. Must work in Windows PowerShell 5.1 and in PowerShell 7 on Linux.
#
#   test-output/results.md                           the newest run of every level
#   test-output/<level>/<date_time>/results.md       every watch of one run
#   test-output/<level>/<date_time>/<watch>/results.md    every test or picture of one watch
#
# Each run also has a run.json. The top page is made from those.
$outputRoot = Join-Path $root 'test-output'
# From a watch folder up to the project, for links to the source.
$up = '../../../..'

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

function Format-TestLink([string]$Name) {
    $test = $unitTests[$Name]
    return "[$Name]($up/$($test.File)#L$($test.Line))"
}

# --- one run -------------------------------------------------------------------
# Makes the folder of this run, named after the local time so that the newest sorts last. Dashes,
# because Windows allows no colon in a name. $Planned: everything that gets a folder in it.
function Start-Run([string]$Name, [string]$Command, [string[]]$Planned) {
    $levelFolder = Join-Path $outputRoot $Name
    New-Item -ItemType Directory -Force -Path $levelFolder | Out-Null
    while ($true) {
        $now = Get-Date
        $stamp = $now.ToString('yyyy-MM-dd_HH-mm-ss', [Globalization.CultureInfo]::InvariantCulture)
        $folder = Join-Path $levelFolder $stamp
        # Without -Force this fails if the folder exists. Another run started in this second then,
        # so this one takes the next.
        try { New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null; break }
        catch { if (-not (Test-Path -LiteralPath $folder)) { throw } }
        Start-Sleep -Milliseconds 200
    }
    $script:thisRun = [pscustomobject]@{
        Folder = $folder; Path = "test-output/$Name/$stamp"; Level = $Name; Planned = $Planned
        Clock = [Diagnostics.Stopwatch]::StartNew(); Results = @{}
        Info = [pscustomobject]@{ level = $Name; folder = $stamp; command = $Command; status = 'unfinished'; summary = ''; when = (Format-When $now); seconds = 0 }
    }
    Update-Pages
}
function Complete-Run([bool]$Passed) {
    $info = $script:thisRun.Info
    $info.status = if ($Passed) { 'passed' } else { 'failed' }
    $info.seconds = [int]$script:thisRun.Clock.Elapsed.TotalSeconds
    Update-Pages
}
function Format-When([datetime]$Time) { return $Time.ToString('MMM d, yyyy, h:mm tt', [Globalization.CultureInfo]::InvariantCulture) }

# Deletes the oldest runs of this level. Only folders directly in it that are named exactly like
# a run, and no links to another folder. Directory.Delete doesn't follow links further down.
function Remove-OldRuns([int]$Keep) {
    $levelFolder = Get-Item -LiteralPath (Split-Path $script:thisRun.Folder -Parent)
    if ((Get-Item -LiteralPath $outputRoot).Attributes -band [IO.FileAttributes]::ReparsePoint -or $levelFolder.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
    $runs = @(Get-ChildItem -LiteralPath $levelFolder.FullName -Directory | Where-Object {
        $_.Name -cmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\z' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    } | Sort-Object Name -Descending)
    foreach ($old in $runs | Select-Object -Skip $Keep) {
        if ($old.FullName -eq $script:thisRun.Folder) { continue }
        try { [IO.Directory]::Delete($old.FullName, $true); Write-Host "Deleted an old run: $($old.Name) (tests.yaml keeps $Keep)" }
        catch { Write-Host "Couldn't delete the old run $($old.Name): $($_.Exception.InnerException.Message)" }
    }
}

# --- one watch -----------------------------------------------------------------
# Makes its folder and says it isn't finished, in case this run never gets to its end.
function Start-Result([string]$Name) {
    $folder = Join-Path $script:thisRun.Folder $Name
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    $result = [pscustomobject]@{ name = $Name; status = 'unfinished'; summary = 'still going, or stopped halfway'; when = (Format-When (Get-Date)); seconds = 0 }
    Save-Result $folder $result @('This is still going, or was stopped or crashed. Nothing here is a result.')
    return [pscustomobject]@{ Folder = $folder; Result = $result; Clock = [Diagnostics.Stopwatch]::StartNew() }
}
function Save-Result([string]$Folder, $Result, [string[]]$Body) {
    $took = if ($Result.status -eq 'unfinished') { '' } else { " It took $(Format-Seconds $Result.seconds)." }
    $top = "# $Level, $($Result.name): $($words[$Result.status])", '',
        "**$($Result.summary)**. Started $($Result.when).$took", '', "[All of this run](../results.md) | [All levels](../../../results.md)", ''
    Write-Text (Join-Path $Folder 'results.md') ($top + $Body)
    $script:thisRun.Results[[string]$Result.name] = $Result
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
            $body += "- **$(if ($group.Overview) { "$($group.Overview) was not made" } else { "$($group.Title) failed" }).** Missing or empty: $($names -join ', ')"
        }
        $body += ''
    }
    $body += '## Overviews', ''
    foreach ($group in $Groups | Where-Object { $_.Passed -and $_.Overview }) { $body += "### Overview: $($group.Title)", '', "![$($group.Title)](pictures/$($group.Overview))", '', "[Each picture with its text](#$($group.Name))", '' }
    foreach ($group in $Groups) {
        $body += "## $($group.Title)", ''
        foreach ($tile in $group.Tiles) {
            $body += "### $($tile.Label)", ''
            $body += if ($tile.Saved) { "![$($tile.Label)](pictures/$($group.Name)/$($tile.File))" } else { '**No picture.** See the picture log.' }
            $body += '', "- **Shows:** $($tile.Shows)", "- **Look for:** $($tile.LookFor)", "- **Made by:** $($tile.Made), $($group.Source)"
            if ($tile.Tests) { $body += "- **Related unit test:** $(@($tile.Tests | ForEach-Object { Format-TestLink $_ }) -join ', ')" }
            $body += ''
        }
    }
    $summary = "$($tiles.Count - $missing.Count) of $($tiles.Count) pictures saved"
    Complete-Result $Run ($broken.Count -eq 0) $summary $body
}

# --- the two upper pages ---------------------------------------------------------
function Update-Pages {
    $run = $script:thisRun
    $info = $run.Info
    $good = @($run.Results.Values | Where-Object { $_.status -eq 'passed' }).Count
    $info.summary = if ($run.Planned.Count -eq 1 -and $run.Results.Count) { "$($run.Planned[0]): $(@($run.Results.Values)[0].summary)" } else { "$good of $($run.Planned.Count) watches passed" }

    $took = if ($info.status -eq 'unfinished') { ' Still going, or stopped halfway.' } else { " It took $(Format-Seconds $info.seconds)." }
    $page = @("# $($info.level): $($words[$info.status])", '', "``$($info.command)``, started $($info.when).$took", '', '[All levels](../../results.md)', '',
        '| Watch | Result | Details | Time |', '| --- | --- | --- | --- |')
    foreach ($name in $run.Planned) {
        $result = $run.Results[$name]
        if (-not $result) { $page += "| $name | not run | | |"; continue }
        $time = if ($result.status -eq 'unfinished') { '' } else { Format-Seconds $result.seconds }
        $page += "| [$name]($name/results.md) | $(if ($result.status -eq 'passed') { $yes } else { $no }) | $(Format-Cell $result.summary) | $time |"
    }
    Write-Text (Join-Path $run.Folder 'results.md') $page
    Write-Text (Join-Path $run.Folder 'run.json') (ConvertTo-Json $info)

    $top = @('# Test results', '', 'The newest run of every level. Older runs are in the folders beside it.', '',
        '| Level | Result | Details | Command | Started | Time |', '| --- | --- | --- | --- | --- | --- |')
    foreach ($name in $levels.Keys) {
        $files = @(Get-ChildItem -Path (Join-Path (Join-Path $outputRoot $name) '*/run.json') -ErrorAction SilentlyContinue | Sort-Object { $_.Directory.Name })
        if (-not $files) { $top += "| $name | not run on this computer | | | | |"; continue }
        $newest = Get-Content -LiteralPath $files[-1].FullName -Raw | ConvertFrom-Json
        $result = switch ($newest.status) { 'passed' { $yes } 'failed' { $no } default { "$no did not finish" } }
        $time = if ($newest.status -eq 'unfinished') { '' } else { Format-Seconds $newest.seconds }
        $top += "| [$name]($name/$($newest.folder)/results.md) | $result | $(Format-Cell $newest.summary) | ``$($newest.command)`` | $($newest.when) | $time |"
    }
    Write-Text (Join-Path $outputRoot 'results.md') $top
}
