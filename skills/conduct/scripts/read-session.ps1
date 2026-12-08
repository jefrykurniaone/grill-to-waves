<#
.SYNOPSIS
Print what a conductor needs from one agent session, in one call, under either herdr runtime.

.DESCRIPTION
Read-only. The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one
included), herdr-core (the herdr app) where HC_TERMINAL_ID is set outside a TUI pane, and the TUI
otherwise. Under both it prints, one per line:
  status <state>                   the TUI: `herdr agent get`'s agent_status. herdr-core: from
                                   `hc get <name> --json`, its status as is for working, blocked,
                                   idle and done; error as done; no-agent where no status is
                                   reported now, one was before (reported: true) and the foreground
                                   pid is the terminal's pid (its shell is back); unknown otherwise,
                                   and wherever `hc get` fails other than not_found (seq 0)
  seq <n>                          the number a watcher starts from: state_change_seq, or turn
  transcript <path>|none           the session's transcript: the TUI's from herdr's agent_session,
                                   Claude Code's under ~/.claude/projects/, Codex's under
                                   ~/.codex/sessions/; herdr-core's by the rule below
  outcome <line>|none              the last message's last line where it is an /orchestrate outcome line
  user-turn-after yes|no|unknown   whether the user typed a prompt, or answered the question dialog,
                                   after the last message
  message                          then the last assistant message, verbatim, with any question
                                   dialog's questions and options
and, when the session is blocked or unknown, or has no transcript, `screen` and its last lines:
`herdr agent read`, or `hc read <name> --lines <n>`. A screen is plain text, so Claude Code's prompt
suggestion, the dim ghost text on its empty input line, reads there as typed: the input line is
never evidence that the user typed anything.
Exits 1 with `gone <name>` and herdr's error when the agent is gone, or with herdr-core's answer when
the terminal does not exist (exit 3, kind not_found) or has finished; 2 on a malformed argument.

herdr-core's transcript is Claude Code's, read only where a status is reported. The folder is the
foreground's cwd, or the launch cwd without one. Its project directory is <config>/projects/<dir>,
<dir> being the folder with every character but A-Z, a-z and 0-9 turned to `-`: checked against
~/.claude/projects on Linux on 2026-12-08 (/home/u/.claude is -home-u--claude). On Windows the
drive-letter path C:\Users\u\x is C--Users-u-x, the form anthropics/claude-code issue 85798 shows
(~/.claude/projects/C--Users-<user>-Prosculpt/<session-id>.jsonl). The files counted are its
top-level *.jsonl, never a subagent's in a subdirectory, modified at or after created_ms. The newest,
the one begun last by its first record's timestamp (its mtime without one), is the transcript
unless it is ambiguous, which prints none and the screen instead:
  - it began over 5 s after status_ms: another session began it after this one last changed state;
  - another counted file was modified more than 5 s after it began: two conversations ran at once,
    such as a second live session writing during this session's latest turn.
A /clear is never ambiguous: it moves the status, done to idle, as it begins the new file, and the
old file's last write lands within a second after the new file's first (0.1 s measured on Linux).

Runs under Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
powershell -NoProfile -File scripts/read-session.ps1 billing-service
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Name,
    [int]$Lines = 40
)

$outcomePattern = '^\s*orchestrate: (done|stopped|waiting on executors)'
$isCore = [bool]$env:HC_TERMINAL_ID -and $env:HERDR_ENV -ne '1'
$hcNotFound = 3
$coreToleranceMs = 5000
$reportedStates = @('working', 'blocked', 'idle', 'done')

class ReverseLineReader {
    hidden [System.IO.FileStream]$Stream
    hidden [long]$Position
    hidden [byte[]]$Buffer = [byte[]]::new(0)
    hidden [int]$End = 0

    ReverseLineReader([string]$Path) {
        $this.Stream = [System.IO.File]::OpenRead($Path)
        $this.Position = $this.Stream.Length
    }

    [string] Next() {
        while ($this.HasLine()) {
            $newline = if ($this.End -gt 0) { [Array]::LastIndexOf($this.Buffer, [byte]10, $this.End - 1) } else { -1 }
            if ($newline -lt 0 -and $this.Position -gt 0) {
                $this.Fill()
                continue
            }
            $line = [Text.Encoding]::UTF8.GetString($this.Buffer, $newline + 1, $this.End - $newline - 1)
            $this.End = [Math]::Max($newline, 0)
            return $line
        }
        return $null
    }

    hidden [void] Fill() {
        $size = [int][Math]::Min(1MB, $this.Position)
        $this.Position -= $size
        $next = [byte[]]::new($size + $this.End)
        $this.Stream.Position = $this.Position
        $read = 0
        while ($read -lt $size) { $read += $this.Stream.Read($next, $read, $size - $read) }
        [Array]::Copy($this.Buffer, 0, $next, $size, $this.End)
        $this.Buffer = $next
        $this.End = $next.Length
    }

    [bool] HasLine() { return $this.End -gt 0 -or $this.Position -gt 0 }
    [void] Close() { $this.Stream.Dispose() }
}

