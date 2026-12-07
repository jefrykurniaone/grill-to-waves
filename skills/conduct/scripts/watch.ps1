<#
.SYNOPSIS
Wait until one of several targets settles, then print which one and how.

.DESCRIPTION
Read-only. One process watches every target given, polling each of them:
  <name>:<after-seq>        a herdr agent in flight: settles when its state_change_seq is above
                            <after-seq> and its status is idle, done, blocked or unknown. When an
                            idle or done session's last outcome line on screen is
                            `orchestrate: waiting on executors`, that is a pause, not a settle: the
                            watcher takes that number as the new baseline and keeps waiting.
  <name>:<after-seq>:held   a held herdr agent: settles at any state change after <after-seq>,
                            which is the user answering or resuming it in its pane.
  <folder>!<n>              review request <n> of the repository in <folder>, on GitLab or GitHub
                            as its origin remote says: settles when it is merged or closed.
  <folder>@<sha>            the pipeline of the full commit <sha> there: settles when it finishes.

On a settle it prints `settled <name> <status>` and herdr's JSON for an agent, `settled <target>
merged` and `commit <sha>` (the commit it left on its target branch) or `settled <target> closed`
for a review request, and `settled <target> <status>` and `url <url>` for a pipeline, then exits 0.
A change that happened before the watcher started is caught on the first poll. Exits 1 with
`gone <name>` and herdr's error when an agent is gone, or `unreadable <target>` and the forge's
error after three failed reads in a row; 2 on a malformed argument; and 3 with `timeout` when
-TimeoutSeconds runs out (0 waits indefinitely). Forge targets need gh or glab.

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

$settled = @('idle', 'done', 'blocked', 'unknown')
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
    return [pscustomobject]@{ Text = $Text; Kind = $kind; Ref = $pair.Substring(0, $cut); After = $seq }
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

# True when the last outcome line on the session's screen is the pause line.
function Test-Paused([string]$Name, [int]$Count) {
    $screen = & herdr agent read $Name --source recent-unwrapped --lines $Count 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { return $false }
    $last = $null
    foreach ($line in $screen) {
        if ($line -match $outcome) { $last = $Matches[0] }
    }
    return ($last -eq $pause)
}

function Get-AgentSettle($Target, [int]$Count) {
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
