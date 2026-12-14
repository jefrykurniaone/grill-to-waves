#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
SCRIPTS="$REPO/skills/conduct/scripts"
STUB="$HERE/lib/stub-herdr.js"
STUB_PROGRAMS=(hc herdr herdr-app gh)
RUNTIME_VARIABLES=(HERDR_ENV TERM_PROGRAM HERDR_PANE_ID HERDR_SOCKET_PATH HC_TERMINAL_ID HC_TERMINAL_SOCKET HC_SCOPE
  CLAUDE_CONFIG_DIR CODEX_HOME TMUX STY ZELLIJ)
NODE="$(command -v node || true)"
[ -n "$NODE" ] || { echo "test-conduct-scripts.sh: node is required to run the stand-ins" >&2; exit 2; }

SCRATCH_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/g2w-conduct-XXXXXX")"
trap 'rm -rf "$SCRATCH_ROOT"' EXIT
STUB_BIN="$SCRATCH_ROOT/bin"
mkdir -p "$STUB_BIN"
for program in "${STUB_PROGRAMS[@]}"; do
  # shellcheck disable=SC2016
  printf '#!/bin/sh\nexec "%s" "%s" %s "$@"\n' "$NODE" "$STUB" "$program" > "$STUB_BIN/$program"
  chmod +x "$STUB_BIN/$program"
done
export PATH="$STUB_BIN:$PATH"
unset "${RUNTIME_VARIABLES[@]}"

PASSED=0
FAILED=0
CASE_DIR=

run_case() {
  local name=$1 log code
  shift
  CASE_DIR="$SCRATCH_ROOT/case-$((PASSED + FAILED + 1))"
  mkdir -p "$CASE_DIR/home"
  : > "$CASE_DIR/calls.log"
  log="$CASE_DIR/case.log"
  (
    # shellcheck disable=SC2030  # the case runs in its own subshell on purpose
    export HOME="$CASE_DIR/home" G2W_STUB_LOG="$CASE_DIR/calls.log" G2W_STUB_FIXTURE="$CASE_DIR/fixture.json"
    set -e
    "$@"
  ) > "$log" 2>&1
  code=$?
  if [ "$code" = 0 ]; then
    PASSED=$((PASSED + 1))
    echo "PASS  $name"
  else
    FAILED=$((FAILED + 1))
    echo "FAIL  $name"
    sed 's/^/      /' "$log"
  fi
}

fail() { printf '%s\n' "$*" >&2; exit 1; }

under_core() { export HC_TERMINAL_ID="${1:-t1}"; }

under_tui() { export HERDR_ENV=1 TERM_PROGRAM=herdr; }

# shellcheck disable=SC2031  # called only inside the case subshell, which sets it
fixture() { cat > "$G2W_STUB_FIXTURE"; }

# shellcheck disable=SC2031  # called only inside the case subshell, which sets it
projects_dir() { printf '%s' "$HOME/.claude/projects"; }

iso_of() { date -u -d "@$(($1 / 1000))" "+%Y-%m-%dT%H:%M:%S.$(printf '%03d' $(($1 % 1000)))Z"; }

turn_lines() {
  jq -cn --arg at "$(iso_of "$1")" --arg id "$1" --arg prompt "$2" --arg reply "$3" '
    {type: "user", message: {role: "user", content: $prompt}, uuid: "u\($id)", timestamp: $at},
    {type: "assistant", message: {id: "m\($id)", role: "assistant", content: [{type: "text", text: $reply}]},
     uuid: "a\($id)", timestamp: $at}'
}

write_transcript() {
  local path
  path="$(projects_dir)/$1"
  mkdir -p "$(dirname "$path")"
  cat > "$path"
  touch -d "@$(awk -v ms="$2" 'BEGIN { printf "%.3f", ms / 1000 }')" "$path"
}

run_script() {
  local script=$1 code=0
  shift
  bash "$SCRIPTS/$script" "$@" > "$CASE_DIR/stdout" 2> "$CASE_DIR/stderr" || code=$?
  printf '%s' "$code" > "$CASE_DIR/code"
}

expect_code() {
  local got
  got="$(cat "$CASE_DIR/code")"
  [ "$got" = "$1" ] || fail "exit code $got, expected $1; stdout:
$(cat "$CASE_DIR/stdout")
stderr:
$(cat "$CASE_DIR/stderr")"
}

expect_file() {
  local diff
  diff="$(diff -u - "$1")" || fail "$2 differs from what the case expects (- expected, + got):
$diff"
}

expect_out() { expect_file "$CASE_DIR/stdout" stdout; }

expect_calls() { expect_file "$CASE_DIR/calls.log" "the calls made"; }

found=0
for file in "$HERE"/conduct/*-cases.sh; do
  [ -e "$file" ] || continue
  found=$((found + 1))
  # shellcheck source=/dev/null
  . "$file"
done
[ "$found" -gt 0 ] || fail "test-conduct-scripts.sh: no case file in $HERE/conduct/"

echo "$PASSED passed, $FAILED failed"
[ "$FAILED" = 0 ]
