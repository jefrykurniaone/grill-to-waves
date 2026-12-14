[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$scriptsDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'skills/conduct/scripts'
$stubScript = Join-Path $PSScriptRoot 'lib/stub-herdr.js'
$shell = (Get-Process -Id $PID).Path
$isWindowsHost = ($PSVersionTable.PSVersion.Major -lt 6) -or $IsWindows
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$invariant = [Globalization.CultureInfo]::InvariantCulture
$scratchRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('g2w-conduct-' + [guid]::NewGuid().ToString('N'))
$stubPrograms = @('hc', 'herdr', 'herdr-app', 'gh')
$runtimeVariables = @('HERDR_ENV', 'TERM_PROGRAM', 'HERDR_PANE_ID', 'HERDR_SOCKET_PATH', 'HC_TERMINAL_ID',
    'HC_TERMINAL_SOCKET', 'HC_SCOPE', 'CLAUDE_CONFIG_DIR', 'CODEX_HOME', 'TMUX', 'STY', 'ZELLIJ')
$caseVariables = @('HOME', 'USERPROFILE', 'G2W_STUB_LOG', 'G2W_STUB_FIXTURE')
$node = Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $node) {
    Write-Host 'test-conduct-scripts.ps1: node is required to run the stand-ins'
    exit 2
}

$results = @{ passed = 0; failed = 0 }
$caseDir = $null

function New-StubDirectory {
    $dir = Join-Path $scratchRoot 'bin'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    foreach ($program in $stubPrograms) {
        if ($isWindowsHost) {
            $text = "@`"$($node.Source)`" `"$stubScript`" $program %*`r`n@exit /b %ERRORLEVEL%`r`n"
            [System.IO.File]::WriteAllText((Join-Path $dir "$program.cmd"), $text, $utf8NoBom)
            continue
        }
        $path = Join-Path $dir $program
        [System.IO.File]::WriteAllText($path, "#!/bin/sh`nexec '$($node.Source)' '$stubScript' $program `"`$@`"`n", $utf8NoBom)
        & chmod +x $path
    }
    return $dir
}

function Clear-RuntimeVariable {
    foreach ($name in $runtimeVariables) { [System.Environment]::SetEnvironmentVariable($name, $null) }
}

