<#
.SYNOPSIS
Open a conductor slot for one repository in the conductor's own herdr tab, and start its session.

.DESCRIPTION
The tab keeps one grid: one slot sits right of the conductor at 50:50, two stack in the right
column with the conductor full height on the left, and three make a 2x2 with the conductor top-left.
The script counts the tab's panes, picks the split target and direction from where the open slots
sit (so a slot closed by -Replace, or by hand, is refilled into the same grid), splits at 0.5,
labels the new pane `conduct:<folder>` at once, and starts the agent with -AgentArgs, one string
split on spaces (`--dangerously-skip-permissions --effort <level>`). The session's name is the folder
lower-cased, every character outside a-z, 0-9, _ and - replaced by -, prefixed r- when it does not
start with a letter, cut to 32 characters, and suffixed -2 (then -3, ...) on a clash.

-Replace <pane> first closes that slot, which must be a `conduct:` pane of this tab: the caller has
judged its session free. -Conductor names the conductor's pane (default: $env:HERDR_PANE_ID).

Prints `pane <id>`, `session <name>` and `seq <state_change_seq>`, and exits 0. Exits 4 after the
same three lines and `not-ready` with herdr's error when the agent waits on a startup dialog;
3 with `refused: <why>` on stderr when the tab already holds four panes or is narrower than 120
columns, or -Replace names no slot; 1 with herdr's error on stderr when a herdr call fails; 2 on
a malformed argument.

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
$ratio = '0.5'
$maxPanes = 4
$minWidth = 120
$nameLength = 32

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

function Get-SessionName([string]$Text) {
    $base = $Text.ToLowerInvariant() -creplace '[^a-z0-9_-]', '-'
    if ($base -cnotmatch '^[a-z]') { $base = "r-$base" }
    if ($base.Length -gt $nameLength) { $base = $base.Substring(0, $nameLength) }
    $taken = @((Invoke-Herdr agent list).agents | ForEach-Object { $_.name } | Where-Object { $_ })
    $candidate = $base
    $n = 2
    while ($taken -contains $candidate) {
        $suffix = "-$n"
        $candidate = $base.Substring(0, [Math]::Min($base.Length, $nameLength - $suffix.Length)) + $suffix
        $n++
    }
    return $candidate
}

if (-not $Conductor) { Exit-With 2 'open-slot.ps1: no conductor pane: run inside herdr or pass -Conductor' }
if (-not (Test-Path -LiteralPath $Root -PathType Container)) { Exit-With 2 "open-slot.ps1: '$Root' is not a directory" }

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
