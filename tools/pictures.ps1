# The pictures of runtests.ps1: takes them, then joins them into overviews.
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
    if (-not $entry) { Stop-WithError "tests/tests.yaml names a setting '$Setting' that the app doesn't have" }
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
# A tile is one picture: its text for the page, the state it needs, and for a group that goes
# through a setting, which choice.
function New-Tile([string]$Label, $From, $State, [string]$Made, [int]$Value) {
    $file = ($Label.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-') + '.png'
    return [pscustomobject]@{
        Label = $Label; File = $file; Path = ''; Saved = $false; Value = $Value; State = $State; Tests = $From.Tests
        Shows = $From.Shows.Replace('<name>', $Label); LookFor = $From.LookFor.Replace('<name>', $Label)
        Made = "$Made (``$(Format-State $State)``)"
    }
}
function Get-Tiles([string]$Device, $Wanted) {
    $group = $Wanted.Group
    if (-not $group.Setting) {
        foreach ($picture in $Wanted.Pictures) {
            New-Tile ($picture.Name -replace '-', ' ') $picture $picture.State "[$($picture.Name)]($up/$configFile#L$($picture.Line))" 0
        }
        return
    }
    # Collected first: what a stopped function has already returned would be printed.
    $tiles = @()
    $rows = [IO.File]::ReadAllLines((Join-Path $root $group.Table))
    foreach ($choice in Get-Choices $Device $group.Setting) {
        if ($choice.Value -in $group.Skip) { continue }
        $line = 0
        for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i].StartsWith("$($choice.Value),")) { $line = $i + 1 } }
        if (-not $line) { Stop-WithError "$($group.Table) has no row with number $($choice.Value), which the build offers" }
        $tiles += New-Tile $choice.Label $group $group.State "[$($choice.Label)]($up/$($group.Table)#L$line) in the [$($group.Name) group]($up/$configFile#L$($group.Line))" $choice.Value
    }
    return $tiles
}

# An older ciqkit compiles again at every reload and loads the app twice for weather. It makes
# the same pictures, only slower.
function Test-FastCiqkit {
    $ErrorActionPreference = 'Continue'
    $help = "$(& $ciqkit sim help 2>&1)"
    $fast = $help.Contains('--no-build') -and $help.Contains('--no-app')
    if (-not $fast) { Write-Host "Note: this ciqkit is older, so pictures take about 1.5 times as long. Update garmin-connectiq-devkit." }
    return $fast
}

# Puts the simulator in a state. Without $Restart only the app starts again, which is faster
# and enough when nothing but the app's settings changed. Nothing is compiled here: every
# picture of a run shows the build that the run made at the start.
function Set-SimState([string]$Device, $State, [bool]$Restart) {
    $commands = Get-StateCommands $State
    if (-not $Restart) {
        if (-not (Invoke-Program $ciqkit (@('sim', 'reload', $Device) + @(if ($fastCiqkit) { '--no-build' })))) { return $false }
        $commands = @($commands | Where-Object { $_[0] -eq 'display' } | ForEach-Object { , $_ })
    }
    # Setting the weather loads the app, so loading it before that would be for nothing.
    $weather = $fastCiqkit -and @($commands | Where-Object { $_[0] -eq 'weather' })
    foreach ($command in $commands) {
        $more = @(switch ($command[0]) {
            'set' { '--device', $Device, $(if ($weather) { '--no-app' } else { '--no-shot' }) }
            'weather' { if ($fastCiqkit) { '--device', $Device } }
        })
        if (-not (Invoke-Program $ciqkit (@('sim') + $command + $more))) { return $false }
    }
    return $true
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

# Takes the wanted pictures of one watch and writes its page. $Source says who asked for them.
# Returns a name and a result for each part.
function Invoke-Pictures([string]$Device, $Wanted, [string]$Source) {
    $run = Start-Result $Device
    $pictures = Join-Path $run.Folder 'pictures'
    New-Item -ItemType Directory -Force -Path $pictures, (Join-Path $run.Folder 'logs') | Out-Null
    $groups = @(foreach ($one in $Wanted) {
        $name = $one.Group.Name
        [pscustomobject]@{ Name = $name; Title = $name.Substring(0, 1).ToUpperInvariant() + $name.Substring(1); Overview = ''; Passed = $false; Tiles = @(); Source = $Source; Wanted = $one }
    })

    # ciqkit builds into CIQKIT_BIN and takes pictures of the last build there, so every
    # command here must see the same folder.
    $binBefore = $env:CIQKIT_BIN
    $env:CIQKIT_BIN = Join-Path $run.Folder 'build'
    $env:CIQKIT_DEVICE_DEFAULT = $Device
    $backup = @{}
    foreach ($file in $savedFiles) { if (Test-Path -LiteralPath $file) { $backup[$file] = [IO.File]::ReadAllBytes($file) } }
    $fastCiqkit = Test-FastCiqkit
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
                $group.Tiles = @(Get-Tiles $Device $group.Wanted)
                # One picture needs no overview: it would be the same picture twice.
                if ($group.Tiles.Count -gt 1) { $group.Overview = "overview-$($group.Name).png" }
                $setting = $group.Wanted.Group.Setting
                $first = $true
                foreach ($tile in $group.Tiles) {
                    $tile.Path = Join-Path $folder $tile.File
                    $settings = Get-DefaultSettings
                    if ($setting) { $settings[$setting] = $tile.Value }
                    Save-Tile $tile {
                        param($again)
                        Write-SavedSettings $settings
                        return (Set-SimState $Device $tile.State ($first -or $again -or -not $setting)) -and (Invoke-Program $ciqkit @('sim', 'shot', $tile.Path))
                    }
                    $first = $false
                }
                $group.Passed = if ($group.Overview) { Save-Overview $group.Tiles (Join-Path $pictures $group.Overview) } else { $group.Tiles[0].Saved }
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
        Remove-Item Env:CIQKIT_DEVICE_DEFAULT -ErrorAction SilentlyContinue
    }
    Remove-WorkFolders (Join-Path $run.Folder 'build')
    Complete-PictureResult $run $built $groups $buildLines $script:said.ToArray()
    if (-not $built) { return [pscustomobject]@{ Name = "build $Device"; Passed = $false } }
    foreach ($group in $groups) { [pscustomobject]@{ Name = "$($group.Name) $Device"; Passed = $group.Passed } }
}
