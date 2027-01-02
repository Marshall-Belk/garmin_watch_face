# Reads tests/tests.yaml: the watches, the levels and the pictures. Used by runtests.ps1.
# Must work in Windows PowerShell 5.1 and in PowerShell 7 on Linux.
#
# PowerShell has no YAML reader, and this project installs none. This one knows only what that
# file needs: "name: value", "- item", "[item, item]", comments, and two spaces per step. Anything else stops
# with its line number, so whatever gets through means the same to every other YAML reader.
$configFile = 'tests/tests.yaml'

function Stop-AtLine([int]$Line, [string]$Message) { Stop-WithError "$configFile, line ${Line}: $Message" }

# --- the text, as a tree --------------------------------------------------------
# A node has a Line, a Kind (map, list or value) and a Value: nodes by name, a list of nodes,
# or the text.
function Read-Yaml([string[]]$Text) {
    $rows = @()
    for ($i = 0; $i -lt $Text.Count; $i++) {
        $raw = $Text[$i]; $at = $i + 1
        if ($raw -match '[^\S ]') { Stop-AtLine $at 'has a tab or another unusual space. Use normal spaces.' }
        $row = ($raw -replace '(^|\s)#.*$', '').TrimEnd()
        if (-not $row.Trim()) { continue }
        $spaces = $row.Length - $row.TrimStart().Length
        if ($spaces % 2) { Stop-AtLine $at "starts with $spaces spaces. Use two for every step." }
        $row = $row.Trim()
        $item = $row -cmatch '^- +(.+)$'
        if ($item) { $name = ''; $value = $Matches[1] }
        elseif ($row -cmatch '^([a-z][a-z0-9_-]*|[1-9][0-9]*x[1-9][0-9]*):(?: +(.+))?$') { $name = $Matches[1]; $value = [string]$Matches[2] }
        else { Stop-AtLine $at "can't read '$row'. Write 'name: value', with a name in small letters, or '- item'." }
        # Other YAML readers turn these into true, false or nothing, even as a name.
        if ($name -in 'y', 'n', 'yes', 'no', 'on', 'off', 'true', 'false', 'null') { Stop-AtLine $at "'$name' can't be a name in YAML." }
        $inline = $null
        if (-not $item -and $value -cmatch '^\[(.*)\]$') {
            $inline = @($Matches[1] -split ',' | ForEach-Object { $_.Trim() })
            foreach ($one in $inline) { if ($one -cnotmatch '^(-?[0-9]+|[A-Za-z0-9][A-Za-z0-9_.-]*)$') { Stop-AtLine $at "can't read '$value'. Write [one, two]: single words with a comma between them." } }
        }
        # These mean something in YAML that this reader doesn't know.
        elseif ($value -match '^[\[\]{}&*!|>''"%@`,]|^[-?:]( |$)|: |:$') { Stop-AtLine $at "can't read '$value'. Write plain text without quotes, brackets or ': '." }
        $rows += [pscustomobject]@{ Line = $at; Depth = $spaces / 2; Item = $item; Name = $name; Value = $value; Inline = $inline }
    }
    if (-not $rows) { Stop-AtLine 1 'the file is empty.' }
    if ($rows[0].Depth) { Stop-AtLine $rows[0].Line 'starts too far to the right.' }
    $script:yamlRows = $rows
    $script:yamlAt = 0
    return Read-YamlBlock 0 $rows[0].Line
}
function Read-YamlBlock([int]$Depth, [int]$Line) {
    $list = $script:yamlRows[$script:yamlAt].Item
    $values = if ($list) { New-Object System.Collections.Generic.List[object] } else { [ordered]@{} }
    while ($script:yamlAt -lt $script:yamlRows.Count) {
        $row = $script:yamlRows[$script:yamlAt]
        if ($row.Depth -lt $Depth) { break }
        if ($row.Depth -gt $Depth) { Stop-AtLine $row.Line "starts too far to the right for what is above it." }
        if ($row.Item -ne $list) { Stop-AtLine $row.Line "mixes '- item' and 'name: value' in one place." }
        $script:yamlAt++
        $node = [pscustomobject]@{ Line = $row.Line; Kind = 'value'; Value = $row.Value }
        if ($list) { $values.Add($node); continue }
        if ($values.Contains($row.Name)) { Stop-AtLine $row.Line "'$($row.Name)' is here twice. The first is in line $($values[$row.Name].Line)." }
        if (-not $row.Value) {
            $next = if ($script:yamlAt -lt $script:yamlRows.Count) { $script:yamlRows[$script:yamlAt] }
            if (-not $next -or $next.Depth -le $Depth) { Stop-AtLine $row.Line "'$($row.Name)' has no value." }
            if ($next.Depth -ne $Depth + 1) { Stop-AtLine $next.Line 'starts too far to the right for what is above it.' }
            $node = Read-YamlBlock ($Depth + 1) $row.Line
        }
        if ($row.Inline) {
            $items = New-Object System.Collections.Generic.List[object]
            foreach ($one in $row.Inline) { $items.Add([pscustomobject]@{ Line = $row.Line; Kind = 'value'; Value = $one }) }
            $node = [pscustomobject]@{ Line = $row.Line; Kind = 'list'; Value = $items }
        }
        $values[$row.Name] = $node
    }
    return [pscustomobject]@{ Line = $Line; Kind = $(if ($list) { 'list' } else { 'map' }); Value = $values }
}