function Get-ContentBlock($Record) {
    $content = $Record.message.content
    if ($content -is [string]) { return @([pscustomobject]@{ type = 'text'; text = $content }) }
    return @($content | Where-Object { $_ })
}

function Test-Human($Record, $Blocks) {
    if ($Record.origin) { return $Record.origin.kind -eq 'human' }
    if ($Record.isMeta -eq $true -or $Record.isCompactSummary -eq $true) { return $false }
    $text = @($Blocks | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text }) | Select-Object -First 1
    return ($null -ne $text -and $text -notmatch '^(<|\[Request interrupted)')
}

function ConvertFrom-ClaudeRecord($Record) {
    if (@('user', 'assistant') -notcontains $Record.type -or $Record.isSidechain -eq $true) { return $null }
    $blocks = Get-ContentBlock $Record
    if ($Record.type -eq 'assistant') {
        $id = if ($Record.message.id) { $Record.message.id } else { $Record.uuid }
        return @{
            Role = 'assistant'; Id = $id
            Texts = @($blocks | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text })
            Asks = @($blocks | Where-Object { $_.type -eq 'tool_use' -and $_.name -eq 'AskUserQuestion' })
        }
    }
    return @{
        Role = 'user'; Human = (Test-Human $Record $blocks)
        Answers = @($blocks | Where-Object { $_.type -eq 'tool_result' } | ForEach-Object { $_.tool_use_id })
    }
}

function ConvertFrom-CodexRecord($Record, [int]$Number) {
    if ($Record.type -ne 'event_msg') { return $null }
    switch ($Record.payload.type) {
        'user_message' { return @{ Role = 'user'; Human = $true; Answers = @() } }
        'agent_message' { return @{ Role = 'assistant'; Id = $Number; Texts = @($Record.payload.message); Asks = @() } }
    }
    return $null
}

function ConvertTo-Entry([string]$Line, [string]$Kind, [int]$Number) {
    try {
        $record = $Line | ConvertFrom-Json
    } catch {
        if ($Line -match '"type":"user"' -and $Line -match '"kind":"human"') { return @{ Role = 'user'; Human = $true; Answers = @() } }
        return $null
    }
    if ($Kind -eq 'codex') { return ConvertFrom-CodexRecord $record $Number }
    return ConvertFrom-ClaudeRecord $record
}

function Find-LastMessage([string]$Path, [string]$Kind) {
    $state = @{ Found = $false; Human = $false; Answers = @(); Texts = @(); Asks = @(); Id = $null }
    $reader = [ReverseLineReader]::new($Path)
    try {
        for ($number = 1; $reader.HasLine(); $number++) {
            $line = $reader.Next()
            if (-not $line.Trim()) { continue }
            $entry = ConvertTo-Entry $line $Kind $number
            if ($null -eq $entry) { continue }
            if ($state.Found) {
                if ($entry.Role -ne 'assistant' -or $entry.Id -ne $state.Id) { break }
                $state.Texts = @($entry.Texts) + $state.Texts
                $state.Asks = @($entry.Asks) + $state.Asks
            } elseif ($entry.Role -eq 'assistant' -and ($entry.Texts.Count -gt 0 -or $entry.Asks.Count -gt 0)) {
                $state.Found = $true; $state.Id = $entry.Id; $state.Texts = $entry.Texts; $state.Asks = $entry.Asks
            } elseif ($entry.Role -eq 'user') {
                $state.Human = $state.Human -or $entry.Human
                $state.Answers += $entry.Answers
            }
        }
    } finally {
        $reader.Close()
    }
    return $state
}

function Get-Answered($State) {
    if (-not $State.Found) { return 'unknown' }
    $answeredAsk = @($State.Asks | Where-Object { $State.Answers -contains $_.id }).Count -gt 0
    if ($State.Human -or $answeredAsk) { return 'yes' }
    return 'no'
}

function Get-Message($State) {
    $asked = @(foreach ($ask in $State.Asks) {
            foreach ($question in @($ask.input.questions)) {
                $question.question
                foreach ($option in @($question.options)) { "- $($option.label)" }
            }
        }) -join "`n"
    return (@(($State.Texts -join "`n`n"), $asked) | Where-Object { $_ }) -join "`n`n"
}

function Get-Transcript($Agent) {
    $session = $Agent.agent_session
    if (-not $session -or -not $session.value) { return $null }
    if ($session.kind -eq 'path') { return (Get-Item -LiteralPath $session.value -ErrorAction SilentlyContinue).FullName }
    $root = if ($Agent.agent -eq 'codex') {
        if ($env:CODEX_HOME) { Join-Path $env:CODEX_HOME 'sessions' } else { Join-Path $HOME '.codex/sessions' }
    } else {
        if ($env:CLAUDE_CONFIG_DIR) { Join-Path $env:CLAUDE_CONFIG_DIR 'projects' } else { Join-Path $HOME '.claude/projects' }
    }
    if (-not (Test-Path -LiteralPath $root)) { return $null }
    $file = Get-ChildItem -LiteralPath $root -Recurse -Filter "*$($session.value).jsonl" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($file) { return $file.FullName }
    return $null
}

