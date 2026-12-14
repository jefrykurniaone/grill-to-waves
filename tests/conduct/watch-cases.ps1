$wcGet = 'hc get t5 --json'
$wcRead = 'hc read t5 --lines 25'
$wcPaused = "  Wave 2 merged.`n  orchestrate: waiting on executors`n> "
$wcDone = "  All merged.`n  orchestrate: done - 2 tickets merged`n> "
$wcFast = @('-IntervalSeconds', '1', '-TimeoutSeconds', '20')
$wcPull = 'gh api --hostname github.com repos/acme/widgets/pulls/7'
$wcHint = 'Tip: gh event listen waits for the pull request. Events carry no details; read the pull request.'

function New-WcTerminal([string]$State, [long]$Turn) {
    return ConvertTo-CompactJson @{
        address = 't5'; name = 'repo-a'; state = 'live'; argv = @('claude'); cwd = '/work/repo-a'; pid = 4100
        foreground = @{ pid = 4100; name = 'claude'; argv = @('claude'); cwd = '/work/repo-a' }
        reported = $true; status = @{ app = 'claude-code'; state = $State }; status_ms = 1796690009000
        created_ms = 1796690000000; turn = $Turn; labels = @{}
    }
}

function Set-WcFixture([string[]]$Gets, [string[]]$Reads = @()) {
    $getReplies = @($Gets | ForEach-Object { @{ stdout = $_ } })
    $readReplies = @($Reads | ForEach-Object { @{ stdout = $_ } }) + @(@{ stdout = '' })
    Set-Fixture @(
        @{ program = 'hc'; args = @('get', 't5', '--json'); replies = $getReplies },
        @{ program = 'hc'; args = @('read', 't5', '--lines', '25'); replies = $readReplies }
    )
}

function Invoke-WcWatch([string]$Target, [string[]]$Options = $wcFast) {
    return Invoke-ConductScript 'watch.ps1' ($Options + @('-Targets', $Target))
}

Invoke-Case 'watch, herdr-core: a session at a turn above its seq, idle, settles at once' {
    Use-Core
    $terminal = New-WcTerminal 'idle' 5
    Set-WcFixture @($terminal) @($wcDone)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 idle', $terminal) @($wcGet, $wcRead)
}

Invoke-Case 'watch, herdr-core: error settles as done' {
    Use-Core
    $terminal = New-WcTerminal 'error' 5
    Set-WcFixture @($terminal) @($wcDone)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 done', $terminal) @($wcGet, $wcRead)
}

Invoke-Case 'watch, herdr-core: a working session at a higher turn does not settle' {
    Use-Core
    $blocked = New-WcTerminal 'blocked' 6
    Set-WcFixture @((New-WcTerminal 'working' 6), (New-WcTerminal 'working' 6), $blocked)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 blocked', $blocked) @($wcGet, $wcGet, $wcGet)
}

Invoke-Case 'watch, herdr-core: a turn not above the seq does not settle' {
    Use-Core
    $settled = New-WcTerminal 'done' 5
    Set-WcFixture @((New-WcTerminal 'done' 4), $settled) @($wcDone)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 done', $settled) @($wcGet, $wcGet, $wcRead)
}

Invoke-Case 'watch, herdr-core: a session that never settles times out with exit 3' {
    Use-Core
    Set-WcFixture @((New-WcTerminal 'working' 6))
    $run = Invoke-WcWatch 't5:4' @('-IntervalSeconds', '1', '-TimeoutSeconds', '1')
    if ($run.ExitCode -ne 3) { throw "exit code $($run.ExitCode), expected 3; stdout:`n$($run.Output)" }
    Assert-Same 'timeout' $run.Output 'stdout'
}

Invoke-Case 'watch, herdr-core: a held target settles on a status change, not on its first poll' {
    Use-Core
    $changed = New-WcTerminal 'working' 4
    Set-WcFixture @((New-WcTerminal 'idle' 4), (New-WcTerminal 'idle' 4), $changed)
    Assert-Run (Invoke-WcWatch 't5:4:held') 0 @('settled t5 working', $changed) @($wcGet, $wcGet, $wcGet)
}

Invoke-Case 'watch, herdr-core: a held target settles on a turn change' {
    Use-Core
    $changed = New-WcTerminal 'idle' 5
    Set-WcFixture @((New-WcTerminal 'idle' 4), $changed)
    Assert-Run (Invoke-WcWatch 't5:4:held') 0 @('settled t5 idle', $changed) @($wcGet, $wcGet)
}

Invoke-Case 'watch, herdr-core: a held target whose turn is already above its seq settles at once' {
    Use-Core
    $settled = New-WcTerminal 'idle' 5
    Set-WcFixture @($settled)
    Assert-Run (Invoke-WcWatch 't5:4:held') 0 @('settled t5 idle', $settled) @($wcGet)
}

Invoke-Case 'watch, herdr-core: a target first polled blocked settles when the dialog is answered without a turn' {
    Use-Core
    $answered = New-WcTerminal 'idle' 4
    Set-WcFixture @((New-WcTerminal 'blocked' 4), (New-WcTerminal 'blocked' 4), $answered)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 idle', $answered) @($wcGet, $wcGet, $wcGet)
}

Invoke-Case 'watch, herdr-core: a target first polled blocked does not settle on working' {
    Use-Core
    $settled = New-WcTerminal 'done' 5
    Set-WcFixture @((New-WcTerminal 'blocked' 4), (New-WcTerminal 'working' 4), $settled) @($wcDone)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 done', $settled) @($wcGet, $wcGet, $wcGet, $wcRead)
}