# --- what each field may be -----------------------------------------------------
# The conditions in the simulator's Weather Editor.
$conditions = 'Clear|Partly cloudy|Mostly cloudy|Rain|Snow|Windy|Thunderstorms|Wintry mix|Fog|Hazy|Hail|Scattered showers|Scattered thunderstorms|Unknown precipitation|Light rain|Heavy rain|Light snow|Heavy snow|Light rain snow|Heavy rain snow|Cloudy|Rain snow|Partly clear|Mostly clear|Light showers|Showers|Heavy showers|Chance of showers|Chance of thunderstorms|Mist|Dust|Drizzle|Tornado|Smoke|Ice|Sand|Squall|Sandstorm|Volcanic ash|Haze|Fair|Hurricane|Tropical storm|Chance of snow|Chance of rain snow|Cloudy chance of rain|Cloudy chance of snow|Cloudy chance of rain snow|Flurries|Freezing rain|Sleet|Ice snow|Thin clouds|Unknown' -split '\|'
$stateFields = 'battery', 'charging', 'clock', 'units', 'weather', 'always_on'

function Assert-Fields($Node, [string]$Where, [string[]]$Allowed, [string[]]$Needed) {
    if ($Node.Kind -ne 'map') { Stop-AtLine $Node.Line "$Where needs 'name: value' lines below it." }
    foreach ($name in $Node.Value.Keys) {
        if ($name -cnotin $Allowed) { Stop-AtLine $Node.Value[$name].Line "$Where has an unknown field '$name'. It can have: $($Allowed -join ', ')." }
    }
    foreach ($name in $Needed) { if (-not $Node.Value.Contains($name)) { Stop-AtLine $Node.Line "$Where needs a '$name' field." } }
}
function Read-Number($Node, [string]$Name, [int]$From, [int]$To) {
    $number = 0
    if ($Node.Kind -ne 'value' -or $Node.Value -cnotmatch '^(0|-?[1-9]\d*)$' -or -not [int]::TryParse($Node.Value, [ref]$number) -or $number -lt $From -or $number -gt $To) {
        Stop-AtLine $Node.Line "'$Name' must be a whole number from $From to $To."
    }
    return $number
}
function Read-Word($Node, [string]$Name, [string[]]$Allowed) {
    if ($Node.Kind -ne 'value' -or $Node.Value -cnotin $Allowed) { Stop-AtLine $Node.Line "'$Name' must be one of: $($Allowed -join ', ')." }
    return $Node.Value
}
function Read-Text($Node, [string]$Name) {
    # A lone number or a word such as "yes" is not text to other YAML readers.
    if ($Node.Kind -ne 'value' -or $Node.Value -match '^([-+.\d][-+.,:_\dex]*|~|y|n|yes|no|on|off|true|false|null)$') { Stop-AtLine $Node.Line "'$Name' must be text." }
    return $Node.Value
}
function Read-List($Node, [string]$Name) {
    if ($Node.Kind -ne 'list') { Stop-AtLine $Node.Line "'$Name' must be a list: [one, two], or each on its own line as '- item'." }
    return $Node.Value.ToArray()
}
function Read-Tests($Fields) {
    if (-not $Fields.Contains('tests')) { return }
    foreach ($node in Read-List $Fields['tests'] 'tests') {
        $name = Read-Text $node 'tests'
        if (-not $unitTests.Contains($name)) { Stop-AtLine $node.Line "there is no unit test '$name' in tests/." }
        $name
    }
}
# The state in $Base, changed by the fields that are here.
function Read-State($Fields, $Base) {
    $state = [ordered]@{}
    foreach ($name in $Base.Keys) { $state[$name] = $Base[$name] }
    foreach ($name in $stateFields) {
        if (-not $Fields.Contains($name)) { continue }
        $node = $Fields[$name]
        $state[$name] = switch ($name) {
            'battery' { Read-Number $node $name 0 100 }
            'clock' { [int](Read-Word $node $name @('12', '24')) }
            'units' { Read-Word $node $name @('metric', 'fahrenheit') }
            'weather' {
                if ($node.Kind -eq 'value') {
                    if ($node.Value -cne 'none') { Stop-AtLine $node.Line "'weather' must be none, or have a condition and a temperature below it." }
                    'none'
                } else {
                    Assert-Fields $node "'weather'" @('condition', 'temperature') @('condition', 'temperature')
                    $named = $node.Value['condition']
                    if ($named.Kind -ne 'value' -or $named.Value -cnotin $conditions) { Stop-AtLine $named.Line "'condition' must be a name from the simulator's Weather Editor, such as Rain or Partly cloudy. They are all in tools/test-config.ps1." }
                    [ordered]@{ condition = $named.Value; temperature = (Read-Number $node.Value['temperature'] 'temperature' -60 60) }
                }
            }
            default { (Read-Word $node $name @('true', 'false')) -ceq 'true' }
        }
    }
    return $state
}

