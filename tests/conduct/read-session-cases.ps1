$rsCreated = [long]1796690000000
$rsFolder = 'C:\work\repo-a'
$rsDir = 'C--work-repo-a'
$rsScreen = @('  Wave 2 merged.', '  orchestrate: waiting on executors', '>')
$rsGetCall = 'hc get t5 --json'
$rsReadCall = 'hc read t5 --lines 40'
$rsMerged = "All merged.`n`norchestrate: done - 2 tickets merged"
$rsMergedLines = @('outcome orchestrate: done - 2 tickets merged', 'user-turn-after no', 'message', 'All merged.', '', 'orchestrate: done - 2 tickets merged')

function New-RsTerminal($Status, [bool]$IsReported, [long]$ForegroundPid, [long]$Turn, [long]$Changed) {
    return @{
        address = 't5'; name = 'repo-a'; state = 'live'; argv = @('claude'); cwd = 'C:\Users\u'; pid = 4100
        foreground = @{ pid = $ForegroundPid; name = 'claude'; argv = @('claude'); cwd = $rsFolder }
        reported = $IsReported; status = $Status; status_ms = $Changed; created_ms = $rsCreated; turn = $Turn; labels = @{}
    }
}

function New-RsStatus([string]$State) { return @{ app = 'claude-code'; state = $State } }

function Set-RsFixture($Terminal) {
    Set-Fixture @(
        @{ program = 'hc'; args = @('get', 't5', '--json'); stdout = $Terminal },
        @{ program = 'hc'; args = @('read', 't5', '--lines', '40'); stdout = ($rsScreen -join "`n") }
    )
}

function Assert-RsScreenRead($Run, [string]$Status, [long]$Seq) {
    $expected = @("status $Status", "seq $Seq", 'transcript none', 'outcome orchestrate: waiting on executors', 'user-turn-after unknown', 'screen') + $rsScreen
    Assert-Run $Run 0 $expected @($rsGetCall, $rsReadCall)
}

function Assert-RsTranscriptRead($Run, [long]$Seq, [string]$Path) {
    Assert-Run $Run 0 (@('status done', "seq $Seq", "transcript $Path") + $rsMergedLines) @($rsGetCall)
}

function Test-RsStatus([string]$State, [string]$Expected) {
    Use-Core
    Set-RsFixture (New-RsTerminal (New-RsStatus $State) $true 4100 7 ($rsCreated + 9000))
    Assert-RsScreenRead (Invoke-ConductScript 'read-session.ps1' @('t5')) $Expected 7
}

function Test-RsSilent([bool]$IsReported, [long]$ForegroundPid, [string]$Expected) {
    Use-Core
    Write-Transcript "$rsDir/s1.jsonl" ($rsCreated + 2000) (Get-TurnLines ($rsCreated + 1000) 'Go' 'orchestrate: done') | Out-Null
    Set-RsFixture (New-RsTerminal $null $IsReported $ForegroundPid 3 ($rsCreated + 2000))
    Assert-RsScreenRead (Invoke-ConductScript 'read-session.ps1' @('t5')) $Expected 3
}

function Test-RsGetFails([int]$Code, [string]$Kind) {
    Use-Core
    $answer = "{`"error`":{`"kind`":`"$Kind`",`"message`":`"the core did not answer`"}}"
    Set-Fixture @(
        @{ program = 'hc'; args = @('get', 't5', '--json'); stderr = $answer; 'exit' = $Code },
        @{ program = 'hc'; args = @('read', 't5', '--lines', '40'); stderr = $answer; 'exit' = $Code }
    )
    $expected = @('status unknown', 'seq 0', 'transcript none', 'outcome none', 'user-turn-after unknown', 'screen', $answer)
    Assert-Run (Invoke-ConductScript 'read-session.ps1' @('t5')) 0 $expected @($rsGetCall, $rsReadCall)
}

function New-RsSettled([long]$Turn, [long]$Changed) { return (New-RsTerminal (New-RsStatus 'done') $true 4100 $Turn $Changed) }