function Get-UnixMs([datetime]$Time) { return ([DateTimeOffset]$Time.ToUniversalTime()).ToUnixTimeMilliseconds() }

function ConvertFrom-CoreAnswer([string]$Text) { try { return ($Text | ConvertFrom-Json) } catch { return $null } }

function Get-CoreStatus($Terminal) {
    $state = if ($Terminal.status) { $Terminal.status.state } else { $null }
    if ($reportedStates -contains $state) { return $state }
    if ($state -eq 'error') { return 'done' }
    if ($state) { return 'unknown' }
    if ($Terminal.reported -eq $true -and $null -ne $Terminal.pid -and $Terminal.foreground.pid -eq $Terminal.pid) { return 'no-agent' }
    return 'unknown'
}

function Get-TranscriptStart($File) {
    $first = Select-String -LiteralPath $File.FullName -Pattern '"timestamp": *"([^"]+)"' -List | Select-Object -First 1
    $stamp = [DateTimeOffset]::MinValue
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal
    if ($first -and [DateTimeOffset]::TryParse($first.Matches[0].Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$stamp)) { return $stamp.ToUnixTimeMilliseconds() }
    return Get-UnixMs $File.LastWriteTimeUtc
}

function Get-CoreTranscript($Terminal) {
    $folder = if ($Terminal.foreground -and $Terminal.foreground.cwd) { $Terminal.foreground.cwd } else { $Terminal.cwd }
    $config = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
    $dir = [System.IO.Path]::Combine($config, 'projects', ($folder -creplace '[^A-Za-z0-9]', '-'))
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return $null }
    $counted = @(Get-ChildItem -LiteralPath $dir -Filter '*.jsonl' -File -ErrorAction SilentlyContinue |
            Where-Object { (Get-UnixMs $_.LastWriteTimeUtc) -ge [double]$Terminal.created_ms } | ForEach-Object { [pscustomobject]@{ File = $_; Begun = (Get-TranscriptStart $_) } } |
            Sort-Object Begun -Descending)
    if ($counted.Count -eq 0) { return $null }
    $begun = $counted[0].Begun
    if ($begun -gt [double]$Terminal.status_ms + $coreToleranceMs) { return $null }
    if (@($counted | Select-Object -Skip 1 | Where-Object { (Get-UnixMs $_.File.LastWriteTimeUtc) -gt $begun + $coreToleranceMs }).Count -gt 0) { return $null }
    return $counted[0].File.FullName
}

function Read-Screen([string]$Agent, [int]$Count) {
    if ($isCore) { return (& hc read $Agent --lines $Count 2>&1 | ForEach-Object { "$_" }) }
    return (& herdr agent read $Agent --source recent-unwrapped --lines $Count 2>&1 | ForEach-Object { "$_" })
}

if ($isCore) {
    $text = (& hc get $Name --json 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
    $terminal = ConvertFrom-CoreAnswer $text
    if (($code -eq $hcNotFound -and $terminal.error.kind -eq 'not_found') -or ($code -eq 0 -and $terminal.state -eq 'finished')) {
        Write-Output "gone $Name"
        Write-Output $text
        exit 1
    }
    $seq = if ($terminal.turn) { $terminal.turn } else { 0 }
    if ($code -ne 0 -or $terminal.state -ne 'live') { $terminal = $null }
    $status = if ($terminal) { Get-CoreStatus $terminal } else { 'unknown' }
    $transcript = if ($reportedStates -contains $status) { Get-CoreTranscript $terminal } else { $null }
    $kind = 'claude'
} else {
    $text = (& herdr agent get $Name 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) {
        Write-Output "gone $Name"
        Write-Output $text
        exit 1
    }
    $agent = ($text | ConvertFrom-Json).result.agent
    $transcript = Get-Transcript $agent
    $kind = if ($agent.agent -eq 'codex') { 'codex' } else { 'claude' }
    $status = $agent.agent_status
    $seq = $agent.state_change_seq
}

Write-Output "status $status"
Write-Output "seq $seq"
Write-Output "transcript $(if ($transcript) { $transcript } else { 'none' })"
if ($transcript) {
    $state = Find-LastMessage $transcript $kind
    $message = Get-Message $state
    $last = @($message -split "`n" | Where-Object { $_ -match '\S' }) | Select-Object -Last 1
    Write-Output "outcome $(if ($last -match $outcomePattern) { $last.TrimStart() } else { 'none' })"
    Write-Output "user-turn-after $(Get-Answered $state)"
    Write-Output 'message'
    Write-Output $message
    if (@('blocked', 'unknown') -notcontains $status) { exit 0 }
    $screen = Read-Screen $Name $Lines
} else {
    $screen = Read-Screen $Name $Lines
    $found = @($screen | Select-String -Pattern 'orchestrate: (done|stopped|waiting on executors).*' | ForEach-Object { $_.Matches[0].Value })
    Write-Output "outcome $(if ($found.Count) { $found[-1] } else { 'none' })"
    Write-Output 'user-turn-after unknown'
}
Write-Output 'screen'
Write-Output $screen
