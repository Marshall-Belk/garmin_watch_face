# The picture levels of runtests.ps1: takes the pictures, then joins them into overviews.
# Only for a PC, because it needs ciqkit and the simulator. Windows PowerShell 5.1.
Add-Type -AssemblyName System.Drawing

$pictureRoot = Join-Path $root 'test-output\pictures'
$buildDir = Join-Path $root 'test-output\builds'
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
    $file = Join-Path $buildDir "$appName-$Device-settings.json"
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

# One picture per choice of a setting, with the same simulator state for all of them.
function Save-ChoicePictures([string]$Device, $Subject, [string]$Folder) {
    $tiles = @(); $started = $false
    foreach ($choice in Get-Choices $Device $Subject.setting[0]) {
        if ($Subject.skip -and "$($choice.Value)" -in $Subject.skip) { continue }
        $name = "$($Subject.setting[0])-$($choice.Label)".ToLowerInvariant() -replace '[^a-z0-9]+', '-'
        $tile = [pscustomobject]@{ Label = $choice.Label; Path = Join-Path $Folder "$name.png" }
        $tiles += $tile
        Write-Host "choice: $($Subject.setting[0]) $($choice.Label)"
        $settings = Get-DefaultSettings
        $settings[$Subject.setting[0]] = $choice.Value
        # Restarting only the app is faster, but the simulator sometimes quits on it. Then a
        # fresh simulator gets a second try.
        foreach ($fresh in @((-not $started), $true)) {
            Write-SavedSettings $settings
            $ready = if ($fresh) { Invoke-Program $ciqkit (@('sim', 'set', '--device', $Device, '--no-shot') + $Subject.state) }
                     else { Invoke-Program $ciqkit @('sim', 'reload', $Device) }
            if ($ready -and (Invoke-Program $ciqkit @('sim', 'shot', $tile.Path)) -and (Test-Picture $tile.Path)) { $started = $true; break }
            Write-Host "  no picture of $($choice.Label)"
        }
    }
    return $tiles
}

# Takes everything a level wants of one watch. Returns a name and a result for each part.
function Invoke-Pictures([string]$Device, [string[]]$Scenarios, [string[]]$Subjects) {
    $parts = @()
    $folder = Join-Path $pictureRoot "$Level\$Device"
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    # Gone before anything can fail, so an old overview never passes for a new one.
    Get-ChildItem -LiteralPath $folder -Filter 'overview*.png' | Remove-Item

    # ciqkit builds into CIQKIT_BIN and takes pictures of the last build there, so every
    # command here must see the same folder.
    $binBefore = $env:CIQKIT_BIN
    $env:CIQKIT_BIN = $buildDir
    $env:CIQKIT_DEVICE_DEFAULT = $Device
    $env:CIQKIT_SHOT_DIR = $folder
    $backup = @{}
    foreach ($file in $savedFiles) { if (Test-Path -LiteralPath $file) { $backup[$file] = [IO.File]::ReadAllBytes($file) } }
    try {
        # Build first: the gallery would show an old build otherwise.
        $built = Invoke-Garmin 'build' $Device
        $gallery = ''
        if ($built) {
            $null = Invoke-Program $ciqkit @('sim', 'stop')
            Write-SavedSettings (Get-DefaultSettings)
            $old = @(Get-ChildItem -LiteralPath $folder -Directory | ForEach-Object { $_.Name })
            $extra = @($Subjects | ForEach-Object { $overviews[$_].scenarios } | Where-Object { $_ })
            $null = Invoke-Program $ciqkit (@('sim', 'gallery') + @($Scenarios + $extra | Select-Object -Unique))
            $gallery = (Get-ChildItem -LiteralPath $folder -Directory | Where-Object { $_.Name -notin $old } | Select-Object -Last 1).FullName
        }
        $asTiles = { param($names) @($names | ForEach-Object { [pscustomobject]@{ Label = ($_ -replace '^face-') -replace '-', ' '; Path = Join-Path $gallery "$_.png" } }) }
        $passed = [bool]$gallery -and (Save-Overview (& $asTiles $Scenarios) (Join-Path $folder 'overview.png'))
        $parts += [pscustomobject]@{ Name = "pictures $Device"; Passed = $passed }

        foreach ($name in $Subjects) {
            $passed = $false
            if ($gallery) {
                $subject = $overviews[$name]
                if ($subject.scenarios) { $tiles = & $asTiles $subject.scenarios }
                else {
                    $tiles = Save-ChoicePictures $Device $subject $gallery
                    $lines = $tiles | ForEach-Object { $file = Split-Path $_.Path -Leaf; "## $($_.Label)", '', "![$($_.Label)]($file)", '' }
                    Add-Content -LiteralPath (Join-Path $gallery 'index.md') -Value $lines -Encoding UTF8
                }
                $passed = Save-Overview $tiles (Join-Path $folder "overview-$name.png")
            }
            $parts += [pscustomobject]@{ Name = "overview $name $Device"; Passed = $passed }
        }
    } finally {
        # Stopped first: the simulator must not write its own copy over the old settings.
        $null = Invoke-Program $ciqkit @('sim', 'stop')
        foreach ($file in $savedFiles) {
            if ($backup[$file]) { [IO.File]::WriteAllBytes($file, $backup[$file]) }
            elseif (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
        }
        $env:CIQKIT_BIN = $binBefore
        Remove-Item Env:CIQKIT_DEVICE_DEFAULT, Env:CIQKIT_SHOT_DIR
    }
    return $parts
}
