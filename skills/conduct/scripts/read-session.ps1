<#
.SYNOPSIS
Print what a conductor needs from one herdr agent session, in one call.

.DESCRIPTION
Read-only. It prints, one per line:
  status <agent_status>            from `herdr agent get`
  seq <state_change_seq>           the number a watcher starts from
  transcript <path>|none           the session's transcript, from herdr's agent_session: Claude Code's
                                   under ~/.claude/projects/, Codex's under ~/.codex/sessions/
  outcome <line>|none              the last message's last line where it is an /orchestrate outcome line
  user-turn-after yes|no|unknown   whether the user typed a prompt, or answered the question dialog,
                                   after the last message
  message                          then the last assistant message, verbatim, with any question
                                   dialog's questions and options
and, when the session is blocked or unknown, or has no transcript, `screen` and its last lines.
Exits 1 with `gone <name>` and herdr's error when the agent is gone, 2 on a malformed argument.

Runs under Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
powershell -NoProfile -File scripts/read-session.ps1 billing-service
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Name,
    [int]$Lines = 40
)

$outcomePattern = '^\s*orchestrate: (done|stopped|waiting on executors)'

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
        while ($this.End -gt 0 -or $this.Position -gt 0) {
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
        $number = 0
        while ($null -ne ($line = $reader.Next())) {
            $number++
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

function Read-Screen([string]$Agent, [int]$Count) {
    return (& herdr agent read $Agent --source recent-unwrapped --lines $Count 2>&1 | ForEach-Object { "$_" })
}

$text = (& herdr agent get $Name 2>&1 | ForEach-Object { "$_" }) -join "`n"
if ($LASTEXITCODE -ne 0) {
    Write-Output "gone $Name"
    Write-Output $text
    exit 1
}
$agent = ($text | ConvertFrom-Json).result.agent
$transcript = Get-Transcript $agent
$kind = if ($agent.agent -eq 'codex') { 'codex' } else { 'claude' }

Write-Output "status $($agent.agent_status)"
Write-Output "seq $($agent.state_change_seq)"
Write-Output "transcript $(if ($transcript) { $transcript } else { 'none' })"
if ($transcript) {
    $state = Find-LastMessage $transcript $kind
    $message = Get-Message $state
    $last = @($message -split "`n" | Where-Object { $_ -match '\S' }) | Select-Object -Last 1
    Write-Output "outcome $(if ($last -match $outcomePattern) { $last.TrimStart() } else { 'none' })"
    Write-Output "user-turn-after $(Get-Answered $state)"
    Write-Output 'message'
    Write-Output $message
    if (@('blocked', 'unknown') -notcontains $agent.agent_status) { exit 0 }
    $screen = Read-Screen $Name $Lines
} else {
    $screen = Read-Screen $Name $Lines
    $found = @($screen | Select-String -Pattern 'orchestrate: (done|stopped|waiting on executors).*' | ForEach-Object { $_.Matches[0].Value })
    Write-Output "outcome $(if ($found.Count) { $found[-1] } else { 'none' })"
    Write-Output 'user-turn-after unknown'
}
Write-Output 'screen'
Write-Output $screen
