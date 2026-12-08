$osSpace = 'sp-1'
$osTab = 'tab-7'
$osAgentArgs = '--dangerously-skip-permissions --effort high'
$osLsCall = 'hc ls --json --label herdr.tab=tab-7'
$osIdle = @{ app = 'claude-code'; state = 'idle' }

function Initialize-OsRoot {
    $script:osRoot = Join-Path (Join-Path $env:HOME 'repos') 'Portal'
    New-Item -ItemType Directory -Force -Path $script:osRoot | Out-Null
}

function New-OsSlot([string]$Address, [string]$Name) {
    return @{ address = $Address; name = $Name; state = 'live'; labels = @{ 'herdr.space' = $osSpace; 'herdr.tab' = $osTab; 'conduct.slot' = $Name } }
}

function New-OsTerminal([string]$Address, $Status, [int]$Turn) {
    return @{ address = $Address; state = 'live'; status = $Status; turn = $Turn; labels = @{} }
}

function Get-OsRunArgs([string]$Name) {
    return @('run', '--bg', '--json', '--name', $Name, '--cwd', $script:osRoot, '--outlive-parent', '--no-notify',
        '--label', "herdr.space=$osSpace", '--label', "herdr.tab=$osTab", '--label', 'conduct.slot=Portal', 'claude',
        '--dangerously-skip-permissions', '--effort', 'high')
}

function Get-OsRunCall([string]$Name) { return 'hc ' + ((Get-OsRunArgs $Name) -join ' ') }

function New-OsConductorCall($Labels) {
    return @{ program = 'hc'; args = @('get', 't1', '--json'); stdout = @{ address = 't1'; state = 'live'; labels = $Labels } }
}

function Get-OsListed($Terminal) {
    $entry = @{ address = $Terminal.address; agent = 'claude-code'; cwd = '/work'; state = $Terminal.state; status = 'idle'; turn = 1; where = 'tab-7' }
    if ($Terminal.ContainsKey('name')) { $entry['name'] = $Terminal.name }
    return $entry
}

function Get-OsGetCall($Terminal) {
    $callArgs = @('get', $Terminal.address, '--json')
    if ($Terminal.ContainsKey('gone')) {
        $answer = @{ error = @{ kind = 'not_found'; message = "no terminal $($Terminal.address)" } }
        return @{ program = 'hc'; args = $callArgs; stderr = $answer; 'exit' = 3 }
    }
    $plain = @{}
    foreach ($key in @($Terminal.Keys | Where-Object { $_ -ne 'custom' })) { $plain[$key] = $Terminal[$key] }
    return @{ program = 'hc'; args = $callArgs; stdout = $plain }
}

function Set-OsFixture($Terminals, $Extra) {
    $listed = @(foreach ($terminal in @($Terminals)) { Get-OsListed $terminal })
    $ls = @{ program = 'hc'; args = @('ls', '--json', '--label', 'herdr.tab=tab-7')
        stdout = @{ terminals = $listed; hidden_finished = 0 } }
    $gets = @(foreach ($terminal in @($Terminals)) { if (-not $terminal.ContainsKey('custom')) { Get-OsGetCall $terminal } })
    Set-Fixture (@((New-OsConductorCall @{ 'herdr.space' = $osSpace; 'herdr.tab' = $osTab }), $ls) + @($Extra) + $gets)
}

function Get-OsStartEntries([string]$Name, [string]$Address, $Terminal) {
    return @(
        @{ program = 'hc'; args = (Get-OsRunArgs $Name); stdout = @{ address = $Address } },
        @{ program = 'hc'; args = @('get', $Address, '--json'); stdout = $Terminal }
    )
}

function Get-OsThreeSlots {
    $shell = @{ address = 't8'; state = 'live'; labels = @{ 'herdr.tab' = $osTab } }
    return @((New-OsSlot 't3' 'alpha'), (New-OsSlot 't4' 'beta'), $shell, (New-OsSlot 't5' 'gamma'))
}

$osSlotGets = @('hc get t3 --json', 'hc get t4 --json', 'hc get t8 --json', 'hc get t5 --json')

function Invoke-OsOpen([string[]]$Options = @()) {
    return Invoke-ConductScript 'open-slot.ps1' ($Options + @('Portal', $script:osRoot, '-AgentArgs', $osAgentArgs))
}

function Assert-OsStderr([string]$Expected) {
    Assert-Same $Expected ([System.IO.File]::ReadAllText((Join-Path $script:caseDir 'stderr'))) 'stderr'
}

Invoke-Case 'open-slot, herdr-core: a first slot is one background hc run with every option before the program' {
    Use-Core
    Initialize-OsRoot
    Set-OsFixture @() (Get-OsStartEntries 'portal' 't5' (New-OsTerminal 't5' $osIdle 2))
    Assert-Run (Invoke-OsOpen) 0 @('pane t5', 'session portal', 'seq 2') @('hc get t1 --json', $osLsCall, (Get-OsRunCall 'portal'), 'hc get t5 --json')
}

