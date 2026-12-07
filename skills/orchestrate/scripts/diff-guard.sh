#!/usr/bin/env bash
# Check a working copy's changes for the standards a script can settle: no new comment in code, and
# no code file grown past a line cap.
#
# Read-only. The diff runs from the merge-base of <base> and HEAD to the working tree, in one
# `git diff` pass, so committed, staged, unstaged and untracked changes all count. Code files are
# Go, TS/JS, Java, C-family, C#, Kotlin, Swift, Rust, Scala, Dart, PHP, CSS (`//`, `/* */`,
# ` * `), SQL (`--`, `/* */`) and shell, Python, Ruby (`#`); YAML, JSON and Markdown are not code.
#
# --no-comments fails each added line of a code file that is a comment (rule `comment`) or carries
# one after its code (`trailing-comment`), unless the comment is a tool directive (//go:, //nolint,
# eslint-disable, @ts-expect-error, @jest-environment, NOSONAR, -- name:, -- +goose, #!,
# # shellcheck, # noqa and the like) or a bare marker such as `/**` or `*/`. It also reports,
# without failing, each comment a hunk shows as context beside a changed line (`touched-comment`),
# for the caller to judge.
# --max-lines <n> fails a code file that ends over <n> lines when the diff adds it or grows it
# (`max-lines`); a file already over <n> that the diff shrank or left the same length passes.
# Generated files pass both: a `Code generated ... DO NOT EDIT` or `@generated` header in their first
# 20 lines, or a generated path (*.gen.go, *_gen.go, *.pb.go, zz_generated*, apigen/, lock files).
#
# Prints one `path:line: <rule>: <text>` per finding, then a summary line. Exits 0 when nothing
# fails, 1 on a failing finding, and 2 on a usage error or a git error such as an unknown base.
#
#   ./scripts/diff-guard.sh <base> [--no-comments] [--max-lines <n>]
set -u

usage() {
  echo "usage: diff-guard.sh <base> [--no-comments] [--max-lines <n>]" >&2
  exit 2
}

base=''
no_comments=0
max_lines=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --no-comments)
      no_comments=1
      shift
      ;;
    --max-lines)
      [ "$#" -ge 2 ] || usage
      case "$2" in '' | *[!0-9]* | 0) usage ;; esac
      max_lines="$2"
      shift 2
      ;;
    -*) usage ;;
    *)
      [ -z "$base" ] || usage
      base="$1"
      shift
      ;;
  esac
done
[ -n "$base" ] || usage
[ "$no_comments" = 1 ] || [ "$max_lines" -gt 0 ] || usage

if ! top="$(git rev-parse --show-toplevel 2>&1)"; then
  printf 'diff-guard.sh: not inside a git working copy: %s\n' "$top" >&2
  exit 2
fi
cd "$top" || exit 2
if ! git rev-parse --verify --quiet "$base^{commit}" >/dev/null; then
  printf "diff-guard.sh: '%s' is not a commit in this repository\n" "$base" >&2
  exit 2
fi
if ! merge_base="$(git merge-base "$base" HEAD 2>&1)"; then
  printf "diff-guard.sh: no merge-base of '%s' and HEAD: %s\n" "$base" "$merge_base" >&2
  exit 2
fi
if ! untracked="$(git -c core.quotePath=false ls-files --others --exclude-standard 2>&1)"; then
  printf 'diff-guard.sh: git ls-files failed: %s\n' "$untracked" >&2
  exit 2
fi

{
  printf '%s\n' "$untracked" | sed '/^$/d; s/^/?? /'
  git -c core.quotePath=false diff --no-color --no-ext-diff --no-textconv --find-renames \
    --unified=3 --src-prefix=a/ --dst-prefix=b/ "$merge_base" -- || echo '!! git diff failed'
} | awk -v no_comments="$no_comments" -v max_lines="$max_lines" -v base="$base" \
  -v merge_base="${merge_base:0:12}" '
function family_of(p) {
  if (p ~ gen_path) return ""
  if (p ~ ext_c) return "c"
  if (p ~ ext_sql) return "sql"
  if (p ~ ext_hash) return "hash"
  return ""
}

function read_file(p,    line, rc) {
  file_lines = 0
  is_generated = 0
  while ((rc = (getline line < p)) > 0) {
    sub(/\r$/, "", line)
    body[++file_lines] = line
    if (file_lines <= 20 && (line ~ /Code generated .* DO NOT EDIT/ || line ~ /@generated/)) is_generated = 1
  }
  close(p)
  return rc == 0
}

function is_directive(t) {
  return t ~ directive_lead || t ~ directive_tool
}

function starts_comment(t, fam) {
  if (fam == "c") return t ~ /^(\/\/|\/\*|\*([ \t\/]|$))/
  if (fam == "sql") return t ~ /^(--|\/\*)/
  return t ~ /^#/
}

function marker_at(t, i, fam,    two, prev) {
  two = substr(t, i, 2)
  prev = substr(t, i - 1, 1)
  if (fam == "hash") return substr(t, i, 1) == "#" && prev ~ /[ \t;]/
  if (two == "/*") return prev ~ /[ \t;,(){}[]/
  if (fam == "c" && two == "//") return prev ~ /[ \t;,){}]/
  if (fam == "sql" && two == "--") return prev ~ /[ \t;,()]/
  return 0
}