# --- watches and levels ---------------------------------------------------------
# A watch's screen size, from the files Garmin's SDK Manager installs. Empty where those aren't,
# as on GitHub.
function Get-ScreenSize([string]$Device) {
    foreach ($size in $screens.Keys) { if ($screens[$size] -ceq $Device) { return $size } }
    return Read-ScreenSize $Device
}
function Read-ScreenSize([string]$Device) {
    if (-not $env:APPDATA) { return '' }
    $file = Join-Path $env:APPDATA "Garmin\ConnectIQ\Devices\$Device\compiler.json"
    if (-not (Test-Path -LiteralPath $file)) { return '' }
    $screen = (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).resolution
    return "$($screen.width)x$($screen.height)"
}
# Only full-color screens have an always-on mode, and monkey.jungle says which sizes those are.
function Test-AlwaysOn([string]$Device) {
    $size = Get-ScreenSize $Device
    return -not $size -or [bool]((Get-Content -LiteralPath (Join-Path $root 'monkey.jungle')) -match "^\w+-$size\.sourcePath\s*=.*source-amoled")
}

# The watches a word stands for: a watch, a name from "watches", "all", or a screen size. Of a
# size, one number is enough if only one size has it. Nothing if it is none of those.
function Find-Watches([string]$Word) {
    if ($Word -ceq 'all') { return @($screens.Values) }
    if ($watchSets.Contains($Word)) { return @($watchSets[$Word]) }
    if ($Word -cin $known) { return $Word }
    return @(Find-Sizes $Word | ForEach-Object { $screens[$_] })
}
function Find-Sizes([string]$Word) { return @($screens.Keys | Where-Object { $_ -ceq $Word -or $Word -cin ($_ -split 'x') }) }

