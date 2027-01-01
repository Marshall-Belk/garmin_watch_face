# Runs one test level from tests/levels.conf.
#
#   runtests                 list the levels
#   runtests quick           run a level
#   runtests quick fr55      run it on another watch instead
#
# On a PC the work is done by ciqkit. When GARMIN_IMAGE names a Docker image that holds the
# Garmin SDK, as on GitHub, it is done there by tools/garmin-linux.sh, because ciqkit only
# runs on Windows. Must work in Windows PowerShell 5.1 and in PowerShell 7 on Linux.
param([string]$Level = '', [string]$Watch = '')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $root

function Stop-WithError([string]$Message) {
    [Console]::Error.WriteLine("runtests: $Message")
    exit 1
}

# --- read the levels ---------------------------------------------------------
$levels = [ordered]@{}
$overviews = @{}
# Where each section and picture line is, for links: overview.battery, look/pictures.fr265.
$lineOf = @{}
$current = $null
$number = 0
foreach ($line in Get-Content -LiteralPath 'tests/levels.conf') {
    $number++
    $line = ($line -replace '#.*', '').Trim()
    if (-not $line) { continue }
    if ($line -match '^\[([\w-]+)\]$') {
        $current = [ordered]@{}
        $levels[$Matches[1]] = $current
        $section = $Matches[1]
    } elseif ($line -match '^\[overview\.([\w-]+)\]$') {
        $current = [ordered]@{}
        $overviews[$Matches[1]] = $current
        $section = "overview.$($Matches[1])"
        $lineOf[$section] = $number
    } elseif ($null -ne $current -and $line -match '^(build|unit|export|pictures\.\w+|overviews|scenarios|setting|skip|state|table|shows|tests)\s*=\s*(.+)$') {
        $lineOf["$section/$($Matches[1])"] = $number
        $current[$Matches[1]] = @($Matches[2] -split '\s+')
    } else {
        Stop-WithError "tests/levels.conf has a line I can't read: $line"
    }
}
if (-not $Level) {
    Write-Host "Usage: runtests <level> [watch]`nLevels: $($levels.Keys -join ', ') (defined in tests/levels.conf)"
    exit 0
}
if (-not $levels.Contains($Level)) { Stop-WithError "no level '$Level'. Levels: $($levels.Keys -join ', ')" }
$plan = $levels[$Level]
# A watch is also the name of the folder that gets emptied, so only real ones pass.
$known = @(([xml](Get-Content -LiteralPath 'manifest.xml' -Raw)).SelectNodes('//*[local-name()="product"]') | ForEach-Object { $_.id })
$named = @($Watch) + @($plan['build']) + @($plan['unit']) + @($plan.Keys | Where-Object { $_ -like 'pictures.*' } | ForEach-Object { $_.Substring(9) })
foreach ($name in $named | Where-Object { $_ }) {
    if ($name -cnotin $known) { Stop-WithError "no watch '$name' in manifest.xml" }
}

# --- the two ways to run a step ----------------------------------------------
$image = $env:GARMIN_IMAGE
$ciqkit = ''
if (-not $image) {
    $found = Get-Command 'ciqkit.cmd' -ErrorAction SilentlyContinue
    $ciqkit = if ($found) { $found.Source } else { Join-Path $root '..\garmin-connectiq-devkit\ciqkit.cmd' }
    if (-not (Test-Path -LiteralPath $ciqkit)) { Stop-WithError 'ciqkit not found. Run install.cmd in garmin-connectiq-devkit.' }
    $env:CIQKIT_PROJECT = $root
}

