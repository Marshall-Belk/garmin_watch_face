# Runs one test level from tests/tests.yaml.
#
#   runtests                                     list the levels and the names it knows
#   runtests unit                                run a level on its own watches
#   runtests unit fr265, fr55                    on these watches instead
#   runtests unit 416x416 popular                a screen size, or a name from tests.yaml
#   runtests integration fr55 -only accents      only these pictures
#
# On a PC the work is done by ciqkit. When GARMIN_IMAGE names a Docker image that holds the
# Garmin SDK, as on GitHub, it is done there by tools/garmin-linux.sh, because ciqkit only
# runs on Windows. Must work in Windows PowerShell 5.1 and in PowerShell 7 on Linux.

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $root

function Stop-WithError([string]$Message) {
    [Console]::Error.WriteLine("runtests: $Message")
    exit 1
}
. (Join-Path $PSScriptRoot 'report.ps1')
. (Join-Path $PSScriptRoot 'test-config.ps1')

# --- what was asked ------------------------------------------------------------
# PowerShell turns "fr265, fr55" into two words and cmd leaves the comma on, so both a comma
# and a space separate. No param(): it would try to match -only itself.
$asked = @($args | ForEach-Object { $_ } | ForEach-Object { "$_" -split '[,\s]+' } | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })
$Level = if ($asked) { $asked[0] } else { '' }
$askedWatches = @(); $only = @(); $afterOnly = $false
foreach ($word in $asked | Select-Object -Skip 1) {
    if ($word -in '-only', '--only') { $afterOnly = $true }
    elseif ($word.StartsWith('-')) { Stop-WithError "I don't know '$word'. The only option is -only, for pictures: runtests integration fr55 -only accents" }
    elseif ($afterOnly) { $only += $word }
    else { $askedWatches += $word }
}

# --- what that means -----------------------------------------------------------
$known = @(([xml](Get-Content -LiteralPath 'manifest.xml' -Raw)).SelectNodes('//*[local-name()="product"]') | ForEach-Object { $_.id })
$unitTests = Get-UnitTests
$config = Get-TestConfig
$levels = $config.Levels
$pictureNames = "groups: $(@($config.Groups.Keys) -join ', '), all. Single pictures: $(@($config.Groups.Values | ForEach-Object { $_.Pictures.Keys }) -join ', ')"
$watchNames = "names: $(@(@($watchSets.Keys) + 'all') -join ', '). Screen sizes: $(@($screens.Keys) -join ', '). Or any watch in manifest.xml, such as fr265"

if (-not $Level) {
    Write-Host "Usage: runtests <level> [watches] [-only pictures]   (all defined in tests/tests.yaml)`n`nLevels:"
    foreach ($one in $levels.Values) {
        $what = switch ($one.Run) {
            'build' { 'compiles the app' } 'unit-tests' { "runs the $($unitTests.Count) unit tests" }
            'pictures' { "saves pictures of: $($one.Pictures -join ', ')" } default { "builds the store package for all $($known.Count) watches" }
        }
        Write-Host ("  {0,-12} {1}{2}" -f $one.Name, $what, $(if ($one.Watches) { ". Watches: $($one.Watches -join ', ')" }))
    }
    Write-Host "`nWatches: $watchNames`n`nPictures: $pictureNames"
    exit 0
}
$renamed = @{ 'quick' = 'unit'; 'push' = 'unit push'; 'full' = 'unit all, then runtests release'; 'look' = 'integration'; 'look-full' = "integration $(if ($askedWatches) { $askedWatches } else { 'fr265 venux1 fenix7 fr55' }) -only all" }
if (-not $levels.Contains($Level)) {
    if ($renamed.ContainsKey($Level)) { Stop-WithError "'$Level' has a new name. Use: runtests $($renamed[$Level])" }
    Stop-WithError "no level '$Level'. Levels: $(@($levels.Keys) -join ', ')"
}
$plan = $levels[$Level]
if ($askedWatches -and $plan.Run -eq 'store-package') { Stop-WithError "'$Level' makes one package for all $($known.Count) watches, so it can't take a watch. To compile for some, use: runtests smoke $($askedWatches -join ' ')" }
if ($afterOnly -and $plan.Run -ne 'pictures') { Stop-WithError "-only chooses pictures, and '$Level' takes none. Use it with: $(@($levels.Values | Where-Object { $_.Run -eq 'pictures' } | ForEach-Object { $_.Name }) -join ', ')" }
if ($afterOnly -and -not $only) { Stop-WithError "-only needs the pictures you want. Picture $pictureNames" }

