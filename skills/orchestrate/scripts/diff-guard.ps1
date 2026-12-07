<#
.SYNOPSIS
Check a working copy's changes for the standards a script can settle: no new comment in code, and no
code file grown past a line cap.

.DESCRIPTION
Read-only. The diff runs from the merge-base of <base> and HEAD to the working tree, in one
`git diff` pass, so committed, staged, unstaged and untracked changes all count. Code files are Go,
TS/JS, Java, C-family, C#, Kotlin, Swift, Rust, Scala, Dart, PHP, CSS (`//`, `/* */`, ` * `), SQL
(`--`, `/* */`) and shell, Python, Ruby (`#`); YAML, JSON and Markdown are not code.

-NoComments fails each added line of a code file that is a comment (rule `comment`) or carries one
after its code (`trailing-comment`), unless the comment is a tool directive (//go:, //nolint,
eslint-disable, @ts-expect-error, @jest-environment, NOSONAR, -- name:, -- +goose, #!,
# shellcheck, # noqa and the like) or a bare marker such as `/**` or `*/`. It also reports, without
failing, each comment a hunk shows as context beside a changed line (`touched-comment`), for the
caller to judge.
-MaxLines <n> fails a code file that ends over <n> lines when the diff adds it or grows it
(`max-lines`); a file already over <n> that the diff shrank or left the same length passes.
Generated files pass both: a `Code generated ... DO NOT EDIT` or `@generated` header in their first
20 lines, or a generated path (*.gen.go, *_gen.go, *.pb.go, zz_generated*, apigen/, lock files).

Prints one `path:line: <rule>: <text>` per finding, then a summary line. Exits 0 when nothing fails,
1 on a failing finding, and 2 on a usage error or a git error such as an unknown base.

Runs under Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
powershell -NoProfile -File scripts/diff-guard.ps1 feat/billing-export -NoComments -MaxLines 300
#>
param(
    [string]$Base = '',
    [switch]$NoComments,
    [string]$MaxLines = ''
)

$extC = '\.(go|ts|tsx|js|jsx|mjs|cjs|mts|cts|java|kt|kts|swift|rs|c|h|cc|cpp|cxx|hpp|hh|hxx|cs|scala|dart|groovy|php|vue|svelte|css|scss|sass|less)$'
$extSql = '\.sql$'
$extHash = '\.(sh|bash|zsh|py|rb)$'
$genPath = '(^|/)(zz_generated[^/]*|[^/]*\.gen\.go|[^/]*_gen\.go|[^/]*\.pb(\.gw)?\.go|[^/]*\.lock|package-lock\.json|pnpm-lock\.yaml|go\.sum)$|(^|/)(apigen|__generated__)/'
$genHeader = 'Code generated .* DO NOT EDIT|@generated'
$directiveLead = '^(//go:[a-z]|//line |//export |// ?\+build|// ?nolint|// ?#nosec|/// ?<reference|-- name: |-- \+goose|-- \+migrate|#!|# ?shellcheck |# ?noqa|# ?type: |# ?nosec|# ?pylint: |# ?fmt: |# ?pragma: |# ?-\*-|# ?rubocop:|# ?frozen_string_literal:)'
$directiveTool = '^(//|/\*+|\*|--|#)[ \t]*(eslint-disable|eslint-enable|eslint-env|global |@ts-expect-error|@ts-ignore|@ts-nocheck|@ts-check|NOSONAR|prettier-ignore|istanbul ignore|c8 ignore|v8 ignore|biome-ignore|webpack[A-Z][A-Za-z]*:|@vite-ignore|@jsx|@jest-environment|@vitest-environment|#nosec)'
$bareMarker = '^[-/*# \t]*$'
$commentStart = @{ c = '^(//|/\*|\*([ \t/]|$))'; sql = '^(--|/\*)'; hash = '^#' }
$quotes = @{ c = "`"'``"; sql = "`"'``"; hash = "`"'" }
$tab = "`t"

function Stop-Usage {
    [Console]::Error.WriteLine('usage: diff-guard.ps1 <base> [-NoComments] [-MaxLines <n>]')
    exit 2
}

function Stop-Git([string]$Message) {
    [Console]::Error.WriteLine("diff-guard.ps1: $Message")
    exit 2
}

if ($args.Count -gt 0 -or -not $Base -or $Base.StartsWith('-')) { Stop-Usage }
if ($MaxLines -and $MaxLines -notmatch '^[1-9][0-9]*$') { Stop-Usage }
$cap = 0
if ($MaxLines) { $cap = [int]$MaxLines }
if (-not $NoComments -and $cap -eq 0) { Stop-Usage }

$top = (& git rev-parse --show-toplevel 2>&1 | ForEach-Object { "$_" }) -join ' '
if ($LASTEXITCODE -ne 0) { Stop-Git "not inside a git working copy: $top" }
Set-Location -LiteralPath $top
& git rev-parse --verify --quiet "$Base^{commit}" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-Git "'$Base' is not a commit in this repository" }
$mergeBase = (& git merge-base $Base HEAD 2>&1 | ForEach-Object { "$_" }) -join ' '
if ($LASTEXITCODE -ne 0) { Stop-Git "no merge-base of '$Base' and HEAD: $mergeBase" }
$untracked = @(& git -c core.quotePath=false ls-files --others --exclude-standard 2>&1 | ForEach-Object { "$_" })
if ($LASTEXITCODE -ne 0) { Stop-Git "git ls-files failed: $($untracked -join ' ')" }
$diff = @(& git -c core.quotePath=false diff --no-color --no-ext-diff --no-textconv --find-renames `
        --unified=3 --src-prefix=a/ --dst-prefix=b/ $mergeBase -- 2>&1 | ForEach-Object { "$_" })
if ($LASTEXITCODE -ne 0) { Stop-Git 'git diff failed' }

$st = @{
    Fails = 0; Reviews = 0; Checked = 0
    Path = ''; Fam = ''; Body = @(); IsNew = $false; InHunk = $false; InBlock = $false
    BlockDirective = $false; Added = 0; Removed = 0; NewLine = 0; Kind = ''; Text = ''
}

function Get-Family([string]$Path) {
    if ($Path -cmatch $genPath) { return '' }
    if ($Path -cmatch $extC) { return 'c' }
    if ($Path -cmatch $extSql) { return 'sql' }
    if ($Path -cmatch $extHash) { return 'hash' }
    return ''
}

function Test-Directive([string]$Text) {
    return ($Text -cmatch $directiveLead) -or ($Text -cmatch $directiveTool)
}

function Test-Marker([string]$Text, [int]$I, [string]$Fam) {
    $two = if ($I + 1 -lt $Text.Length) { $Text.Substring($I, 2) } else { $Text.Substring($I, 1) }
    $prev = $Text[$I - 1]
    if ($Fam -eq 'hash') { return $Text[$I] -eq '#' -and (" $tab;").IndexOf($prev) -ge 0 }
    if ($two -eq '/*') { return (" $tab;,(){}[").IndexOf($prev) -ge 0 }
    if ($Fam -eq 'c' -and $two -eq '//') { return (" $tab;,){}").IndexOf($prev) -ge 0 }
    if ($Fam -eq 'sql' -and $two -eq '--') { return (" $tab;,()").IndexOf($prev) -ge 0 }
    return $false
}

function Find-Trailing([string]$Text, [string]$Fam) {
    $open = $quotes[$Fam]
    $q = [char]0
    for ($i = 1; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        if ($q -ne [char]0 -and $ch -eq '\') { $i++; continue }
        if ($q -ne [char]0) {
            if ($ch -eq $q) { $q = [char]0 }
            continue
        }
        if ($open.IndexOf($ch) -ge 0) { $q = $ch; continue }
        if (Test-Marker $Text $i $Fam) { return $i }
    }
    return -1
}

function Open-Block([string]$Text) {
    if (-not $Text.StartsWith('/*') -or $Text.IndexOf('*/', 2) -ge 0) { return }
    $st.InBlock = $true
    $st.BlockDirective = Test-Directive $Text
}

function Set-Kind([string]$Line) {
    $st.Kind = ''
    $t = $Line.TrimStart(' ', "`t")
    $st.Text = $t
    if ($st.InBlock) {
        if ($t.Contains('*/')) { $st.InBlock = $false }
        if (-not $st.BlockDirective) { $st.Kind = 'comment' }
    }
    elseif ($t -eq '') {
        return
    }
    elseif ($t -cmatch $commentStart[$st.Fam]) {
        $st.Kind = 'comment'
        if ($st.Fam -ne 'hash') { Open-Block $t }
    }
    else {
        $i = Find-Trailing $t $st.Fam
        if ($i -lt 0) { return }
        $st.Text = $t.Substring($i)
        $st.Kind = 'trailing-comment'
        if ($st.Fam -ne 'hash') { Open-Block $st.Text }
    }
    if ((Test-Directive $st.Text) -or ($st.Text -cmatch $bareMarker)) { $st.Kind = '' }
}

function Write-Finding([string]$Path, [int]$Line, [string]$Rule, [string]$Text, [bool]$IsFailing) {
    Write-Output ('{0}:{1}: {2}: {3}' -f $Path, $Line, $Rule, $Text)
    if ($IsFailing) { $st.Fails++ } else { $st.Reviews++ }
}

function Read-Line([string]$Line, [bool]$IsAdded, [int]$Number) {
    if (-not $NoComments) { return }
    Set-Kind $Line
    if ($st.Kind -eq '') { return }
    if ($IsAdded) { Write-Finding $st.Path $Number $st.Kind $st.Text $true }
    else { Write-Finding $st.Path $Number 'touched-comment' $st.Text $false }
}

function Test-Length([string]$Path, [int]$Lines, [int]$Grown, [bool]$IsNewFile) {
    if ($cap -eq 0 -or $Lines -le $cap) { return }
    if (-not $IsNewFile -and $Grown -le 0) { return }
    if ($IsNewFile) { Write-Finding $Path $Lines 'max-lines' "$Lines lines, over $cap; a new file" $true }
    else { Write-Finding $Path $Lines 'max-lines' "$Lines lines, over $cap; grew by $Grown" $true }
}

function Start-File([string]$Path) {
    $st.Path = $Path
    $st.Fam = Get-Family $Path
    if ($st.Fam -eq '') { return }
    $full = Join-Path $top $Path
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $st.Fam = ''; return }
    $st.Body = @([System.IO.File]::ReadAllLines($full))
    $head = @($st.Body | Select-Object -First 20)
    if (@($head | Where-Object { $_ -cmatch $genHeader }).Count -gt 0) { $st.Fam = ''; return }
    $st.Checked++
}