Invoke-Case 'read-session, herdr-core: working reads as working, seq from turn' { Test-RsStatus 'working' 'working' }
Invoke-Case 'read-session, herdr-core: blocked reads as blocked, with the screen' { Test-RsStatus 'blocked' 'blocked' }
Invoke-Case 'read-session, herdr-core: idle reads as idle' { Test-RsStatus 'idle' 'idle' }
Invoke-Case 'read-session, herdr-core: done reads as done' { Test-RsStatus 'done' 'done' }
Invoke-Case 'read-session, herdr-core: error reads as done' { Test-RsStatus 'error' 'done' }
Invoke-Case 'read-session, herdr-core: a status word outside the five reads as unknown' { Test-RsStatus 'paused' 'unknown' }
Invoke-Case 'read-session, herdr-core: a shell back at its prompt after a report holds no agent' { Test-RsSilent $true 4100 'no-agent' }
Invoke-Case 'read-session, herdr-core: a silent direct program reads as unknown, never as no agent' { Test-RsSilent $false 4100 'unknown' }
Invoke-Case 'read-session, herdr-core: a silent program under the shell reads as unknown' { Test-RsSilent $true 4200 'unknown' }

Invoke-Case 'read-session, herdr-core: a terminal that does not exist is gone' {
    Use-Core
    $answer = '{"error":{"kind":"not_found","message":"no terminal t5","hint":"see hc ls --all"}}'
    Set-Fixture @(@{ program = 'hc'; args = @('get', 't5', '--json'); stderr = $answer; 'exit' = 3 })
    Assert-Run (Invoke-ConductScript 'read-session.ps1' @('t5')) 1 @('gone t5', $answer) @($rsGetCall)
}

Invoke-Case 'read-session, herdr-core: a finished terminal is gone' {
    Use-Core
    $answer = '{"address":"t5","state":"finished","reason":"exited","exit_code":0,"status":null,"turn":4}'
    Set-Fixture @(@{ program = 'hc'; args = @('get', 't5', '--json'); stdout = $answer })
    Assert-Run (Invoke-ConductScript 'read-session.ps1' @('t5')) 1 @('gone t5', $answer) @($rsGetCall)
}

Invoke-Case 'read-session, herdr-core: any other failed hc get reads as unknown, never gone' { Test-RsGetFails 1 'unavailable' }
Invoke-Case 'read-session, herdr-core: exit 3 of another kind is not not_found, so unknown' { Test-RsGetFails 3 'machine_unknown' }

function Test-RsSingleTranscript {
    Use-Core
    Write-Transcript "$rsDir/s0.jsonl" ($rsCreated - 3600000) (Get-TurnLines ($rsCreated - 7200000) 'Old' 'orchestrate: stopped - old') | Out-Null
    $path = Write-Transcript "$rsDir/s1.jsonl" ($rsCreated + 120000) (Get-TurnLines ($rsCreated + 60000) 'Run the map' $rsMerged)
    Write-Transcript "$rsDir/s1/subagents/agent-a.jsonl" ($rsCreated + 300000) (Get-TurnLines ($rsCreated + 90000) 'Sub task' 'orchestrate: stopped - subagent') | Out-Null
    Set-RsFixture (New-RsSettled 4 ($rsCreated + 121000))
    Assert-RsTranscriptRead (Invoke-ConductScript 'read-session.ps1' @('t5')) 4 $path
}

Invoke-Case 'read-session, herdr-core: the one transcript of the folder, older and subagent files aside' { Test-RsSingleTranscript }

Invoke-Case 'read-session, herdr-core: a drive-letter folder maps to its C-- project directory' {
    $rsFolder = 'C:\work\repo-a'
    $rsDir = 'C--work-repo-a'
    Test-RsSingleTranscript
}

Invoke-Case 'read-session, herdr-core: a /clear and a turn after it is not ambiguous' {
    Use-Core
    Write-Transcript "$rsDir/s1.jsonl" ($rsCreated + 200100) (Get-TurnLines ($rsCreated + 10000) 'Run the map' 'orchestrate: waiting on executors') | Out-Null
    $path = Write-Transcript "$rsDir/s2.jsonl" ($rsCreated + 500000) (Get-TurnLines ($rsCreated + 200000) 'Run the map again' $rsMerged)
    Set-RsFixture (New-RsSettled 6 ($rsCreated + 500500))
    Assert-RsTranscriptRead (Invoke-ConductScript 'read-session.ps1' @('t5')) 6 $path
}