$devices = @(if (-not $askedWatches) { $plan.Watches } else {
    foreach ($word in $askedWatches) {
        $found = @(Find-Watches $word)
        if (-not $found -and (Test-PictureName $config.Groups $word)) { Stop-WithError "'$word' is a picture, not a watch. Put -only before it: runtests integration -only $word" }
        if (-not $found) { Stop-WithError "'$word' is not a watch I know. Watch $watchNames" }
        # Of a size, one number can be enough. A name stands for more than one on purpose.
        $sizes = @(Find-Sizes $word)
        if ($sizes.Count -gt 1) { Stop-WithError "more than one screen size has $word. Use one of: $($sizes -join ', ')" }
        $found
    }
})
$devices = @($devices | Select-Object -Unique)
foreach ($word in $only) { if (-not (Test-PictureName $config.Groups $word)) { Stop-WithError "there is no picture '$word'. Picture $pictureNames" } }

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
# Runs a step for a watch. The app goes into the watch's folder of this run, in build, or for
# 'export' into the folder "package".
function Invoke-Garmin([string]$Step, [string]$Device) {
    $folder = if ($Step -eq 'export') { "$($script:thisRun.Path)/package" } else { "$($script:thisRun.Path)/$Device/build" }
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
# Compiles for several watches at once, each into its own folder, and returns what happened for
# each: its result page, whether it passed, and the compiler's text. Not more at a time than half the processors,
# or 4: more saves only a few seconds, because one compiler already uses several processors.
function Invoke-Builds([string[]]$Devices) {
    $limit = [Math]::Max(1, [Math]::Min(4, [int][Math]::Floor([Environment]::ProcessorCount / 2)))
    $waiting = New-Object System.Collections.Generic.Queue[string] (, $Devices)
    $running = @{}; $done = @{}
    $before = $env:CIQKIT_BIN
    try {
        while ($waiting.Count -or $running.Count) {
            while ($waiting.Count -and $running.Count -lt $limit) {
                $device = $waiting.Dequeue()
                $run = Start-Result $device
                $env:CIQKIT_BIN = Join-Path $run.Folder 'build'
                New-Item -ItemType Directory -Force -Path $env:CIQKIT_BIN | Out-Null
                $out = Join-Path $env:CIQKIT_BIN 'output.txt'
                $process = Start-Process -FilePath $ciqkit -ArgumentList 'build', $device -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError "$out.err"
                $null = $process.Handle  # 5.1 only reports ExitCode if the handle was opened early
                $running[$device] = [pscustomobject]@{ Run = $run; Process = $process; Files = @($out, "$out.err") }
            }
            Start-Sleep -Milliseconds 200
            foreach ($device in @($running.Keys | Where-Object { $running[$_].Process.HasExited })) {
                $one = $running[$device]
                $one.Process.WaitForExit()
                $one.Run.Clock.Stop()
                $lines = @($one.Files | ForEach-Object { Get-Content -LiteralPath $_ } | ForEach-Object { "$_" })
                Remove-Item -LiteralPath $one.Files
                $done[$device] = [pscustomobject]@{ Run = $one.Run; Passed = $one.Process.ExitCode -eq 0; Lines = $lines }
                $running.Remove($device)
                Write-Host "`n==> $device $(if ($done[$device].Passed) { 'compiled' } else { 'FAILED' })"
                $lines | ForEach-Object { Write-Host $_ }
            }
        }
    } finally {
        $env:CIQKIT_BIN = $before
        $running.Values | ForEach-Object { if (-not $_.Process.HasExited) { & taskkill.exe /T /F /PID $_.Process.Id | Out-Null } }
    }
    return $done
}
# What the compiler and ciqkit leave beside an app and nobody needs. The text of a test run is
# in logs/ by then.
function Remove-WorkFolders([string]$Folder) {
    foreach ($name in 'ciqkit', 'gen', 'mir', 'internal-mir') {
        $path = Join-Path $Folder $name
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

# --- check the pictures before running anything --------------------------------
$wanted = [ordered]@{}
if ($plan.Run -eq 'pictures') {
    if ($image) { Stop-WithError "level '$Level' takes pictures, which needs ciqkit on Windows" }
    . (Join-Path $PSScriptRoot 'pictures.ps1')
    $names = if ($only) { $only } else { $plan.Pictures }
    foreach ($device in $devices) {
        $alwaysOn = Test-AlwaysOn $device
        $wanted[$device] = Select-Pictures $config.Groups $names $alwaysOn
        if (-not $alwaysOn -and (Select-Pictures $config.Groups $names $true | ForEach-Object { $_.Pictures } | Where-Object { $_ -and $_.State['always_on'] })) { Write-Host "Note: $device has no always-on mode, so that picture is left out." }
        if (-not $wanted[$device]) { $wanted.Remove($device) }
    }
    $devices = @($wanted.Keys)
    if (-not $devices) { Stop-WithError 'that leaves no picture to take' }
    Write-CiqkitStates $config.Groups
}

# --- run everything, even after a failure, so one run shows all the problems ---
$planned = @(if ($plan.Run -eq 'store-package') { 'package' } else { $devices })
Start-Run $Level "runtests $($asked -join ' ')" $planned
$results = @()
function Add-Result([string]$Name, [bool]$Passed) {
    $script:results += [pscustomobject]@{ Name = $Name; Passed = $Passed }
}

if ($plan.Run -eq 'store-package') {
    Write-Host "`n==> Release build for every watch"
    $run = Start-Result 'package'
    $said.Clear()
    $passed = Invoke-Garmin 'export' ''
    Write-Text (Join-Path $run.Folder 'build.log') $said
    Remove-WorkFolders $run.Folder
    $body = @('[Build log](build.log)', '', 'The `.iq` file here is the release build: one package with the app for every watch, as the store wants it. What the other levels build is never published.')
    if (-not $passed) { $body = @('[Build log](build.log)', '', '## What the compiler said', '') + (Get-Trouble $said) }
    Complete-Result $run $passed $(if ($passed) { "Release build of all $($known.Count) watches" } else { 'The release build failed' }) $body
    Add-Result 'release build, every watch' $passed
}
$builds = if ($plan.Run -eq 'build' -and -not $image) { Invoke-Builds $devices }
foreach ($device in $devices) {
    if (-not $builds) { Write-Host "`n==> $Level $device" }
    if ($plan.Run -eq 'pictures') {
        $source = if ($only) { 'asked for with `-only`' } else { "in [the $Level level]($up/$configFile#L$($plan.PicturesLine))" }
        foreach ($part in Invoke-Pictures $device $wanted[$device] $source) { Add-Result $part.Name $part.Passed }
        continue
    }
    $run = if ($builds) { $builds[$device].Run } else { Start-Result $device }
    New-Item -ItemType Directory -Force -Path (Join-Path $run.Folder 'logs') | Out-Null
    $said.Clear()
    if ($plan.Run -eq 'unit-tests') { $passed = Complete-UnitResult $run (Invoke-Garmin 'unit' $device) $said.ToArray() }
    else {
        if ($builds) { $passed = $builds[$device].Passed; $builds[$device].Lines | ForEach-Object { $said.Add($_) } }
        else { $passed = Invoke-Garmin 'build' $device }
        Write-Text (Join-Path $run.Folder 'logs/build.log') $said
        $body = @('[Build log](logs/build.log)', '')
        if (-not $passed) { $body += '## What the compiler said', ''; $body += Get-Trouble $said }
        Complete-Result $run $passed $(if ($passed) { 'Compiled' } else { 'The build failed' }) $body
    }
    Add-Result $device $passed
    Remove-WorkFolders (Join-Path $run.Folder 'build')
}

$failed = @($results | Where-Object { -not $_.Passed })
# No result at all is not a pass.
Complete-Run ($results.Count -gt 0 -and -not $failed)
Write-Host "`n==> Level '$Level'"
foreach ($r in $results) { Write-Host "  $(if ($r.Passed) { 'ok    ' } else { 'FAILED' }) $($r.Name)" }
Remove-OldRuns $config.Keep
if (-not $image) { Write-Host "Results: $($script:thisRun.Path)/results.md" }
if ($plan.Run -eq 'pictures') { Write-Host 'Saved pictures prove nothing: look at them.' }
if ($failed -or -not $results) { Write-Host "$($failed.Count) of $($results.Count) steps failed."; exit 1 }
Write-Host "Passed: $($results.Count) of $($results.Count) steps."
exit 0
