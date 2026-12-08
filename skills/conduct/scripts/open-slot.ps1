<#
.SYNOPSIS
Open a conductor slot for one repository in the conductor's own herdr tab, and start its session,
with the same printed lines and exit codes under either herdr runtime.

.DESCRIPTION
The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one included),
herdr-core (the herdr app) where HC_TERMINAL_ID is set outside a TUI pane, and the TUI otherwise.
Under the herdr TUI the tab keeps one grid: one slot sits right of the conductor at 50:50, two stack
in the right column with the conductor full height on the left, and three make a 2x2 with the
conductor top-left. The script counts the tab's panes, picks the split target and direction from
where the open slots sit (so a slot closed by -Replace, or by hand, is refilled into the same
grid), splits at 0.5, labels the new pane `conduct:<folder>` at once, and starts the agent with
-AgentArgs, one string split on spaces (`--dangerously-skip-permissions --effort <level>`).
Under herdr-core the conductor's space and tab are the `herdr.space` and `herdr.tab` labels of
`hc get $env:HC_TERMINAL_ID` (exit 2 without them; -Kind codex is refused with exit 2). Its slots are
the terminals of `hc ls --json --label herdr.tab=<tab>` whose `hc get` labels carry `conduct.slot`
(`hc ls` shows no labels); no width check applies. One background `hc run`, every option before the
program, starts Claude Code with --json, --name, --cwd <root>, --outlive-parent, --no-notify, the
labels `herdr.space`, `herdr.tab` and `conduct.slot=<folder>`, then the agent arguments. -Replace <slot> (an address or a name) runs `hc kill`, waits up
to 10 s for the terminal to finish, runs `hc rm`, then opens the new slot. The script then waits up to
60 s for the session's first reported status and prints its `turn` as the seq; with none by then it
exits 4 as not ready. The session's name, under both runtimes, is the folder lower-cased, every
character outside a-z, 0-9, _ and - replaced by -, prefixed r- when it does not start with a letter,
cut to 32 characters, and suffixed -2 (then -3, ...) on a clash (under herdr-core, on `name_taken`).
The contract does not change with the runtime. Prints `pane <id>` (herdr-core: the terminal's address),
`session <name>` and `seq <n>`, and exits 0. Exits 4 after the same three lines and `not-ready` with
the error (herdr-core: the reported kind and message) when the agent waits on a startup dialog; 3
with `refused: <why>` on stderr when the tab already holds four panes (herdr-core: three slots) or is
narrower than 120 columns (the TUI only), or -Replace names no slot (the TUI: no `conduct:` pane of
this tab; herdr-core: no `conduct.slot` terminal of it); 1 with the runtime's error on stderr when a
herdr or hc call fails; 2 on a malformed argument. -Replace first ends that slot: the caller has
judged its session free. -Conductor names the TUI conductor's pane (default: $env:HERDR_PANE_ID).

Runs under Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
powershell -NoProfile -File scripts/open-slot.ps1 portal C:\work\portal -AgentArgs '--dangerously-skip-permissions --effort high'
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Folder,
    [Parameter(Mandatory = $true, Position = 1)][string]$Root,
    [ValidateSet('claude', 'codex')][string]$Kind = 'claude',
    [string]$Replace = '',
    [string]$Conductor = $env:HERDR_PANE_ID,
    [string]$AgentArgs = ''
)

$slotPrefix = 'conduct:'
$spaceLabel = 'herdr.space'
$tabLabel = 'herdr.tab'
$slotLabel = 'conduct.slot'
$ratio = '0.5'
$maxPanes = 4
$minWidth = 120
$nameLength = 32
$maxSlots = 3
$statusWaitSeconds = 60
$endWaitSeconds = 10
$pollSeconds = 1
$maxNameTries = 50
$hcNotFound = 3
$isCore = [bool]$env:HC_TERMINAL_ID -and $env:HERDR_ENV -ne '1'

