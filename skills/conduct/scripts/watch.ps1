<#
.SYNOPSIS
Wait until one of several targets settles, then print which one and how.

.DESCRIPTION
Read-only. The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one
included), herdr-core (the herdr app) where HC_TERMINAL_ID is set outside a TUI pane, and the TUI
otherwise. One process watches every target given, polling each of them:
  <name>:<after-seq>        a herdr agent in flight. The seq is state_change_seq under the TUI and
                            `turn` under herdr-core. It settles when the seq is above <after-seq>
                            and the status is idle, done, blocked or unknown; under herdr-core, when
                            `turn` is above it and the status read-session maps from `hc get <name>
                            --json` is not working. When an idle or done session's last outcome line
                            on screen (`herdr agent read`, or `hc read`) is `orchestrate: waiting on
                            executors`, that is a pause, not a settle: the watcher takes that number
                            as the new baseline and keeps waiting. Under herdr-core, where its first
                            poll read blocked, it also settles at the first poll that reads idle,
                            done, unknown or no-agent at that same turn: a dialog answered without a
                            turn, never a pause. From blocked to working it waits for the turn.
  <name>:<after-seq>:held   a held herdr agent: settles at any state change after <after-seq>,
                            which is the user answering or resuming it in its pane. Under herdr-core
                            it settles when `turn` is above <after-seq>, the first poll included,
                            and otherwise when `turn` or the status differs from its first poll's.
                            Under herdr-core neither form sees a change made without a turn between
                            the conductor's read and the first poll, such as a dialog answered in
                            those seconds: that target waits for a later change or the timeout.
  <folder>!<n>              review request <n> of the repository in <folder>, on GitLab or GitHub
                            as its origin remote says: settles when it is merged or closed.
  <folder>@<sha>            the pipeline of the full commit <sha> there: settles when it finishes.

On a settle it prints `settled <name> <status>` and herdr's JSON (`hc get`'s under herdr-core) for
an agent, `settled <target> merged` and `commit <sha>` (the commit it left on its target branch) or
`settled <target> closed` for a review request, and `settled <target> <status>` and `url <url>` for
a pipeline, then exits 0. A change that happened before the watcher started is caught on the first
poll. Exits 1 with `gone <name>` and herdr's error when an agent is gone, or `unreadable <target>`
and the forge's error after three failed reads in a row; 2 on a malformed argument; and 3 with
`timeout` when -TimeoutSeconds runs out (0 waits indefinitely). Under herdr-core an agent is gone
only when `hc get` exits 3 with error kind not_found or answers state finished: any other failed
`hc get` is no reading, neither a settle nor gone, and the next poll tries again until the timeout.
Forge targets need gh or glab.

herdr-core's native waiting is not used: `hc wait <t>` waits for one named terminal and returns when
it stops working or exits, which is not this condition. It has no turn-above-seq test and no
any-change test for a held target, cannot see the pause line, cannot watch forge targets beside
sessions, and returns on its own timeout (180 s by default). The watcher polls `hc get` instead.
-IntervalSeconds and -TimeoutSeconds (60 and 3600) are what the tests shorten.

Runs under Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
powershell -NoProfile -File scripts/watch.ps1 -Targets billing-service:41,portal:17:held,portal!12
#>
param(
    [Parameter(Mandatory = $true)][Alias('Sessions')][string]$Targets,
    [int]$IntervalSeconds = 60,
    [int]$TimeoutSeconds = 3600,
    [int]$Lines = 25
)

$onCore = [bool]$env:HC_TERMINAL_ID -and $env:HERDR_ENV -ne '1'
$hcNotFound = 3
$reportedStates = @('working', 'blocked', 'idle', 'done')
$settled = @('idle', 'done', 'blocked', 'unknown')
$answered = @('idle', 'done', 'unknown', 'no-agent')
$outcome = 'orchestrate: (done|stopped|waiting on executors)'
$pause = 'orchestrate: waiting on executors'
$pipelineDone = @('success', 'failed', 'canceled', 'skipped', 'manual')
$runPassed = @('success', 'skipped', 'neutral')
$maxFailures = 3

function Get-Remote([string]$Folder) {
    $url = & git -C $Folder remote get-url origin 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $url) { return $null }
    if ($url -match '^[a-z+]+://(?:[^@/]+@)?([^/:]+)(?::\d+)?/(.+?)(?:\.git)?/?$' -or
        $url -match '^(?:[^@]+@)?([^:/]+):(.+?)(?:\.git)?/?$') {
        $forge = if ($Matches[1] -eq 'github.com') { 'github' } else { 'gitlab' }
        return @{ Forge = $forge; Host = $Matches[1]; Path = $Matches[2] }
    }
    return $null
}

function ConvertTo-ForgeTarget([string]$Text, [string]$Kind, [string]$Folder, [string]$Ref) {
    $remote = Get-Remote $Folder
    if (-not $remote) { return "watch.ps1: '$Text' names no folder with an origin remote" }
    return [pscustomobject]@{
        Text = $Text; Kind = $Kind; Ref = $Ref; Failures = 0
        Forge = $remote.Forge; Host = $remote.Host; Path = $remote.Path
    }
}

