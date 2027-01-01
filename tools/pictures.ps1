# The picture levels of runtests.ps1: takes the pictures, then joins them into overviews.
# Only for a PC, because it needs ciqkit and the simulator. Windows PowerShell 5.1.
Add-Type -AssemblyName System.Drawing

$appName = Split-Path $root -Leaf

# --- the simulator's saved settings --------------------------------------------
# No ciqkit command changes an app's own settings, such as the theme, so this writes the file
# where the simulator keeps them. The app needs nothing extra for it.
$simApps = Join-Path $env:TEMP 'com.garmin.connectiq\GARMIN\APPS'
$savedFile = Join-Path $simApps "SETTINGS\$($appName.ToUpperInvariant()).SET"
# DATA is what the app itself remembers, such as the last theme it showed.
$savedFiles = @($savedFile) + @('DAT', 'IDX' | ForEach-Object { Join-Path $simApps "DATA\$($appName.ToUpperInvariant()).$_" })

function Get-DefaultSettings {
    $xml = [xml](Get-Content -LiteralPath (Join-Path $root 'resources\settings\settings.xml') -Raw)
    $settings = [ordered]@{}
    foreach ($property in $xml.SelectNodes('//property')) {
        if ($property.type -ne 'number') { Stop-WithError "setting '$($property.id)' is not a number; tools/pictures.ps1 can't write it yet" }
        $settings[$property.id] = [int]$property.InnerText
    }
    return $settings
}

# The file is a list of names, then a list of pairs: where the name starts, and the value.
# Every number is four bytes, highest first. 3 marks a name and 1 a number.
function Write-SavedSettings($Settings) {
    $names = New-Object System.Collections.Generic.List[byte]
    $pairs = New-Object System.Collections.Generic.List[byte]
    $number = { param([int]$n) $b = [BitConverter]::GetBytes($n); [Array]::Reverse($b); , $b }
    foreach ($key in $Settings.Keys) {
        $pairs.Add(3); $pairs.AddRange([byte[]](& $number $names.Count))
        $pairs.Add(1); $pairs.AddRange([byte[]](& $number $Settings[$key]))
        $text = [Text.Encoding]::UTF8.GetBytes("$key") + [byte]0
        $names.AddRange([byte[]](0, $text.Length)); $names.AddRange([byte[]]$text)
    }
    $bytes = New-Object System.Collections.Generic.List[byte]
    $bytes.AddRange([byte[]](0xAB, 0xCD, 0xAB, 0xCD)); $bytes.AddRange([byte[]](& $number $names.Count)); $bytes.AddRange($names)
    $bytes.AddRange([byte[]](0xDA, 0x7A, 0xDA, 0x7A)); $bytes.AddRange([byte[]](& $number ($pairs.Count + 5)))
    $bytes.Add(11); $bytes.AddRange([byte[]](& $number $Settings.Count)); $bytes.AddRange($pairs)
    New-Item -ItemType Directory -Force -Path (Split-Path $savedFile -Parent) | Out-Null
    [IO.File]::WriteAllBytes($savedFile, $bytes.ToArray())
}

# Every choice this watch offers for a setting, from the build. That comes from the tables in
# design\, so a new theme or accent is here as soon as tools\build_assets.py has run.
function Get-Choices([string]$Device, [string]$Setting) {
    $file = Join-Path $env:CIQKIT_BIN "$appName-$Device-settings.json"
    $build = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    $words = @($build.languages.PSObject.Properties)[0].Value
    $entry = $build.settings | Where-Object { $_.key -eq $Setting }
    if (-not $entry) { Stop-WithError "tests/levels.conf names a setting '$Setting' that the app doesn't have" }
    return @($entry.configOptions | Sort-Object value | ForEach-Object {
        [pscustomobject]@{ Value = [int]$_.value; Label = [string]$words.($_.display) }
    })
}