# One word, or a list of words. Returns the nodes, because each has its line.
function Read-Words($Node, [string]$Name) {
    $nodes = @(if ($Node.Kind -eq 'value') { $Node } else { Read-List $Node $Name })
    foreach ($one in $nodes) {
        if ($one.Value -cmatch '^[0-9]+$') { Stop-AtLine $one.Line "'$Name' has the number $($one.Value). Write a screen size in full, such as 416x416." }
        $null = Read-Text $one $Name
    }
    return $nodes
}
function Read-Screens($Node) {
    if ($Node.Kind -ne 'map') { Stop-AtLine $Node.Line "'screens' needs lines such as '416x416: fr265' below it." }
    foreach ($size in $Node.Value.Keys) {
        $one = $Node.Value[$size]
        if ($size -cnotmatch '^[0-9]+x[0-9]+$') { Stop-AtLine $one.Line "'$size' is not a screen size. Write width x height, such as 416x416." }
        $watch = Read-Text $one $size
        if ($watch -cnotin $known) { Stop-AtLine $one.Line "there is no watch '$watch' in manifest.xml." }
        $real = Read-ScreenSize $watch
        if ($real -and $real -ne $size) { Stop-AtLine $one.Line "$watch has a screen of $real, not $size." }
        $screens[$size] = $watch
    }
    # A new watch with a new screen must not stay untested without anyone noticing.
    foreach ($watch in $known) {
        $real = Read-ScreenSize $watch
        if ($real -and -not $screens.Contains($real)) { Stop-AtLine $Node.Line "no watch stands for $real, the screen of $watch. Add a line for it." }
    }
}
function Read-WatchSets($Node) {
    if ($Node.Kind -ne 'map') { Stop-AtLine $Node.Line "'watches' needs lines such as 'popular: [fr265, fr55]' below it." }
    foreach ($name in $Node.Value.Keys) {
        $one = $Node.Value[$name]
        if ($name -ceq 'all' -or $name -cin $known -or $name -cmatch '^[0-9]') { Stop-AtLine $one.Line "'$name' already means something else. Choose another name." }
        $watchSets[$name] = @(Read-WatchList $one $name)
    }
}
function Read-WatchList($Node, [string]$Name) {
    $found = @(foreach ($one in Read-Words $Node $Name) {
        $watches = @(Find-Watches $one.Value)
        if (-not $watches) { Stop-AtLine $one.Line "'$($one.Value)' is not a watch in manifest.xml, a screen size, or a name from 'watches' above it." }
        $watches
    })
    return @($found | Select-Object -Unique)
}
function Read-Levels($Node, $Groups) {
    $levels = [ordered]@{}
    if ($Node.Kind -ne 'map') { Stop-AtLine $Node.Line "'levels' needs the name of a level below it, with its fields below that." }
    foreach ($name in $Node.Value.Keys) {
        $one = $Node.Value[$name]
        if ($name -cnotmatch '^[a-z][a-z0-9-]*$' -or $name -eq 'manual') { Stop-AtLine $one.Line "'$name' can't be a level, because each is also a folder in test-output. Use small letters, numbers and dashes, and not 'manual'." }
        Assert-Fields $one "level '$name'" @('run', 'watches', 'pictures') @('run')
        $run = Read-Word $one.Value['run'] 'run' @('build', 'unit-tests', 'pictures', 'store-package')
        $needed = @(if ($run -ne 'store-package') { 'watches' }; if ($run -eq 'pictures') { 'pictures' })
        Assert-Fields $one "level '$name', which runs $run," (@('run') + $needed) $needed
        $level = [pscustomobject]@{ Name = $name; Run = $run; Watches = @(); Pictures = @(); PicturesLine = 0 }
        if ('watches' -in $needed) { $level.Watches = @(Read-WatchList $one.Value['watches'] 'watches') }
        if ('pictures' -in $needed) {
            $level.PicturesLine = $one.Value['pictures'].Line
            $level.Pictures = @(foreach ($word in Read-Words $one.Value['pictures'] 'pictures') {
                if (-not (Test-PictureName $Groups $word.Value)) { Stop-AtLine $word.Line "'$($word.Value)' is not a group or picture in this file." }
                $word.Value
            })
        }
        $levels[$name] = $level
    }
    return $levels
}

