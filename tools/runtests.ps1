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
$current = $null
foreach ($line in Get-Content -LiteralPath 'tests/levels.conf') {
    $line = ($line -replace '#.*', '').Trim()
    if (-not $line) { continue }
    if ($line -match '^\[([\w-]+)\]$') {
        $current = [ordered]@{}
        $levels[$Matches[1]] = $current
    } elseif ($line -match '^\[overview\.([\w-]+)\]$') {
        $current = [ordered]@{}
        $overviews[$Matches[1]] = $current
    } elseif ($null -ne $current -and $line -match '^(build|unit|export|pictures\.\w+|overviews|scenarios|setting|skip|state)\s*=\s*(.+)$') {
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

# --- the two ways to run a step ----------------------------------------------
$image = $env:GARMIN_IMAGE
$ciqkit = ''
if (-not $image) {
    $found = Get-Command 'ciqkit.cmd' -ErrorAction SilentlyContinue
    $ciqkit = if ($found) { $found.Source } else { Join-Path $root '..\garmin-connectiq-devkit\ciqkit.cmd' }
    if (-not (Test-Path -LiteralPath $ciqkit)) { Stop-WithError 'ciqkit not found. Run install.cmd in garmin-connectiq-devkit.' }
    $env:CIQKIT_PROJECT = $root
}

# Windows PowerShell 5.1 treats a program's error output as a failure under 'Stop', and the
# compiler prints its warnings there, so only the exit code decides.
function Invoke-Program([string]$Program, [string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    & $Program @Arguments 2>&1 | ForEach-Object { Write-Host ([string]$_) }
    return ($LASTEXITCODE -eq 0)
}
function Invoke-Garmin([string]$Step, [string]$Device) {
    if ($image) {
        # A new container per step, so every test starts with a fresh simulator.
        return Invoke-Program 'docker' @('run', '--rm', '-v', "${root}:/app", '-w', '/app',
            '--entrypoint', '/bin/bash', $image, 'tools/garmin-linux.sh', $Step, $Device)
    }
    $command = if ($Step -eq 'unit') { 'test' } else { $Step }
    return Invoke-Program $ciqkit @(@($command, $Device) | Where-Object { $_ })
}
if (-not $image) { . (Join-Path $PSScriptRoot 'pictures.ps1') }

# --- run every step, even after a failure, so one run shows all the problems ---
$results = @()
function Add-Result([string]$Name, [bool]$Passed) {
    $script:results += [pscustomobject]@{ Name = $Name; Passed = $Passed }
}

$pictures = @($plan.Keys | Where-Object { $_ -like 'pictures.*' })
if ($pictures -and $image) { Stop-WithError "level '$Level' takes pictures, which needs ciqkit on Windows" }
if ($pictures -and $Watch) {
    $pictures = @($pictures | Where-Object { $_ -eq "pictures.$Watch" })
    if (-not $pictures) { Stop-WithError "level '$Level' has no pictures.$Watch line in tests/levels.conf" }
}

if ($plan.Contains('export') -and $plan['export'][0] -eq 'yes' -and -not $Watch) {
    Write-Host "`n==> Release build for every watch"
    Add-Result 'release build, every watch' (Invoke-Garmin 'export' '')
}
foreach ($step in 'build', 'unit') {
    if (-not $plan.Contains($step)) { continue }
    $devices = if ($Watch) { @($Watch) } else { $plan[$step] }
    foreach ($device in $devices) {
        Write-Host "`n==> $step $device"
        Add-Result "$step $device" (Invoke-Garmin $step $device)
    }
}
$subjects = @($plan['overviews'] | Where-Object { $_ })
foreach ($name in $subjects) {
    if (-not $overviews.Contains($name)) { Stop-WithError "level '$Level' wants an overview '$name', but tests/levels.conf has no [overview.$name]" }
    if (-not ($overviews[$name].scenarios -or ($overviews[$name].setting -and $overviews[$name].state))) { Stop-WithError "[overview.$name] in tests/levels.conf needs scenarios, or a setting and a state" }
}
foreach ($key in $pictures) {
    $device = $key.Substring('pictures.'.Length)
    Write-Host "`n==> pictures $device"
    foreach ($part in Invoke-Pictures $device $plan[$key] $subjects) { Add-Result $part.Name $part.Passed }
}

$failed = @($results | Where-Object { -not $_.Passed })
Write-Host "`n==> Level '$Level'"
foreach ($r in $results) { Write-Host "  $(if ($r.Passed) { 'ok    ' } else { 'FAILED' }) $($r.Name)" }
if (-not $image -and $results.Name -like 'unit *') { Write-Host 'The text of each test run is in test-output\results.' }
if ($pictures) { Write-Host "Overviews are in test-output\pictures\$Level\<watch>, single pictures in the gallery folder there. Taking them proves nothing: look at them." }
if ($results.Count -eq 0) { Stop-WithError "level '$Level' has nothing to run" }
if ($failed) { Write-Host "$($failed.Count) of $($results.Count) steps failed."; exit 1 }
Write-Host "All $($results.Count) steps passed."
exit 0