function Invoke-Case([string]$Name, [scriptblock]$Body) {
    $script:caseDir = Join-Path $scratchRoot ('case-' + ($results.passed + $results.failed + 1))
    $homeDir = Join-Path $script:caseDir 'home'
    New-Item -ItemType Directory -Force -Path $homeDir | Out-Null
    $saved = @{}
    foreach ($key in $caseVariables) { $saved[$key] = [System.Environment]::GetEnvironmentVariable($key) }
    $env:HOME = $homeDir
    $env:USERPROFILE = $homeDir
    $env:CLAUDE_CONFIG_DIR = Join-Path $homeDir '.claude'
    $env:G2W_STUB_LOG = Join-Path $script:caseDir 'calls.log'
    $env:G2W_STUB_FIXTURE = Join-Path $script:caseDir 'fixture.json'
    [System.IO.File]::WriteAllText($env:G2W_STUB_LOG, '', $utf8NoBom)
    try {
        & $Body
        $results.passed++
        Write-Host "PASS  $Name"
    } catch {
        $results.failed++
        Write-Host "FAIL  $Name"
        Write-Host (($_.Exception.Message -split "`n" | ForEach-Object { "      $_" }) -join "`n")
    } finally {
        Clear-RuntimeVariable
        foreach ($key in $saved.Keys) { [System.Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    }
}

function Use-Core([string]$Terminal = 't1') { $env:HC_TERMINAL_ID = $Terminal }

function Use-Tui {
    $env:HERDR_ENV = '1'
    $env:TERM_PROGRAM = 'herdr'
}

function ConvertTo-CompactJson($Value) { return (ConvertTo-Json -InputObject $Value -Depth 20 -Compress) }

function Set-Fixture($Calls) {
    [System.IO.File]::WriteAllText($env:G2W_STUB_FIXTURE, (ConvertTo-CompactJson @{ calls = @($Calls) }), $utf8NoBom)
}

function Get-ProjectsDir { return (Join-Path $env:CLAUDE_CONFIG_DIR 'projects') }

function Get-IsoTime([long]$Ms) {
    return [DateTimeOffset]::FromUnixTimeMilliseconds($Ms).UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", $invariant)
}

function Get-TurnLines([long]$At, [string]$Prompt, [string]$Reply) {
    $stamp = Get-IsoTime $At
    $user = @{ type = 'user'; message = @{ role = 'user'; content = $Prompt }; uuid = "u$At"; timestamp = $stamp }
    $content = @(@{ type = 'text'; text = $Reply })
    $assistant = @{ type = 'assistant'; message = @{ id = "m$At"; role = 'assistant'; content = $content }; uuid = "a$At"; timestamp = $stamp }
    return @((ConvertTo-CompactJson $user), (ConvertTo-CompactJson $assistant))
}

function Write-Transcript([string]$Relative, [long]$ModifiedMs, [string[]]$Lines) {
    $path = Join-Path (Get-ProjectsDir) $Relative
    New-Item -ItemType Directory -Force -Path (Split-Path $path -Parent) | Out-Null
    [System.IO.File]::WriteAllText($path, (($Lines -join "`n") + "`n"), $utf8NoBom)
    [System.IO.File]::SetLastWriteTimeUtc($path, [DateTimeOffset]::FromUnixTimeMilliseconds($ModifiedMs).UtcDateTime)
    return [System.IO.Path]::GetFullPath($path)
}

function Invoke-ConductScript([string]$Script, [string[]]$Arguments) {
    $errorFile = Join-Path $script:caseDir 'stderr'
    $preference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $items = @(& $shell -NoProfile -NonInteractive -File (Join-Path $scriptsDir $Script) @Arguments 2>&1)
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $preference
    }
    $output = @($items | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | ForEach-Object { "$_" })
    $errors = @($items | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { $_.Exception.Message })
    [System.IO.File]::WriteAllText($errorFile, ($errors -join "`n"), $utf8NoBom)
    $calls = @([System.IO.File]::ReadAllLines($env:G2W_STUB_LOG))
    return New-Object psobject -Property @{ ExitCode = $code; Output = ($output -join "`n"); Calls = ($calls -join "`n") }
}

function Assert-Same([string]$Expected, [string]$Actual, [string]$What) {
    $wanted = $Expected.TrimEnd("`r", "`n")
    $got = $Actual.TrimEnd("`r", "`n")
    if ($wanted -ceq $got) { return }
    throw "$What differs from what the case expects.`n--- expected`n$wanted`n--- got`n$got"
}

function Assert-Run($Run, [int]$Code, [string[]]$Output, [string[]]$Calls) {
    if ($Run.ExitCode -ne $Code) { throw "exit code $($Run.ExitCode), expected $Code; stdout:`n$($Run.Output)" }
    Assert-Same ($Output -join "`n") $Run.Output 'stdout'
    Assert-Same ($Calls -join "`n") $Run.Calls 'the calls made'
}

Write-Host ("conduct script tests - PowerShell {0} ({1})" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition)
New-Item -ItemType Directory -Force -Path $scratchRoot | Out-Null
$env:PATH = (New-StubDirectory) + [System.IO.Path]::PathSeparator + $env:PATH
Clear-RuntimeVariable
try {
    $caseFiles = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'conduct') -Filter '*-cases.ps1' -File | Sort-Object Name)
    if ($caseFiles.Count -eq 0) { throw "no case file in $(Join-Path $PSScriptRoot 'conduct')" }
    foreach ($file in $caseFiles) { . $file.FullName }
} finally {
    Remove-Item -LiteralPath $scratchRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ("{0} passed, {1} failed" -f $results.passed, $results.failed)
if ($results.failed -gt 0) { exit 1 }
exit 0