Invoke-Case 'open-slot, herdr-core: a name clash gets the -2 suffix' {
    Use-Core
    Initialize-OsRoot
    $taken = @{ error = @{ kind = 'name_taken'; message = 'the name portal is taken' } }
    $second = Get-OsStartEntries 'portal-2' 't6' (New-OsTerminal 't6' $osIdle 0)
    Set-OsFixture @((New-OsSlot 't3' 'other')) (@(@{ program = 'hc'; args = (Get-OsRunArgs 'portal'); stderr = $taken; 'exit' = 1 }) + $second)
    Assert-Run (Invoke-OsOpen) 0 @('pane t6', 'session portal-2', 'seq 0') @('hc get t1 --json', $osLsCall, 'hc get t3 --json', (Get-OsRunCall 'portal'), (Get-OsRunCall 'portal-2'), 'hc get t6 --json')
}

Invoke-Case 'open-slot, herdr-core: three slots in the tab are refused, counted by the conduct.slot label' {
    Use-Core
    Initialize-OsRoot
    Set-OsFixture (Get-OsThreeSlots) @()
    Assert-Run (Invoke-OsOpen) 3 @() (@('hc get t1 --json', $osLsCall) + $osSlotGets)
    Assert-OsStderr 'refused: the tab already holds 3 slots'
}

function Test-OsReplace([string]$Selector) {
    Use-Core
    Initialize-OsRoot
    $terminals = @(Get-OsThreeSlots | ForEach-Object { if ($_.address -eq 't4') { $_['custom'] = $true }; $_ })
    $replies = @(
        @{ stdout = (New-OsSlot 't4' 'beta') },
        @{ stdout = @{ address = 't4'; state = 'live' } },
        @{ stdout = @{ address = 't4'; state = 'finished' } }
    )
    $ending = @(
        @{ program = 'hc'; args = @('kill', 't4'); stdout = @{ stopped = $true } },
        @{ program = 'hc'; args = @('get', 't4', '--json'); replies = $replies },
        @{ program = 'hc'; args = @('rm', 't4'); stdout = @{ removed = 't4' } }
    )
    Set-OsFixture $terminals ($ending + (Get-OsStartEntries 'portal' 't9' (New-OsTerminal 't9' $osIdle 1)))
    $calls = @('hc get t1 --json', $osLsCall) + $osSlotGets + @('hc kill t4', 'hc get t4 --json', 'hc get t4 --json', 'hc rm t4', (Get-OsRunCall 'portal'), 'hc get t9 --json')
    Assert-Run (Invoke-OsOpen @('-Replace', $Selector)) 0 @('pane t9', 'session portal', 'seq 1') $calls
}

Invoke-Case 'open-slot, herdr-core: --replace by name kills the slot, waits for it to finish, removes it, then opens the new one' { Test-OsReplace 'beta' }
Invoke-Case 'open-slot, herdr-core: --replace by address does the same' { Test-OsReplace 't4' }

Invoke-Case 'open-slot, herdr-core: a terminal that vanished between hc ls and hc get is not a slot' {
    Use-Core
    Initialize-OsRoot
    Set-OsFixture @((New-OsSlot 't3' 'alpha'), @{ address = 't4'; state = 'live'; gone = $true }) (Get-OsStartEntries 'portal' 't5' (New-OsTerminal 't5' $osIdle 0))
    $calls = @('hc get t1 --json', $osLsCall, 'hc get t3 --json', 'hc get t4 --json', (Get-OsRunCall 'portal'), 'hc get t5 --json')
    Assert-Run (Invoke-OsOpen) 0 @('pane t5', 'session portal', 'seq 0') $calls
}

Invoke-Case 'open-slot, herdr-core: --replace refuses a terminal that is not a slot' {
    Use-Core
    Initialize-OsRoot
    Set-OsFixture (Get-OsThreeSlots) @()
    Assert-Run (Invoke-OsOpen @('-Replace', 't8')) 3 @() (@('hc get t1 --json', $osLsCall) + $osSlotGets)
    Assert-OsStderr "refused: 't8' is not a conduct.slot terminal of this tab"
}

Invoke-Case 'open-slot, herdr-core: a dialog at start exits 4 with the reported kind and message' {
    Use-Core
    Initialize-OsRoot
    $blocked = @{ app = 'claude-code'; state = 'blocked'; kind = 'permission'; msg = 'trust this folder' }
    Set-OsFixture @() (Get-OsStartEntries 'portal' 't5' (New-OsTerminal 't5' $blocked 1))
    $output = @('pane t5', 'session portal', 'seq 1', 'not-ready', 'permission: trust this folder')
    Assert-Run (Invoke-OsOpen) 4 $output @('hc get t1 --json', $osLsCall, (Get-OsRunCall 'portal'), 'hc get t5 --json')
}