# Everything the programs said since this was last cleared, for the logs.
$said = New-Object System.Collections.Generic.List[string]
# Windows PowerShell 5.1 treats a program's error output as a failure under 'Stop', and the
# compiler prints its warnings there, so only the exit code decides.
function Invoke-Program([string]$Program, [string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    # ciqkit's own copy of the test log is removed again, so its path would lead nowhere.
    & $Program @Arguments 2>&1 | Where-Object { "$_" -notlike 'Test log: *' } | ForEach-Object {
        Write-Host ([string]$_)
        foreach ($line in ([string]$_) -split '\r?\n') { $script:said.Add($line) }
    }
    return ($LASTEXITCODE -eq 0)
}
# Runs a step for a watch. The app goes into test-output/<level>/<watch>/build, or for
# 'export' into test-output/<level>/release.
function Invoke-Garmin([string]$Step, [string]$Device) {
    $folder = if ($Step -eq 'export') { "test-output/$Level/release" } else { "test-output/$Level/$Device/build" }
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    if ($image) {
        # A new container per step, so every test starts with a fresh simulator.
        return Invoke-Program 'docker' @('run', '--rm', '-v', "${root}:/app", '-w', '/app',
            '--entrypoint', '/bin/bash', $image, 'tools/garmin-linux.sh', $Step, $folder, $Device)
    }
    $before = $env:CIQKIT_BIN, $env:CIQKIT_TEST_DIR
    $env:CIQKIT_BIN = Join-Path $root $folder
    # ciqkit test makes its own folders, builds and results, in the one it is given.
    $env:CIQKIT_TEST_DIR = Join-Path $root "$folder/ciqkit"
    try {
        $command = if ($Step -eq 'unit') { 'test' } else { $Step }
        $passed = Invoke-Program $ciqkit @(@($command, $Device) | Where-Object { $_ })
        if (Test-Path -LiteralPath "$folder/ciqkit/builds") { Get-ChildItem -LiteralPath "$folder/ciqkit/builds" -File | Move-Item -Destination $folder -Force }
        return $passed
    } finally { $env:CIQKIT_BIN, $env:CIQKIT_TEST_DIR = $before }
}
# What the compiler and ciqkit leave beside an app and nobody needs. The text of a test run is
# in logs/ by then.
function Remove-WorkFolders([string]$Folder) {
    foreach ($name in 'ciqkit', 'gen', 'mir', 'internal-mir') {
        $path = Join-Path $Folder $name
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
. (Join-Path $PSScriptRoot 'report.ps1')
if (-not $image) { . (Join-Path $PSScriptRoot 'pictures.ps1') }

# --- check the plan before running anything ------------------------------------
$unitTests = Get-UnitTests
$pictures = @($plan.Keys | Where-Object { $_ -like 'pictures.*' })
if ($pictures -and $image) { Stop-WithError "level '$Level' takes pictures, which needs ciqkit on Windows" }
if ($pictures -and $Watch) {
    $pictures = @($pictures | Where-Object { $_ -eq "pictures.$Watch" })
    if (-not $pictures) { Stop-WithError "level '$Level' has no pictures.$Watch line in tests/levels.conf" }
}
$subjects = @($plan['overviews'] | Where-Object { $_ })
if ($pictures) {
    $scenarioNotes = Get-ScenarioNotes
    foreach ($key in $pictures) { $null = Get-ScenarioTiles $plan[$key] }
    foreach ($name in $subjects) { Assert-Subject $name }
}

# --- run every step, even after a failure, so one run shows all the problems ---
$results = @()
function Add-Result([string]$Name, [bool]$Passed) {
    $script:results += [pscustomobject]@{ Name = $Name; Passed = $Passed }
}

if ($plan.Contains('export') -and $plan['export'][0] -eq 'yes' -and -not $Watch) {
    Write-Host "`n==> Release build for every watch"
    $run = Start-Result 'release'
    $said.Clear()
    $passed = Invoke-Garmin 'export' ''
    Write-Text (Join-Path $run.Folder 'build.log') $said
    Remove-WorkFolders $run.Folder
    $body = @('[Build log](build.log)', '', 'The `.iq` file here is the release build: one package with the app for every watch, as the store wants it. The test apps in the other folders are not release builds.')
    if (-not $passed) { $body = @('[Build log](build.log)', '', '## What the compiler said', '') + (Get-Trouble $said) }
    Complete-Result $run $passed $(if ($passed) { 'Release build of every watch' } else { 'The release build failed' }) $body
    Add-Result 'release build, every watch' $passed
}
$steps = @('build', 'unit' | Where-Object { $plan.Contains($_) })
$devices = @(if ($Watch) { if ($steps) { $Watch } } else { $steps | ForEach-Object { $plan[$_] } | Select-Object -Unique })
foreach ($device in $devices) {
    $run = Start-Result $device
    New-Item -ItemType Directory -Force -Path (Join-Path $run.Folder 'logs') | Out-Null
    foreach ($step in $steps) {
        if (-not $Watch -and $device -notin $plan[$step]) { continue }
        Write-Host "`n==> $step $device"
        $said.Clear()
        $passed = Invoke-Garmin $step $device
        if ($step -eq 'unit') { $passed = Complete-UnitResult $run $passed $said.ToArray() }
        else {
            Write-Text (Join-Path $run.Folder 'logs/build.log') $said
            $body = @('[Build log](logs/build.log)', '')
            if (-not $passed) { $body += Get-Trouble $said }
            Complete-Result $run $passed $(if ($passed) { 'Compiled' } else { 'The build failed' }) $body
        }
        Add-Result "$step $device" $passed
    }
    Remove-WorkFolders (Join-Path $run.Folder 'build')
}
foreach ($key in $pictures) {
    $device = $key.Substring('pictures.'.Length)
    Write-Host "`n==> pictures $device"
    foreach ($part in Invoke-Pictures $device $plan[$key] $subjects) { Add-Result $part.Name $part.Passed }
}

$failed = @($results | Where-Object { -not $_.Passed })
Write-Host "`n==> Level '$Level'"
foreach ($r in $results) { Write-Host "  $(if ($r.Passed) { 'ok    ' } else { 'FAILED' }) $($r.Name)" }
if ($results.Count -eq 0) { Stop-WithError "level '$Level' has nothing to run" }
if (-not $image) { Write-Host "Results: test-output\$Level\index.md" }
if ($pictures) { Write-Host 'Saved pictures prove nothing: look at them.' }
if ($failed) { Write-Host "$($failed.Count) of $($results.Count) steps failed."; exit 1 }
Write-Host "Passed: $($results.Count) of $($results.Count) steps."
exit 0