# The whole file. Fills $screens (size -> watch) and $watchSets (name -> watches), and returns
# the rest. Needs $known, the watches in manifest.xml, and $unitTests.
$screens = [ordered]@{}
$watchSets = [ordered]@{}
function Get-TestConfig {
    $file = Read-Yaml ([IO.File]::ReadAllLines((Join-Path $root $configFile)))
    $parts = 'screens', 'watches', 'levels', 'keep', 'defaults', 'pictures'
    Assert-Fields $file 'the file' $parts $parts
    Read-Screens $file.Value['screens']
    Read-WatchSets $file.Value['watches']
    $groups = Get-PictureGroups $file.Value['defaults'] $file.Value['pictures']
    return [pscustomobject]@{
        Levels = Read-Levels $file.Value['levels'] $groups
        Keep = Read-Number $file.Value['keep'] 'keep' 1 1000
        Groups = $groups
    }
}

# --- pictures -------------------------------------------------------------------
# Every group: name -> line, tests, and either its pictures or the setting it goes through.
function Get-PictureGroups($Basic, $Node) {
    $basics = 'battery', 'charging', 'clock', 'units'
    Assert-Fields $Basic "'defaults'" $basics $basics
    $defaults = Read-State $Basic.Value ([ordered]@{})
    if ($Node.Kind -ne 'map') { Stop-AtLine $Node.Line "'pictures' needs the name of a group below it, with its fields below that." }

    $groups = [ordered]@{}
    # Group and picture names: a level can ask for either, so none may mean two things.
    $taken = @{}
    foreach ($name in $Node.Value.Keys) {
        if ($name -cnotmatch '^[a-z0-9-]+$') { Stop-AtLine $Node.Value[$name].Line "'$name' is also a folder: use small letters, numbers and dashes." }
        if ($name -eq 'all') { Stop-AtLine $Node.Value[$name].Line "'all' already means every group. Choose another name." }
        $taken[$name] = $Node.Value[$name].Line
    }
    foreach ($name in $taken.Keys | Sort-Object { $taken[$_] }) {
        $source = $Node.Value[$name]
        $group = [pscustomobject]@{ Name = $name; Line = $source.Line; Tests = @(); State = $null; Pictures = [ordered]@{}; Setting = ''; Skip = @(); Table = ''; Shows = ''; LookFor = '' }
        if ($source.Kind -eq 'map' -and $source.Value.Contains('setting')) {
            Assert-Fields $source "group '$name'" (@('setting', 'skip', 'table', 'shows', 'look_for', 'tests') + $stateFields) @('setting', 'table', 'shows', 'look_for')
            $fields = $source.Value
            $group.Setting = Read-Text $fields['setting'] 'setting'
            $group.Table = Read-Text $fields['table'] 'table'
            if (-not (Test-Path -LiteralPath (Join-Path $root $group.Table) -PathType Leaf)) { Stop-AtLine $fields['table'].Line "there is no file '$($group.Table)'." }
            $group.Shows = Read-Text $fields['shows'] 'shows'
            $group.LookFor = Read-Text $fields['look_for'] 'look_for'
            if ($fields.Contains('skip')) { $group.Skip = @(Read-List $fields['skip'] 'skip' | ForEach-Object { Read-Number $_ 'skip' 0 9999 }) }
        } else {
            Assert-Fields $source "group '$name'" (@('pictures', 'tests') + $stateFields) @('pictures')
        }
        $group.Tests = @(Read-Tests $source.Value)
        $group.State = Read-State $source.Value $defaults
        if (-not $group.Setting) {
            $list = $source.Value['pictures']
            if ($list.Kind -ne 'map') { Stop-AtLine $list.Line "'pictures' needs the name of a picture below it, with its fields below that." }
            foreach ($picture in $list.Value.Keys) {
                $entry = $list.Value[$picture]
                if ($picture -cnotmatch '^[a-z0-9-]+$') { Stop-AtLine $entry.Line "'$picture' is also a file name: use small letters, numbers and dashes." }
                if ($picture -eq 'all') { Stop-AtLine $entry.Line "'all' already means every group. Choose another name." }
                if ($taken.ContainsKey($picture)) { Stop-AtLine $entry.Line "the name '$picture' is already used in line $($taken[$picture])." }
                $taken[$picture] = $entry.Line
                Assert-Fields $entry "picture '$picture'" (@('shows', 'look_for', 'tests') + $stateFields) @('shows', 'look_for')
                $group.Pictures[$picture] = [pscustomobject]@{
                    Name = $picture; Line = $entry.Line
                    Shows = Read-Text $entry.Value['shows'] 'shows'; LookFor = Read-Text $entry.Value['look_for'] 'look_for'
                    Tests = @(@($group.Tests) + @(Read-Tests $entry.Value) | Select-Object -Unique)
                    State = Read-State $entry.Value $group.State
                }
            }
        }
        $groups[$name] = $group
    }
    return $groups
}