function Exit-With([int]$Code, [string]$Message) {
    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Invoke-Herdr {
    $text = (& herdr @args 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) { Exit-With 1 $text }
    return ($text | ConvertFrom-Json).result
}

function Test-Slot([string]$Pane) {
    $panes = (Invoke-Herdr pane list --workspace $script:workspace).panes
    return @($panes | Where-Object { $_.tab_id -eq $script:tab -and $_.pane_id -eq $Pane -and "$($_.label)".StartsWith($slotPrefix) }).Count -gt 0
}

function Get-Geometry {
    $layout = (Invoke-Herdr pane layout --pane $Conductor).layout
    $own = ($layout.panes | Where-Object { $_.pane_id -eq $Conductor }).rect
    $others = @($layout.panes | Where-Object { $_.pane_id -ne $Conductor })
    return @{
        Width = $layout.area.width
        Others = $others.Count
        Right = @($others | Where-Object { $_.rect.x -ge $own.x + $own.width })
        Below = @($others | Where-Object { $_.rect.x -lt $own.x + $own.width -and $_.rect.y -ge $own.y + $own.height })
    }
}

function Move-BesideConductor([string]$Pane) {
    [void](Invoke-Herdr pane move $Pane --new-tab --workspace $script:workspace --no-focus)
    [void](Invoke-Herdr pane move $Pane --tab $script:tab --split right --target-pane $Conductor --ratio $ratio --no-focus)
}

function Split-Pane([string]$Pane, [string]$Direction) {
    return (Invoke-Herdr pane split $Pane --direction $Direction --ratio $ratio --cwd $Root --no-focus).pane.pane_id
}

function Open-Pane {
    $geometry = Get-Geometry
    if ($geometry.Others -ge $maxPanes - 1) { Exit-With 3 "refused: the tab already holds $maxPanes panes" }
    if ($geometry.Width -lt $minWidth) { Exit-With 3 "refused: the tab is $($geometry.Width) columns wide, under $minWidth" }
    $right = $geometry.Right
    if ($right.Count -eq 0 -and $geometry.Below.Count -gt 0 -and (Test-Slot $geometry.Below[0].pane_id)) {
        Move-BesideConductor $geometry.Below[0].pane_id
        $right = @($geometry.Below[0])
    }
    switch ($right.Count) {
        0 { return Split-Pane $Conductor 'right' }
        1 { return Split-Pane $right[0].pane_id 'down' }
        default { return Split-Pane $Conductor 'down' }
    }
}

function Get-SessionBase([string]$Text) {
    $base = $Text.ToLowerInvariant() -creplace '[^a-z0-9_-]', '-'
    if ($base -cnotmatch '^[a-z]') { $base = "r-$base" }
    if ($base.Length -gt $nameLength) { $base = $base.Substring(0, $nameLength) }
    return $base
}

function Get-SuffixedName([string]$Base, [int]$Number) {
    $suffix = "-$Number"
    return $Base.Substring(0, [Math]::Min($Base.Length, $nameLength - $suffix.Length)) + $suffix
}

function Get-SessionName([string]$Text) {
    $base = Get-SessionBase $Text
    $taken = @((Invoke-Herdr agent list).agents | ForEach-Object { $_.name } | Where-Object { $_ })
    $candidate = $base
    $n = 2
    while ($taken -contains $candidate) {
        $candidate = Get-SuffixedName $base $n
        $n++
    }
    return $candidate
}

function Open-UnderTui {
    $place = (Invoke-Herdr pane get $Conductor).pane
    $script:tab = $place.tab_id
    $script:workspace = $place.workspace_id
    if ($Replace) {
        if (-not (Test-Slot $Replace)) { Exit-With 3 "refused: '$Replace' is not a $slotPrefix pane of this tab" }
        [void](Invoke-Herdr pane close $Replace)
    }
    $pane = Open-Pane
    [void](Invoke-Herdr pane rename $pane "$slotPrefix$Folder")
    $name = Get-SessionName $Folder
    $start = @('agent', 'start', $name, '--kind', $Kind, '--pane', $pane)
    $extra = @($AgentArgs -split '\s+' | Where-Object { $_ })
    if ($extra.Count -gt 0) { $start += @('--') + $extra }
    $startError = (& herdr @start 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $startStatus = $LASTEXITCODE
    $agent = (& herdr agent get $name 2>$null | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) { Exit-With 1 $startError }
    Write-Output "pane $pane"
    Write-Output "session $name"
    Write-Output "seq $(($agent | ConvertFrom-Json).result.agent.state_change_seq)"
    if ($startStatus -eq 0) { exit 0 }
    Write-Output 'not-ready'
    Write-Output $startError
    exit 4
}

function Invoke-Hc {
    $text = (& hc @args 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) { Exit-With 1 $text }
    if (-not $text) { return $null }
    return ($text | ConvertFrom-Json)
}

function ConvertFrom-CoreAnswer([string]$Text) { try { return ($Text | ConvertFrom-Json) } catch { return $null } }

function Get-Label($Terminal, [string]$Key) {
    $property = if ($Terminal.labels) { $Terminal.labels.PSObject.Properties[$Key] } else { $null }
    if ($property) { return "$($property.Value)" }
    return $null
}

function Get-CorePlace {
    $terminal = Invoke-Hc get $env:HC_TERMINAL_ID --json
    $script:space = Get-Label $terminal $spaceLabel
    $script:tab = Get-Label $terminal $tabLabel
    if ($script:space -and $script:tab) { return }
    Exit-With 2 "open-slot.ps1: terminal $env:HC_TERMINAL_ID carries no $spaceLabel and $tabLabel labels: run inside a terminal of the app's tab"
}

function Get-CoreTerminal([string]$Address) {
    $text = (& hc get $Address --json 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
    $answer = ConvertFrom-CoreAnswer $text
    if ($code -eq 0) { return $answer }
    if ($code -eq $hcNotFound -and $answer.error.kind -eq 'not_found') { return $null }
    Exit-With 1 $text
}

function Get-CoreSlot {
    $listed = @((Invoke-Hc ls --json --label "$tabLabel=$script:tab").terminals)
    $slots = @()
    foreach ($entry in $listed) {
        if (-not $entry) { continue }
        $terminal = Get-CoreTerminal $entry.address
        if ($terminal -and $null -ne (Get-Label $terminal $slotLabel)) { $slots += $terminal }
    }
    return $slots
}

function Wait-CoreFinished([string]$Address) {
    $deadline = [DateTime]::UtcNow.AddSeconds($endWaitSeconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        if ((Invoke-Hc get $Address --json).state -eq 'finished') { return }
        Start-Sleep -Seconds $pollSeconds
    }
    Exit-With 1 "$Address did not finish after hc kill"
}

function Remove-CoreSlot($Slots) {
    $target = @($Slots | Where-Object { $_.address -ceq $Replace -or $_.name -ceq $Replace }) | Select-Object -First 1
    if (-not $target) { Exit-With 3 "refused: '$Replace' is not a $slotLabel terminal of this tab" }
    [void](Invoke-Hc kill $target.address)
    Wait-CoreFinished $target.address
    [void](Invoke-Hc rm $target.address)
}

function Invoke-CoreRun([string]$Name) {
    $run = @('run', '--bg', '--json', '--name', $Name, '--cwd', $Root, '--outlive-parent', '--no-notify',
        '--label', "$spaceLabel=$script:space", '--label', "$tabLabel=$script:tab", '--label', "$slotLabel=$Folder", 'claude')
    $run += @($AgentArgs -split '\s+' | Where-Object { $_ })
    $text = (& hc @run 2>&1 | ForEach-Object { "$_" }) -join "`n"
    return @{ Code = $LASTEXITCODE; Text = $text }
}

function Start-CoreSession {
    $base = Get-SessionBase $Folder
    $candidate = $base
    $n = 2
    while ($true) {
        $result = Invoke-CoreRun $candidate
        if ($result.Code -eq 0) { break }
        $answer = ConvertFrom-CoreAnswer $result.Text
        if (-not $answer -or $answer.error.kind -ne 'name_taken' -or $n -gt $maxNameTries) { Exit-With 1 $result.Text }
        $candidate = Get-SuffixedName $base $n
        $n++
    }
    $address = (ConvertFrom-CoreAnswer $result.Text).address
    if (-not $address) { Exit-With 1 "hc run answered without an address: $($result.Text)" }
    return @{ Name = $candidate; Address = $address }
}

function Wait-CoreStatus($Session) {
    $deadline = [DateTime]::UtcNow.AddSeconds($statusWaitSeconds)
    while ($true) {
        $terminal = Invoke-Hc get $Session.Address --json
        if ($terminal.state -eq 'finished') { Exit-With 1 "$($Session.Name) finished at start: $(ConvertTo-Json -InputObject $terminal -Depth 10 -Compress)" }
        if (($terminal.status -and $terminal.status.state) -or [DateTime]::UtcNow -ge $deadline) { break }
        Start-Sleep -Seconds $pollSeconds
    }
    return $terminal
}

function Open-UnderCore {
    Get-CorePlace
    $slots = @(Get-CoreSlot)
    if ($Replace) { Remove-CoreSlot $slots } elseif ($slots.Count -ge $maxSlots) { Exit-With 3 "refused: the tab already holds $maxSlots slots" }
    $session = Start-CoreSession
    $terminal = Wait-CoreStatus $session
    Write-Output "pane $($session.Address)"
    Write-Output "session $($session.Name)"
    Write-Output "seq $(if ($terminal.turn) { $terminal.turn } else { 0 })"
    $state = if ($terminal.status) { $terminal.status.state } else { $null }
    if ($state -and $state -ne 'blocked') { exit 0 }
    Write-Output 'not-ready'
    if (-not $state) { Write-Output "no status reported within $statusWaitSeconds s"; exit 4 }
    $notice = (@($terminal.status.kind, $terminal.status.msg) | Where-Object { $_ }) -join ': '
    Write-Output $(if ($notice) { $notice } else { 'blocked' })
    exit 4
}

if ($isCore -and $Kind -ne 'claude') { Exit-With 2 "open-slot.ps1: -Kind $Kind is not supported under herdr-core: it starts Claude Code only" }
if (-not $isCore -and -not $Conductor) { Exit-With 2 'open-slot.ps1: no conductor pane: run inside herdr or pass -Conductor' }
if (-not (Test-Path -LiteralPath $Root -PathType Container)) { Exit-With 2 "open-slot.ps1: '$Root' is not a directory" }

if ($isCore) { Open-UnderCore } else { Open-UnderTui }