Invoke-Case 'open-slot, herdr-core: the first reported status is waited for, then the seq is read' {
    Use-Core
    Initialize-OsRoot
    $replies = @(
        @{ stdout = @{ address = 't5'; state = 'live'; status = $null; turn = 0 } },
        @{ stdout = @{ address = 't5'; state = 'live'; status = $osIdle; turn = 0 } }
    )
    $entries = @(@{ program = 'hc'; args = (Get-OsRunArgs 'portal'); stdout = @{ address = 't5' } }, @{ program = 'hc'; args = @('get', 't5', '--json'); replies = $replies })
    Set-OsFixture @() $entries
    $calls = @('hc get t1 --json', $osLsCall, (Get-OsRunCall 'portal'), 'hc get t5 --json', 'hc get t5 --json')
    Assert-Run (Invoke-OsOpen) 0 @('pane t5', 'session portal', 'seq 0') $calls
}

Invoke-Case "open-slot, herdr-core: a failing hc run exits 1 with the core's error on stderr" {
    Use-Core
    Initialize-OsRoot
    $failure = '{"error":{"kind":"spawn_failed","message":"no such program"}}'
    Set-OsFixture @() @(@{ program = 'hc'; args = (Get-OsRunArgs 'portal'); stderr = $failure; 'exit' = 1 })
    Assert-Run (Invoke-OsOpen) 1 @() @('hc get t1 --json', $osLsCall, (Get-OsRunCall 'portal'))
    Assert-OsStderr $failure
}

Invoke-Case 'open-slot, herdr-core: a conductor terminal without the space and tab labels exits 2' {
    Use-Core
    Initialize-OsRoot
    Set-Fixture @((New-OsConductorCall @{}))
    Assert-Run (Invoke-OsOpen) 2 @() @('hc get t1 --json')
    $stderr = [System.IO.File]::ReadAllText((Join-Path $script:caseDir 'stderr'))
    if ($stderr -notmatch 'carries no herdr.space and herdr.tab labels') { throw "stderr names no reason: $stderr" }
}

function Test-OsTui([bool]$IsNested) {
    Use-Tui
    if ($IsNested) { Use-Core 't9' }
    $env:HERDR_PANE_ID = 'p1'
    Initialize-OsRoot
    $root = $script:osRoot
    $layout = @{ result = @{ layout = @{ area = @{ width = 200 }; panes = @(@{ pane_id = 'p1'; rect = @{ x = 0; y = 0; width = 200; height = 50 } }) } } }
    Set-Fixture @(
        @{ program = 'herdr'; args = @('pane', 'get', 'p1'); stdout = @{ result = @{ pane = @{ tab_id = 'w1:1'; workspace_id = 'w1' } } } },
        @{ program = 'herdr'; args = @('pane', 'layout', '--pane', 'p1'); stdout = $layout },
        @{ program = 'herdr'; args = @('pane', 'split', 'p1', '--direction', 'right', '--ratio', '0.5', '--cwd', $root, '--no-focus')
            stdout = @{ result = @{ pane = @{ pane_id = 'p2' } } } },
        @{ program = 'herdr'; args = @('pane', 'rename', 'p2', 'conduct:Portal'); stdout = @{ result = @{} } },
        @{ program = 'herdr'; args = @('agent', 'list'); stdout = @{ result = @{ agents = @() } } },
        @{ program = 'herdr'; args = @('agent', 'start', 'portal', '--kind', 'claude', '--pane', 'p2', '--', '--effort', 'high'); stdout = @{ result = @{} } },
        @{ program = 'herdr'; args = @('agent', 'get', 'portal'); stdout = @{ result = @{ agent = @{ state_change_seq = 3 } } } }
    )
    $calls = @('herdr pane get p1', 'herdr pane layout --pane p1', "herdr pane split p1 --direction right --ratio 0.5 --cwd $root --no-focus",
        'herdr pane rename p2 conduct:Portal', 'herdr agent list', 'herdr agent start portal --kind claude --pane p2 -- --effort high', 'herdr agent get portal')
    Assert-Run (Invoke-ConductScript 'open-slot.ps1' @('Portal', $root, '-AgentArgs', '--effort high')) 0 @('pane p2', 'session portal', 'seq 3') $calls
}

Invoke-Case 'open-slot, herdr TUI: a first slot opens as before' { Test-OsTui $false }
Invoke-Case 'open-slot, herdr TUI: the TUI wins inside a herdr-core terminal' { Test-OsTui $true }