function Complete-File {
    if ($st.Fam -ne '') { Test-Length $st.Path $st.Body.Count ($st.Added - $st.Removed) $st.IsNew }
    $st.Fam = ''; $st.Path = ''; $st.InHunk = $false; $st.InBlock = $false
    $st.Added = 0; $st.Removed = 0; $st.IsNew = $false
}

function Read-Untracked([string]$Path) {
    Start-File $Path
    if ($st.Fam -eq '') { return }
    for ($i = 0; $i -lt $st.Body.Count; $i++) { Read-Line $st.Body[$i] $true ($i + 1) }
    Test-Length $Path $st.Body.Count $st.Body.Count $true
    Complete-File
}

function Read-DiffLine([string]$Line) {
    if ($Line.StartsWith('diff --git ')) { Complete-File; return }
    if (-not $st.InHunk -and $Line.StartsWith('new file mode')) { $st.IsNew = $true; return }
    if (-not $st.InHunk -and $Line.StartsWith('+++ ')) {
        $p = $Line.Substring(4).TrimEnd("`t")
        if ($p -ne '/dev/null') { Start-File $p.Substring(2) }
        return
    }
    if ($Line.StartsWith('@@ ')) {
        $st.InHunk = $true
        $st.InBlock = $false
        $st.NewLine = [int]([regex]::Match($Line, '\+([0-9]+)').Groups[1].Value)
        return
    }
    if (-not $st.InHunk -or $st.Fam -eq '') { return }
    $text = $Line.TrimEnd("`r")
    if ($text.StartsWith('+')) { $st.Added++; Read-Line $text.Substring(1) $true $st.NewLine; $st.NewLine++ }
    elseif ($text.StartsWith('-')) { $st.Removed++ }
    elseif ($text.StartsWith(' ')) { Read-Line $text.Substring(1) $false $st.NewLine; $st.NewLine++ }
}

foreach ($path in $untracked) {
    if ($path) { Read-Untracked $path }
}
foreach ($line in $diff) { Read-DiffLine $line }
Complete-File

$short = $mergeBase.Substring(0, [Math]::Min(12, $mergeBase.Length))
Write-Output ('diff-guard: {0} failing, {1} to review, {2} code files changed since {3} (merge-base of {4} and HEAD)' -f $st.Fails, $st.Reviews, $st.Checked, $short, $Base)
if ($st.Fails -gt 0) { exit 1 }
exit 0