function trailing_at(t, fam,    i, n, ch, q, quotes) {
  quotes = fam == "hash" ? "\"'\''" : "\"'\''`"
  q = ""
  n = length(t)
  for (i = 2; i <= n; i++) {
    ch = substr(t, i, 1)
    if (q != "" && ch == "\\") { i++; continue }
    if (q != "") { if (ch == q) q = ""; continue }
    if (index(quotes, ch)) { q = ch; continue }
    if (marker_at(t, i, fam)) return i
  }
  return 0
}

function open_block(t) {
  if (substr(t, 1, 2) != "/*" || index(substr(t, 3), "*/")) return
  in_block = 1
  block_directive = is_directive(t)
}

function classify(s, fam,    t, i) {
  kind = ""
  t = s
  sub(/^[ \t]+/, "", t)
  ctext = t
  if (in_block) {
    if (index(t, "*/")) in_block = 0
    if (!block_directive) kind = "comment"
  } else if (t == "") {
    return
  } else if (starts_comment(t, fam)) {
    kind = "comment"
    if (fam != "hash") open_block(t)
  } else {
    i = trailing_at(t, fam)
    if (!i) return
    ctext = substr(t, i)
    kind = "trailing-comment"
    if (fam != "hash") open_block(ctext)
  }
  if (is_directive(ctext) || ctext ~ /^[-\/*# \t]*$/) kind = ""
}

function finding(p, n, rule, text, failing) {
  printf "%s:%d: %s: %s\n", p, n, rule, text
  if (failing) fails++
  else reviews++
}

function take_line(s, is_added, n) {
  if (!no_comments) return
  classify(s, fam)
  if (kind == "") return
  if (is_added) finding(path, n, kind, ctext, 1)
  else finding(path, n, "touched-comment", ctext, 0)
}

function check_length(p, lines, grown, is_new_file) {
  if (!max_lines || lines <= max_lines) return
  if (!is_new_file && grown <= 0) return
  if (is_new_file) finding(p, lines, "max-lines", lines " lines, over " max_lines "; a new file", 1)
  else finding(p, lines, "max-lines", lines " lines, over " max_lines "; grew by " grown, 1)
}

function start_file(p) {
  path = p
  fam = family_of(p)
  if (fam == "") return
  delete body
  if (!read_file(p) || is_generated) { fam = ""; return }
  checked++
}

function finish_file() {
  if (fam != "") check_length(path, file_lines, added - removed, is_new)
  fam = ""
  path = ""
  in_hunk = 0
  in_block = 0
  added = 0
  removed = 0
  is_new = 0
}

function take_untracked(p,    i) {
  start_file(p)
  if (fam == "") return
  for (i = 1; i <= file_lines; i++) take_line(body[i], 1, i)
  check_length(p, file_lines, file_lines, 1)
  finish_file()
}

BEGIN {
  ext_c = "\\.(go|ts|tsx|js|jsx|mjs|cjs|mts|cts|java|kt|kts|swift|rs|c|h|cc|cpp|cxx|hpp|hh|hxx|cs|scala|dart|groovy|php|vue|svelte|css|scss|sass|less)$"
  ext_sql = "\\.sql$"
  ext_hash = "\\.(sh|bash|zsh|py|rb)$"
  gen_path = "(^|/)(zz_generated[^/]*|[^/]*\\.gen\\.go|[^/]*_gen\\.go|[^/]*\\.pb(\\.gw)?\\.go|[^/]*\\.lock|package-lock\\.json|pnpm-lock\\.yaml|go\\.sum)$|(^|/)(apigen|__generated__)/"
  directive_lead = "^(//go:[a-z]|//line |//export |// ?\\+build|// ?nolint|// ?#nosec|/// ?<reference|-- name: |-- \\+goose|-- \\+migrate|#!|# ?shellcheck |# ?noqa|# ?type: |# ?nosec|# ?pylint: |# ?fmt: |# ?pragma: |# ?-\\*-|# ?rubocop:|# ?frozen_string_literal:)"
  directive_tool = "^(//|/\\*+|\\*|--|#)[ \t]*(eslint-disable|eslint-enable|eslint-env|global |@ts-expect-error|@ts-ignore|@ts-nocheck|@ts-check|NOSONAR|prettier-ignore|istanbul ignore|c8 ignore|v8 ignore|biome-ignore|webpack[A-Z][A-Za-z]*:|@vite-ignore|@jsx|@jest-environment|@vitest-environment|#nosec)"
}

/^!! / { git_failed = 1; next }
/^\?\? / { take_untracked(substr($0, 4)); next }
/^diff --git / { finish_file(); next }
!in_hunk && /^new file mode/ { is_new = 1; next }
!in_hunk && /^\+\+\+ / {
  p = substr($0, 5)
  sub(/\t$/, "", p)
  if (p == "/dev/null") next
  start_file(substr(p, 3))
  next
}
/^@@ / {
  in_hunk = 1
  in_block = 0
  match($0, /\+[0-9]+/)
  new_line = substr($0, RSTART + 1, RLENGTH - 1) + 0
  next
}
!in_hunk || fam == "" { next }
/^\+/ { added++; sub(/\r$/, ""); take_line(substr($0, 2), 1, new_line++); next }
/^-/ { removed++; next }
/^ / { sub(/\r$/, ""); take_line(substr($0, 2), 0, new_line++); next }

END {
  finish_file()
  if (git_failed) {
    print "diff-guard.sh: git diff failed" > "/dev/stderr"
    exit 2
  }
  printf "diff-guard: %d failing, %d to review, %d code files changed since %s (merge-base of %s and HEAD)\n", fails, reviews, checked, merge_base, base
  exit (fails > 0 ? 1 : 0)
}
'