Invoke-Case 'read-session, herdr-core: a /clear just made is not ambiguous' {
    Use-Core
    $cleared = $rsCreated + 200000
    Write-Transcript "$rsDir/s1.jsonl" ($cleared + 100) (Get-TurnLines ($rsCreated + 10000) 'Run the map' 'orchestrate: waiting on executors') | Out-Null
    $record = @{ type = 'user'; message = @{ role = 'user'; content = '<command-name>/clear</command-name>' }; uuid = 'c1'; timestamp = (Get-IsoTime $cleared) }
    $path = Write-Transcript "$rsDir/s2.jsonl" ($cleared + 50) @(ConvertTo-CompactJson $record)
    Set-RsFixture (New-RsTerminal (New-RsStatus 'idle') $true 4100 5 $cleared)
    $expected = @('status idle', 'seq 5', "transcript $path", 'outcome none', 'user-turn-after unknown', 'message')
    Assert-Run (Invoke-ConductScript 'read-session.ps1' @('t5')) 0 $expected @($rsGetCall)
}

Invoke-Case 'read-session, herdr-core: a second session writing during the turn falls back to the screen' {
    Use-Core
    Write-Transcript "$rsDir/s1.jsonl" ($rsCreated + 600000) (Get-TurnLines ($rsCreated + 60000) 'Run the map' 'orchestrate: done - ours') | Out-Null
    Write-Transcript "$rsDir/s2.jsonl" ($rsCreated + 590000) (Get-TurnLines ($rsCreated + 300000) 'Fix a typo' 'orchestrate: done - theirs') | Out-Null
    Set-RsFixture (New-RsSettled 8 ($rsCreated + 600500))
    Assert-RsScreenRead (Invoke-ConductScript 'read-session.ps1' @('t5')) 'done' 8
}

Invoke-Case 'read-session, herdr-core: a session begun after this one settled falls back to the screen' {
    Use-Core
    Write-Transcript "$rsDir/s1.jsonl" ($rsCreated + 120000) (Get-TurnLines ($rsCreated + 60000) 'Run the map' 'orchestrate: done - ours') | Out-Null
    Write-Transcript "$rsDir/s2.jsonl" ($rsCreated + 960000) (Get-TurnLines ($rsCreated + 900000) 'Fix a typo' 'orchestrate: done - theirs') | Out-Null
    Set-RsFixture (New-RsSettled 2 ($rsCreated + 121000))
    Assert-RsScreenRead (Invoke-ConductScript 'read-session.ps1' @('t5')) 'done' 2
}

function Test-RsTui([string]$Layer) {
    $session = '0a8c2a5e-7f7e-4c55-9d1e-2b6f3c1d9e01'
    Use-Tui
    if ($Layer -ne 'alone') { Use-Core 't9' }
    if ($Layer -eq 'multiplexer') { $env:TERM_PROGRAM = 'tmux' }
    $path = Write-Transcript "$rsDir/$session.jsonl" ($rsCreated + 120000) (Get-TurnLines ($rsCreated + 60000) 'Run the map' $rsMerged)
    $agent = @{ agent = 'claude'; agent_status = 'done'; state_change_seq = 9; agent_session = @{ kind = 'id'; value = $session } }
    Set-Fixture @(@{ program = 'herdr'; args = @('agent', 'get', 'repo-a'); stdout = @{ result = @{ agent = $agent } } })
    $expected = @('status done', 'seq 9', "transcript $path") + $rsMergedLines
    Assert-Run (Invoke-ConductScript 'read-session.ps1' @('repo-a')) 0 $expected @('herdr agent get repo-a')
}

Invoke-Case 'read-session, herdr TUI: a settled session reads as before' { Test-RsTui 'alone' }
Invoke-Case 'read-session, herdr TUI: the TUI wins inside a herdr-core terminal' { Test-RsTui 'nested' }
Invoke-Case 'read-session, herdr TUI: a multiplexer inside a TUI pane, inside the app, reads the TUI' { Test-RsTui 'multiplexer' }