function Test-PictureName($Groups, [string]$Word) {
    return $Word -ceq 'all' -or $Groups.Contains($Word) -or [bool]@($Groups.Values | Where-Object { $_.Pictures.Contains($Word) })
}
# The groups these words ask for, each with only the wanted pictures, in the order of the file.
# A word is a group, one picture of a group, or "all". A picture in always-on mode is left out
# for a watch that has none.
function Select-Pictures($Groups, [string[]]$Names, [bool]$AlwaysOn) {
    $wanted = @(foreach ($group in $Groups.Values) {
        $whole = 'all' -cin $Names -or $group.Name -cin $Names
        $pictures = @($group.Pictures.Values | Where-Object { ($whole -or $_.Name -cin $Names) -and ($AlwaysOn -or -not $_.State['always_on']) })
        if ($pictures -or ($whole -and $group.Setting -and ($AlwaysOn -or -not $group.State['always_on']))) { [pscustomobject]@{ Group = $group; Pictures = $pictures } }
    })
    return , $wanted
}

# --- for ciqkit and for people --------------------------------------------------
function Format-State($State) {
    return @($State.Keys | ForEach-Object {
        $value = $State[$_]
        if ($value -is [bool]) { $value = "$value".ToLowerInvariant() }
        elseif ($value -isnot [string] -and $value -isnot [int]) { $value = "$($value.condition) $($value.temperature)" }
        "${_}: $value"
    }) -join ', '
}
# The ciqkit sim commands for a state, in the only order that works: the first restarts the
# simulator, weather restarts the app, and both leave always-on.
function Get-StateCommands($State) {
    $units = if ($State['units'] -eq 'fahrenheit') { 'statute' } else { 'metric' }
    $commands = @(, @('set', "battery=$($State['battery'])", "charging=$(if ($State['charging']) { 'on' } else { 'off' })", "time=$($State['clock'])", "units=$units"))
    if ($State['weather'] -is [string]) { $commands += , @('weather', '--avail', 'off') }
    elseif ($State['weather']) { $commands += , @('weather', '--avail', 'on', '--cond', $State['weather'].condition, '--temp', "$($State['weather'].temperature)") }
    if ($State['always_on']) { $commands += , @('display', 'aod') }
    return , $commands
}
# ciqkit reads its own format of one line per state, so "ciqkit sim scenario battery-20" uses
# this copy. A line can hold either the stored state or one menu command, not both.
function Write-CiqkitStates($Groups) {
    $lines = @("# Made from $configFile by every run that takes pictures, for ""ciqkit sim scenario <name>"". Don't edit.")
    $start = (Get-StateCommands ($Groups.Values | Select-Object -First 1).State)[0]
    foreach ($group in $Groups.Values) {
        foreach ($picture in $group.Pictures.Values) {
            $commands = Get-StateCommands $picture.State
            $words = @($commands | ForEach-Object { , @($_ | ForEach-Object { if ($_ -match ' ') { """$_""" } else { $_ } }) })
            if ($commands.Count -eq 1) { $lines += "$($picture.Name): $(@($words[0] | Select-Object -Skip 1) -join ' ')" }
            elseif ($commands.Count -eq 2 -and "$($commands[0])" -eq "$start") { $lines += "# Keeps the battery, clock and units that are set.", "$($picture.Name): ui:$($words[1] -join ' ')" }
            else { $lines += "# $($picture.Name) takes more than one command. Run: $(@($words | ForEach-Object { "ciqkit sim $($_ -join ' ')" }) -join ', then ')" }
        }
    }
    New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null
    Write-Text (Join-Path $outputRoot 'ciqkit-states.txt') $lines
}