# --- pictures ------------------------------------------------------------------
# A picture of one color means the app wasn't drawn.
function Test-Picture([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $image = New-Object Drawing.Bitmap $Path
    try {
        $first = $image.GetPixel(0, 0).ToArgb()
        for ($y = 0; $y -lt $image.Height; $y += 3) {
            for ($x = 0; $x -lt $image.Width; $x += 3) { if ($image.GetPixel($x, $y).ToArgb() -ne $first) { return $true } }
        }
        return $false
    } finally { $image.Dispose() }
}

# Joins pictures into one, with each one's label under it. Tiles: objects with Path and Label.
function Join-Pictures($Tiles, [string]$Out) {
    $Tiles = @($Tiles)
    $columns = if ($Tiles.Count -le 4) { $Tiles.Count } elseif ($Tiles.Count -le 8) { [int][Math]::Ceiling($Tiles.Count / 2) } else { [int][Math]::Ceiling([Math]::Sqrt($Tiles.Count * 1.5)) }
    $rows = [int][Math]::Ceiling($Tiles.Count / $columns)
    $images = @($Tiles | ForEach-Object { New-Object Drawing.Bitmap $_.Path })
    # Small screens are enlarged by a whole number, so their pixels stay sharp.
    $scale = [Math]::Max(1, [int][Math]::Floor(416 / $images[0].Width))
    $width = $images[0].Width * $scale; $height = $images[0].Height * $scale; $gap = 16; $labelHeight = 44
    $sheet = New-Object Drawing.Bitmap ($columns * ($width + $gap) + $gap), ($rows * ($height + $labelHeight + $gap) + $gap)
    $canvas = [Drawing.Graphics]::FromImage($sheet)
    $font = New-Object Drawing.Font 'Segoe UI', 24, ([Drawing.FontStyle]::Bold), ([Drawing.GraphicsUnit]::Pixel)
    $center = New-Object Drawing.StringFormat
    $center.Alignment = 'Center'; $center.LineAlignment = 'Center'
    try {
        $canvas.Clear([Drawing.Color]::FromArgb(136, 136, 136))
        $canvas.InterpolationMode = 'NearestNeighbor'; $canvas.PixelOffsetMode = 'Half'; $canvas.TextRenderingHint = 'AntiAliasGridFit'
        for ($i = 0; $i -lt $Tiles.Count; $i++) {
            $x = $gap + ($i % $columns) * ($width + $gap)
            $y = $gap + [int][Math]::Floor($i / $columns) * ($height + $labelHeight + $gap)
            $canvas.DrawImage($images[$i], (New-Object Drawing.Rectangle $x, $y, $width, $height))
            $canvas.DrawString($Tiles[$i].Label, $font, [Drawing.Brushes]::White, (New-Object Drawing.RectangleF $x, ($y + $height), $width, $labelHeight), $center)
        }
        $sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $canvas.Dispose(); $sheet.Dispose(); $font.Dispose(); $center.Dispose()
        $images | ForEach-Object { $_.Dispose() }
    }
}

# Joins the pictures only if all of them are there. Otherwise there is no overview at all,
# which is harder to overlook than one with a hole in it.
function Save-Overview($Tiles, [string]$Out) {
    $missing = @($Tiles | Where-Object { -not (Test-Picture $_.Path) })
    if ($missing) { Write-Host "No $(Split-Path $Out -Leaf): these pictures are missing or empty: $($missing.Label -join ', ')"; return $false }
    Join-Pictures $Tiles $Out
    Write-Host "overview written: $Out"
    return $true
}

# --- what the page says about each picture -------------------------------------
# These read the notes once per run and stop before any picture is taken if one is missing, so
# a link on a page can't be out of date.
function New-Tile([string]$Label, [string]$Shows, [string]$Made, [string[]]$Tests) {
    $file = ($Label.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-') + '.png'
    return [pscustomobject]@{ Label = $Label; File = $file; Path = ''; Saved = $false; Shows = $Shows; Made = $Made; Tests = $Tests; Scenario = ''; Value = 0 }
}
function Get-ScenarioTiles([string[]]$Names) {
    # Collected first: what a stopped function has already returned would be printed.
    $tiles = @()
    foreach ($name in $Names) {
        $note = $scenarioNotes[$name]
        if (-not $note) { Stop-WithError "tests/levels.conf names a state '$name' that isn't in scenarios.local" }
        if (-not $note.Shows) { Stop-WithError "scenarios.local, line $($note.Line): '$name' needs a comment above it that says what the picture shows" }
        Assert-TestsExist $note.Tests "scenarios.local, above '$name',"
        $tile = New-Tile (($name -replace '^face-') -replace '-', ' ') $note.Shows "[$name]($up/scenarios.local#L$($note.Line)) (``$($note.State)``)" $note.Tests
        $tile.Scenario = $name
        $tiles += $tile
    }
    return $tiles
}
function Get-ChoiceTiles([string]$Device, $Subject) {
    $tiles = @()
    $table = $Subject.table[0]
    $rows = [IO.File]::ReadAllLines((Join-Path $root $table))
    foreach ($choice in Get-Choices $Device $Subject.setting[0]) {
        if ($Subject.skip -and "$($choice.Value)" -in $Subject.skip) { continue }
        $line = 0
        for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i].StartsWith("$($choice.Value),")) { $line = $i + 1 } }
        if (-not $line) { Stop-WithError "$table has no row with number $($choice.Value), which the build offers" }
        $tile = New-Tile $choice.Label (($Subject.shows -join ' ') -replace '<name>', $choice.Label) "[$($choice.Label)]($up/$table#L$line) in ``$table`` (``$($Subject.state -join ' ')``)" $Subject.tests
        $tile.Value = $choice.Value
        $tiles += $tile
    }
    return $tiles
}
function Assert-Subject([string]$Name) {
    $subject = $overviews[$Name]
    if (-not $subject) { Stop-WithError "level '$Level' wants an overview '$Name', but tests/levels.conf has no [overview.$Name]" }
    if ($subject.scenarios) { $null = Get-ScenarioTiles $subject.scenarios; return }
    foreach ($key in 'setting', 'state', 'table', 'shows') {
        if (-not $subject[$key]) { Stop-WithError "[overview.$Name] in tests/levels.conf needs a '$key' line, or a 'scenarios' line" }
    }
    Assert-TestsExist $subject.tests "[overview.$Name] in tests/levels.conf"
}