function ConvertTo-AgentTarget([string]$Text) {
    $kind = if ($Text.EndsWith(':held')) { 'held' } else { 'agent' }
    $pair = if ($kind -eq 'held') { $Text.Substring(0, $Text.Length - 5) } else { $Text }
    $cut = $pair.LastIndexOf(':')
    $seq = 0L
    if ($cut -lt 1 -or -not [long]::TryParse($pair.Substring($cut + 1), [ref]$seq)) {
        return "watch.ps1: '$Text' is not <name>:<after-seq>[:held]"
    }
    return [pscustomobject]@{ Text = $Text; Kind = $kind; Ref = $pair.Substring(0, $cut); After = $seq; Seen = $null }
}

function ConvertTo-Target([string]$Text) {
    $at = $Text.LastIndexOf('@')
    $bang = $Text.LastIndexOf('!')
    if ($at -gt 0) {
        if ($Text.Substring($at + 1) -cnotmatch '^[0-9a-f]{40}$') { return "watch.ps1: '$Text' is not <folder>@<full commit sha>" }
        return ConvertTo-ForgeTarget $Text 'pipeline' $Text.Substring(0, $at) $Text.Substring($at + 1)
    }
    if ($bang -gt 0) {
        if ($Text.Substring($bang + 1) -notmatch '^\d+$') { return "watch.ps1: '$Text' is not <folder>!<review request number>" }
        return ConvertTo-ForgeTarget $Text 'review' $Text.Substring(0, $bang) $Text.Substring($bang + 1)
    }
    return ConvertTo-AgentTarget $Text
}

function Test-Paused([string]$Name, [int]$Count) {
    $screen = if ($onCore) {
        & hc read $Name --lines $Count 2>&1 | ForEach-Object { "$_" }
    } else {
        & herdr agent read $Name --source recent-unwrapped --lines $Count 2>&1 | ForEach-Object { "$_" }
    }
    if ($LASTEXITCODE -ne 0) { return $false }
    $last = $null
    foreach ($line in $screen) {
        if ($line -match $outcome) { $last = $Matches[0] }
    }
    return ($last -eq $pause)
}

function ConvertFrom-CoreAnswer([string]$Text) { try { return ($Text | ConvertFrom-Json) } catch { return $null } }

function Get-CoreStatus($Terminal) {
    $state = if ($Terminal.status) { $Terminal.status.state } else { $null }
    if ($reportedStates -contains $state) { return $state }
    if ($state -eq 'error') { return 'done' }
    if ($state) { return 'unknown' }
    if ($Terminal.reported -eq $true -and $null -ne $Terminal.pid -and $Terminal.foreground.pid -eq $Terminal.pid) { return 'no-agent' }
    return 'unknown'
}

function Test-CoreChanged($Target, [string]$Status, [long]$Turn) {
    if ($Turn -gt $Target.After) { return $true }
    $seen = "$Turn $Status"
    if ($null -eq $Target.Seen) {
        $Target.Seen = $seen
        return $false
    }
    return ($Target.Seen -cne $seen)
}

function Test-CoreAnswered($Target, [string]$Status, [long]$Turn) {
    if ($null -eq $Target.Seen) { $Target.Seen = "$Turn $Status" }
    return ($Target.Seen -ceq "$Turn blocked" -and $answered -contains $Status)
}

function Test-CoreSettled($Target, [string]$Status, [long]$Turn, [int]$Count) {
    if ($Target.Kind -eq 'held') { return (Test-CoreChanged $Target $Status $Turn) }
    if (Test-CoreAnswered $Target $Status $Turn) { return $true }
    if ($Turn -le $Target.After -or $Status -eq 'working') { return $false }
    if (@('idle', 'done') -contains $Status -and (Test-Paused $Target.Ref $Count)) {
        $Target.After = $Turn
        return $false
    }
    return $true
}

