# Reads tests/scenarios.yaml: the pictures of the look levels. Used by runtests.ps1.
#
# PowerShell has no YAML reader, and this project installs none. This one knows only what that
# file needs: "name: value", "- item", comments, and two spaces per step. Anything else stops
# with its line number, so whatever gets through means the same to every other YAML reader.
$scenarioFile = 'tests/scenarios.yaml'

function Stop-AtLine([int]$Line, [string]$Message) { Stop-WithError "$scenarioFile, line ${Line}: $Message" }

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
        elseif ($row -cmatch '^([a-z][a-z0-9_-]*):(?: +(.+))?$') { $name = $Matches[1]; $value = [string]$Matches[2] }
        else { Stop-AtLine $at "can't read '$row'. Write 'name: value', with a name in small letters, or '- item'." }
        # Other YAML readers turn these into true, false or nothing, even as a name.
        if ($name -in 'y', 'n', 'yes', 'no', 'on', 'off', 'true', 'false', 'null') { Stop-AtLine $at "'$name' can't be a name in YAML." }
        # These mean something in YAML that this reader doesn't know.
        if ($value -match '^[\[\]{}&*!|>''"%@`,]|^[-?:]( |$)|: |:$') { Stop-AtLine $at "can't read '$value'. Write plain text without quotes, brackets or ': '." }
        $rows += [pscustomobject]@{ Line = $at; Depth = $spaces / 2; Item = $item; Name = $name; Value = $value }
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
    if ($Node.Kind -ne 'value' -or $Node.Value -match '^([-+.\d][-+.,:_\dex]*|~|y|n|yes|no|on|off|true|false|null)$') { Stop-AtLine $Node.Line "'$Name' must be text on the same line." }
    return $Node.Value
}
function Read-List($Node, [string]$Name) {
    if ($Node.Kind -ne 'list') { Stop-AtLine $Node.Line "'$Name' must be a list: each on its own line, as '- item'." }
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
                    if ($named.Kind -ne 'value' -or $named.Value -cnotin $conditions) { Stop-AtLine $named.Line "'condition' must be a name from the simulator's Weather Editor, such as Rain or Partly cloudy. They are all in tools/scenarios.ps1." }
                    [ordered]@{ condition = $named.Value; temperature = (Read-Number $node.Value['temperature'] 'temperature' -60 60) }
                }
            }
            default { (Read-Word $node $name @('true', 'false')) -ceq 'true' }
        }
    }
    return $state
}

# Every group: name -> line, tests, and either its pictures or the setting it goes through.
function Get-Scenarios {
    $file = Read-Yaml ([IO.File]::ReadAllLines((Join-Path $root $scenarioFile)))
    if ($file.Kind -ne 'map' -or -not $file.Value.Contains('defaults')) { Stop-AtLine 1 "the file needs a 'defaults' group." }
    $basics = 'battery', 'charging', 'clock', 'units'
    Assert-Fields $file.Value['defaults'] "'defaults'" $basics $basics
    $defaults = Read-State $file.Value['defaults'].Value ([ordered]@{})

    $groups = [ordered]@{}
    # Group and picture names: levels.conf uses both, so none may mean two things.
    $taken = @{}
    foreach ($name in $file.Value.Keys) {
        if ($name -eq 'defaults') { continue }
        if ($name -cnotmatch '^[a-z0-9-]+$') { Stop-AtLine $file.Value[$name].Line "'$name' is also a folder: use small letters, numbers and dashes." }
        $taken[$name] = $file.Value[$name].Line
    }
    foreach ($name in $taken.Keys | Sort-Object { $taken[$_] }) {
        $node = $file.Value[$name]
        $group = [pscustomobject]@{ Name = $name; Line = $node.Line; Tests = @(); State = $null; Pictures = [ordered]@{}; Setting = ''; Skip = @(); Table = ''; Shows = ''; LookFor = '' }
        if ($node.Kind -eq 'map' -and $node.Value.Contains('setting')) {
            Assert-Fields $node "group '$name'" (@('setting', 'skip', 'table', 'shows', 'look_for', 'tests') + $stateFields) @('setting', 'table', 'shows', 'look_for')
            $fields = $node.Value
            $group.Setting = Read-Text $fields['setting'] 'setting'
            $group.Table = Read-Text $fields['table'] 'table'
            if (-not (Test-Path -LiteralPath (Join-Path $root $group.Table) -PathType Leaf)) { Stop-AtLine $fields['table'].Line "there is no file '$($group.Table)'." }
            $group.Shows = Read-Text $fields['shows'] 'shows'
            $group.LookFor = Read-Text $fields['look_for'] 'look_for'
            if ($fields.Contains('skip')) { $group.Skip = @(Read-List $fields['skip'] 'skip' | ForEach-Object { Read-Number $_ 'skip' 0 9999 }) }
        } else {
            Assert-Fields $node "group '$name'" (@('pictures', 'tests') + $stateFields) @('pictures')
        }
        $group.Tests = @(Read-Tests $node.Value)
        $group.State = Read-State $node.Value $defaults
        if (-not $group.Setting) {
            $list = $node.Value['pictures']
            if ($list.Kind -ne 'map') { Stop-AtLine $list.Line "'pictures' needs the name of a picture below it, with its fields below that." }
            foreach ($picture in $list.Value.Keys) {
                $one = $list.Value[$picture]
                if ($picture -cnotmatch '^[a-z0-9-]+$') { Stop-AtLine $one.Line "'$picture' is also a file name: use small letters, numbers and dashes." }
                if ($taken.ContainsKey($picture)) { Stop-AtLine $one.Line "the name '$picture' is already used in line $($taken[$picture])." }
                $taken[$picture] = $one.Line
                Assert-Fields $one "picture '$picture'" (@('shows', 'look_for', 'tests') + $stateFields) @('shows', 'look_for')
                $group.Pictures[$picture] = [pscustomobject]@{
                    Name = $picture; Line = $one.Line
                    Shows = Read-Text $one.Value['shows'] 'shows'; LookFor = Read-Text $one.Value['look_for'] 'look_for'
                    Tests = @(@($group.Tests) + @(Read-Tests $one.Value) | Select-Object -Unique)
                    State = Read-State $one.Value $group.State
                }
            }
        }
        $groups[$name] = $group
    }
    return $groups
}

# What a picture line in levels.conf asks for, as groups with only the wanted pictures. Each
# word is a group, or one picture of a group.
function Select-Pictures($Groups, [string[]]$Words, [int]$Line) {
    $wanted = [ordered]@{}
    foreach ($word in $Words) {
        $group = $Groups[$word]
        $pictures = @(if ($group) { $group.Pictures.Values })
        if (-not $group) {
            $group = $Groups.Values | Where-Object { $_.Pictures.Contains($word) }
            if (-not $group) { Stop-WithError "tests/levels.conf, line ${Line}: '$word' is not a group or picture in $scenarioFile" }
            $pictures = @($group.Pictures[$word])
        }
        if (-not $wanted.Contains($group.Name)) { $wanted[$group.Name] = [pscustomobject]@{ Group = $group; Pictures = @() } }
        elseif (-not $pictures -or @($wanted[$group.Name].Pictures | Where-Object { $_ -in $pictures })) { Stop-WithError "tests/levels.conf, line ${Line}: '$word' is there twice" }
        $wanted[$group.Name].Pictures += $pictures
    }
    return , @($wanted.Values)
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
    $lines = @("# Made from $scenarioFile by every look run, for ""ciqkit sim scenario <name>"". Don't edit.")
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