# Takes one picture. $Prepare puts the simulator in the right state, and is told whether this
# is the second try. Every picture gets one, because the simulator sometimes quits.
function Save-Tile($Tile, [scriptblock]$Prepare) {
    Write-Host "picture: $($Tile.Label)"
    foreach ($again in $false, $true) {
        if ((& $Prepare $again) -and (Test-Picture $Tile.Path)) { $Tile.Saved = $true; return }
        Write-Host "  no picture of $($Tile.Label)"
    }
}

# Takes everything a level wants of one watch and writes its page. Returns a name and a result
# for each part.
function Invoke-Pictures([string]$Device, [string[]]$Scenarios, [string[]]$Subjects) {
    $run = Start-Result $Device
    $pictures = Join-Path $run.Folder 'pictures'
    New-Item -ItemType Directory -Force -Path $pictures, (Join-Path $run.Folder 'logs') | Out-Null
    $groups = @([pscustomobject]@{ Name = 'screens'; Title = 'Screens'; Overview = 'overview.png'; Passed = $false; Tiles = @()
        Source = "[the $Level level]($up/tests/levels.conf#L$($lineOf["$Level/pictures.$Device"]))" })
    foreach ($name in $Subjects) {
        $groups += [pscustomobject]@{ Name = $name; Title = $name.Substring(0, 1).ToUpperInvariant() + $name.Substring(1); Overview = "overview-$name.png"; Passed = $false; Tiles = @()
            Source = "[the $name overview]($up/tests/levels.conf#L$($lineOf["overview.$name"]))" }
    }

    # ciqkit builds into CIQKIT_BIN and takes pictures of the last build there, so every
    # command here must see the same folder.
    $binBefore = $env:CIQKIT_BIN
    $env:CIQKIT_BIN = Join-Path $run.Folder 'build'
    $env:CIQKIT_DEVICE_DEFAULT = $Device
    $backup = @{}
    foreach ($file in $savedFiles) { if (Test-Path -LiteralPath $file) { $backup[$file] = [IO.File]::ReadAllBytes($file) } }
    $script:said.Clear()
    $buildLines = @()
    try {
        # Build first: the pictures would show an old build otherwise.
        $built = Invoke-Garmin 'build' $Device
        $buildLines = $script:said.ToArray()
        $script:said.Clear()
        if ($built) {
            $null = Invoke-Program $ciqkit @('sim', 'stop')
            Write-SavedSettings (Get-DefaultSettings)
            foreach ($group in $groups) {
                $folder = Join-Path $pictures $group.Name
                New-Item -ItemType Directory -Force -Path $folder | Out-Null
                $env:CIQKIT_SHOT_DIR = $folder
                $subject = $overviews[$group.Name]
                $byScenario = $group.Name -eq 'screens' -or $subject.scenarios
                $group.Tiles = @(if ($group.Name -eq 'screens') { Get-ScenarioTiles $Scenarios } elseif ($byScenario) { Get-ScenarioTiles $subject.scenarios } else { Get-ChoiceTiles $Device $subject })
                $first = $true
                foreach ($tile in $group.Tiles) {
                    $tile.Path = Join-Path $folder $tile.File
                    if ($byScenario) {
                        Save-Tile $tile {
                            # ciqkit names the file after the scenario.
                            $shot = Join-Path $folder "scenario-$($tile.Scenario).png"
                            if (-not (Invoke-Program $ciqkit @('sim', 'scenario', $tile.Scenario)) -or -not (Test-Path -LiteralPath $shot)) { return $false }
                            Move-Item -LiteralPath $shot -Destination $tile.Path -Force
                            return $true
                        }
                        continue
                    }
                    $settings = Get-DefaultSettings
                    $settings[$subject.setting[0]] = $tile.Value
                    Save-Tile $tile {
                        param($again)
                        Write-SavedSettings $settings
                        # Restarting only the app is faster than a fresh simulator.
                        $ready = if ($first -or $again) { Invoke-Program $ciqkit (@('sim', 'set', '--device', $Device, '--no-shot') + $subject.state) }
                                 else { Invoke-Program $ciqkit @('sim', 'reload', $Device) }
                        return $ready -and (Invoke-Program $ciqkit @('sim', 'shot', $tile.Path))
                    }
                    $first = $false
                }
                $group.Passed = Save-Overview $group.Tiles (Join-Path $pictures $group.Overview)
            }
        }
    } finally {
        # Stopped first: the simulator must not write its own copy over the old settings.
        $null = Invoke-Program $ciqkit @('sim', 'stop')
        foreach ($file in $savedFiles) {
            if ($backup[$file]) { [IO.File]::WriteAllBytes($file, $backup[$file]) }
            elseif (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
        }
        $env:CIQKIT_BIN = $binBefore
        Remove-Item Env:CIQKIT_DEVICE_DEFAULT, Env:CIQKIT_SHOT_DIR -ErrorAction SilentlyContinue
    }
    Remove-WorkFolders (Join-Path $run.Folder 'build')
    Complete-PictureResult $run $built $groups $buildLines $script:said.ToArray()
    if (-not $built) { return [pscustomobject]@{ Name = "build $Device"; Passed = $false } }
    foreach ($group in $groups) { [pscustomobject]@{ Name = "$($group.Name) $Device"; Passed = $group.Passed } }
}