Invoke-Case 'watch, herdr-core: a terminal that does not exist is gone' {
    Use-Core
    $answer = '{"error":{"kind":"not_found","message":"no terminal t5","hint":"see hc ls --all"}}'
    Set-Fixture @(@{ program = 'hc'; args = @('get', 't5', '--json'); stderr = $answer; 'exit' = 3 })
    Assert-Run (Invoke-WcWatch 't5:4') 1 @('gone t5', $answer) @($wcGet)
}

Invoke-Case 'watch, herdr-core: a finished terminal is gone' {
    Use-Core
    $terminal = '{"address":"t5","state":"finished","reason":"exited","exit_code":0,"status":null,"turn":9}'
    Set-WcFixture @($terminal)
    Assert-Run (Invoke-WcWatch 't5:4:held') 1 @('gone t5', $terminal) @($wcGet)
}

Invoke-Case 'watch, herdr-core: a failed hc get is no reading, never gone, and polling goes on' {
    Use-Core
    $blocked = New-WcTerminal 'blocked' 5
    $unavailable = '{"error":{"kind":"unavailable","message":"the core did not answer"}}'
    $unknown = '{"error":{"kind":"machine_unknown","message":"no such machine"}}'
    Set-Fixture @(
        @{ program = 'hc'; args = @('get', 't5', '--json'); replies = @(
                @{ stderr = $unavailable; 'exit' = 1 }, @{ stderr = $unknown; 'exit' = 3 }, @{ stdout = $blocked }) }
    )
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 blocked', $blocked) @($wcGet, $wcGet, $wcGet)
}

Invoke-Case 'watch, herdr-core: what hc get writes to stderr beside a good answer is not parsed' {
    Use-Core
    $settled = New-WcTerminal 'idle' 5
    Set-Fixture @(
        @{ program = 'hc'; args = @('get', 't5', '--json'); stdout = $settled; stderr = $wcHint },
        @{ program = 'hc'; args = @('read', 't5', '--lines', '25'); stdout = $wcDone }
    )
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 idle', $settled) @($wcGet, $wcRead)
}

Invoke-Case 'watch, herdr-core: the pause line is waited through, and the turn becomes the baseline' {
    Use-Core
    $settled = New-WcTerminal 'done' 7
    Set-WcFixture @((New-WcTerminal 'idle' 5), (New-WcTerminal 'idle' 5), (New-WcTerminal 'done' 6), $settled) @($wcPaused, $wcPaused, $wcDone)
    $calls = @($wcGet, $wcRead, $wcGet, $wcGet, $wcRead, $wcGet, $wcRead)
    Assert-Run (Invoke-WcWatch 't5:4') 0 @('settled t5 done', $settled) $calls
}

function Test-WcTui([bool]$IsNested) {
    $agent = '{"result":{"agent":{"agent":"claude","agent_status":"done","state_change_seq":9}}}'
    Use-Tui
    if ($IsNested) { Use-Core 't9' }
    Set-Fixture @(
        @{ program = 'herdr'; args = @('agent', 'get', 'repo-a'); stdout = $agent },
        @{ program = 'herdr'; argsPrefix = @('agent', 'read', 'repo-a'); stdout = $wcDone }
    )
    $calls = @('herdr agent get repo-a', 'herdr agent read repo-a --source recent-unwrapped --lines 25')
    Assert-Run (Invoke-WcWatch 'repo-a:8') 0 @('settled repo-a done', $agent) $calls
}

Invoke-Case 'watch, herdr TUI: a session past its seq settles as before' { Test-WcTui $false }
Invoke-Case 'watch, herdr TUI: the TUI wins inside a herdr-core terminal' { Test-WcTui $true }

function New-WcRepo {
    $repo = Join-Path $script:caseDir 'repo'
    & git init -q $repo | Out-Null
    & git -C $repo remote add origin https://github.com/acme/widgets.git | Out-Null
    return "$repo!7"
}

function Set-WcPullFixture($Replies) {
    Set-Fixture @(@{ program = 'gh'; args = @('api', '--hostname', 'github.com', 'repos/acme/widgets/pulls/7'); replies = @($Replies) })
}

Invoke-Case 'watch, GitHub: a hint gh api writes to stderr beside a good answer is not parsed' {
    $target = New-WcRepo
    Set-WcPullFixture @(
        @{ stdout = '{"state":"open","merged":false}'; stderr = $wcHint },
        @{ stdout = '{"state":"closed","merged":true,"merge_commit_sha":"abc123"}'; stderr = $wcHint }
    )
    Assert-Run (Invoke-WcWatch $target) 0 @("settled $target merged", 'commit abc123') @($wcPull, $wcPull)
}

Invoke-Case "watch, GitHub: a failed gh api read three times is unreadable, with gh's error" {
    $target = New-WcRepo
    Set-WcPullFixture @(@{ stdout = '{"message":"Not Found","status":"404"}'; stderr = 'gh: Not Found (HTTP 404)'; 'exit' = 1 })
    $expected = @("unreadable $target", '{"message":"Not Found","status":"404"}', 'gh: Not Found (HTTP 404)')
    Assert-Run (Invoke-WcWatch $target) 1 $expected @($wcPull, $wcPull, $wcPull)
}