function Get-CoreSettle($Target, [int]$Count) {
    $text = (& hc get $Target.Ref --json 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
    $terminal = ConvertFrom-CoreAnswer $text
    if (($code -eq $hcNotFound -and $terminal.error.kind -eq 'not_found') -or ($code -eq 0 -and $terminal.state -eq 'finished')) {
        return @{ Code = 1; Lines = @("gone $($Target.Ref)", $text) }
    }
    if ($code -ne 0 -or $terminal.state -ne 'live') { return $null }
    $status = Get-CoreStatus $terminal
    $turn = if ($null -ne $terminal.turn) { [long]$terminal.turn } else { 0L }
    if (-not (Test-CoreSettled $Target $status $turn $Count)) { return $null }
    return @{ Code = 0; Lines = @("settled $($Target.Ref) $status", $text) }
}

function Get-AgentSettle($Target, [int]$Count) {
    if ($onCore) { return Get-CoreSettle $Target $Count }
    $text = (& herdr agent get $Target.Ref 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) { return @{ Code = 1; Lines = @("gone $($Target.Ref)", $text) } }
    $state = ($text | ConvertFrom-Json).result.agent
    if ($state.state_change_seq -le $Target.After) { return $null }
    if ($Target.Kind -eq 'agent') {
        if ($settled -notcontains $state.agent_status) { return $null }
        if (@('idle', 'done') -contains $state.agent_status -and (Test-Paused $Target.Ref $Count)) {
            $Target.After = [long]$state.state_change_seq
            return $null
        }
    }
    return @{ Code = 0; Lines = @("settled $($Target.Ref) $($state.agent_status)", $text) }
}

function Invoke-Forge($Target, [string]$Endpoint) {
    if ($Target.Forge -eq 'github') {
        return & gh api --hostname $Target.Host "repos/$($Target.Path)/$Endpoint" 2>&1 | ForEach-Object { "$_" }
    }
    $project = $Target.Path -replace '/', '%2F'
    return & glab api --hostname $Target.Host "projects/$project/$Endpoint" 2>&1 | ForEach-Object { "$_" }
}

function Get-ReviewState($Response) {
    if ($Response.merged -eq $true -or $Response.state -eq 'merged') {
        $commit = @($Response.merge_commit_sha, $Response.squash_commit_sha, $Response.sha) | Where-Object { $_ } | Select-Object -First 1
        return @('merged', "commit $commit")
    }
    if ($Response.state -eq 'closed') { return @('closed', $null) }
    return @('open', $null)
}

function Get-RunsState($Runs) {
    if ($Runs.Count -eq 0) { return @('running', $null) }
    if (@($Runs | Where-Object { @('completed', 'waiting') -notcontains $_.status }).Count -gt 0) { return @('running', $null) }
    $waiting = @($Runs | Where-Object { $_.status -eq 'waiting' })
    if ($waiting.Count -gt 0) { return @('waiting', "url $($waiting[0].html_url)") }
    $failed = @($Runs | Where-Object { $runPassed -notcontains $_.conclusion })
    $deciding = if ($failed.Count -gt 0) { $failed[0] } else { $Runs[0] }
    return @($deciding.conclusion, "url $($deciding.html_url)")
}

function Get-PipelineState($Target, $Response) {
    if ($Target.Forge -eq 'github') { return Get-RunsState @($Response.workflow_runs) }
    $pipeline = @($Response) | Select-Object -First 1
    if ($pipeline -and $pipelineDone -contains $pipeline.status) { return @($pipeline.status, "url $($pipeline.web_url)") }
    return @('running', $null)
}

function Get-ForgeEndpoint($Target) {
    switch ("$($Target.Forge):$($Target.Kind)") {
        'github:review' { return "pulls/$($Target.Ref)" }
        'gitlab:review' { return "merge_requests/$($Target.Ref)" }
        'github:pipeline' { return "actions/runs?head_sha=$($Target.Ref)&per_page=100" }
        default { return "pipelines?sha=$($Target.Ref)&per_page=1" }
    }
}

function Read-Forge($Target) {
    $text = (Invoke-Forge $Target (Get-ForgeEndpoint $Target)) -join "`n"
    if ($LASTEXITCODE -ne 0) { return @{ Text = $text } }
    try {
        return @{ Text = $text; Response = ($text | ConvertFrom-Json) }
    } catch {
        return @{ Text = "$text`n$($_.Exception.Message)" }
    }
}

function Get-ForgeSettle($Target) {
    $read = Read-Forge $Target
    if ($null -eq $read.Response) {
        $Target.Failures++
        if ($Target.Failures -lt $maxFailures) { return $null }
        return @{ Code = 1; Lines = @("unreadable $($Target.Text)", $read.Text) }
    }
    $Target.Failures = 0
    $state = if ($Target.Kind -eq 'review') { Get-ReviewState $read.Response } else { Get-PipelineState $Target $read.Response }
    if (@('open', 'running') -contains $state[0]) { return $null }
    return @{ Code = 0; Lines = @(@("settled $($Target.Text) $($state[0])", $state[1]) | Where-Object { $_ }) }
}

$watched = @()
foreach ($text in ($Targets -split '[,\s]+' | Where-Object { $_ })) {
    $target = ConvertTo-Target $text
    if ($target -is [string]) {
        Write-Output $target
        exit 2
    }
    $watched += $target
}
if ($watched.Count -eq 0) {
    Write-Output 'watch.ps1: no target given'
    exit 2
}

$deadline = if ($TimeoutSeconds -gt 0) { (Get-Date).AddSeconds($TimeoutSeconds) } else { $null }

while ($true) {
    foreach ($target in $watched) {
        $settle = if (@('agent', 'held') -contains $target.Kind) { Get-AgentSettle $target $Lines } else { Get-ForgeSettle $target }
        if ($settle) {
            $settle.Lines | ForEach-Object { Write-Output $_ }
            exit $settle.Code
        }
    }
    if ($deadline -and (Get-Date) -ge $deadline) {
        Write-Output 'timeout'
        exit 3
    }
    Start-Sleep -Seconds $IntervalSeconds
}
