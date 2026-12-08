#!/usr/bin/env bash
# Open a conductor slot for one repository in the conductor's own herdr tab, and start its session, with the same printed
# lines and exit codes under either herdr runtime.
#
# The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one included), herdr-core (the herdr app)
# where HC_TERMINAL_ID is set outside a TUI pane, and the TUI otherwise. Under the herdr TUI the tab keeps one grid (one slot
# right of the conductor at 50:50, two stacked on the right, three as a 2x2), a slot closed by --replace or by hand is refilled
# into it, the new pane is labelled `conduct:<folder>` at once, and the agent starts with the arguments after `--`
# (`--dangerously-skip-permissions`, `--effort <level>`). Under herdr-core the conductor's space and tab are the `herdr.space` and
# `herdr.tab` labels of `hc get $HC_TERMINAL_ID` (exit 2 without them; --kind codex is refused with exit 2). Its slots are the
# terminals of `hc ls --json --label herdr.tab=<tab>` whose `hc get` labels carry `conduct.slot` (`hc ls` shows no labels); no
# width check applies. One background `hc run`, every option before the program, starts Claude Code with --json, --name, --cwd
# <root>, --outlive-parent, --no-notify, the labels `herdr.space`, `herdr.tab` and `conduct.slot=<folder>`, then the agent
# arguments. --replace <slot> (an address or a name) runs `hc kill`, waits up to 10 s for it to finish, runs `hc rm`, then opens
# the new slot. The script then waits up to 60 s for the session's first reported status and prints its `turn` as the seq; with
# none by then it exits 4 as not ready. The session's name, under both runtimes, is the folder lower-cased, every character
# outside a-z, 0-9, _ and - replaced by -, prefixed r- when it does not start with a letter, cut to 32 characters, and suffixed -2
# (then -3, ...) on a clash (under herdr-core, on `name_taken`). The contract does not change with the runtime. Prints `pane <id>`
# (herdr-core: the terminal's address), `session <name>` and `seq <n>`, and exits 0. Exits 4 after the same three lines and
# `not-ready` with the error (herdr-core: the reported kind and message) when the agent waits on a startup dialog; 3 with
# `refused: <why>` on stderr when the tab already holds four panes (herdr-core: three slots) or is narrower than 120 columns (the
# TUI only), or --replace names no slot of this tab; 1 with the runtime's error on stderr when a herdr or hc call fails; 2 on a
# malformed argument. --replace first ends that slot: the caller has judged its session free. --conductor names the TUI
# conductor's pane (default: $HERDR_PANE_ID). Needs jq.
#
#   ./scripts/open-slot.sh [--kind claude|codex] [--replace <slot>] [--conductor <pane>] <folder> <root> [-- <agent args>]
set -uo pipefail

usage() {
  echo "usage: open-slot.sh [--kind claude|codex] [--replace <pane>] [--conductor <pane>] <folder> <root> [-- <agent args>]" >&2
  exit 2
}

refuse() {
  echo "refused: $1" >&2
  exit 3
}

fail() {
  printf '%s\n' "$1" >&2
  exit 1
}

slot_prefix=conduct:
space_label=herdr.space
tab_label=herdr.tab
slot_label=conduct.slot
ratio=0.5
max_panes=4
min_width=120
name_length=32
max_slots=3
status_wait_seconds=60
end_wait_seconds=10
poll_seconds=1
max_name_tries=50
hc_not_found=3
kind=claude
replace=
conductor="${HERDR_PANE_ID:-}"
positional=()
agent_args=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --kind | --replace | --conductor)
      [ "$#" -ge 2 ] || usage
      case "$1" in
        --kind) kind="$2" ;;
        --replace) replace="$2" ;;
        --conductor) conductor="$2" ;;
      esac
      shift
      ;;
    --)
      shift
      agent_args=("$@")
      break
      ;;
    -*) usage ;;
    *) positional+=("$1") ;;
  esac
  shift
done
[ "${#positional[@]}" -eq 2 ] || usage
folder="${positional[0]}"
root="${positional[1]}"
runtime=tui
if [ "${HERDR_ENV:-}" != 1 ] && [ -n "${HC_TERMINAL_ID:-}" ]; then runtime=core; fi
if [ "$runtime" = tui ] && [ -z "$conductor" ]; then
  echo "open-slot.sh: no conductor pane: run inside herdr or pass --conductor" >&2
  exit 2
fi
if [ "$runtime" = core ] && [ "$kind" != claude ]; then
  echo "open-slot.sh: --kind $kind is not supported under herdr-core: it starts Claude Code only" >&2
  exit 2
fi
[ -d "$root" ] || { echo "open-slot.sh: '$root' is not a directory" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "open-slot.sh: jq is required: https://jqlang.github.io/jq/" >&2; exit 2; }

herdr_json() {
  local out
  out="$(herdr "$@" 2>&1)" || fail "$out"
  printf '%s' "$out"
}

is_slot() {
  local slots
  slots="$(herdr_json pane list --workspace "$workspace" | jq -r --arg tab "$tab" --arg prefix "$slot_prefix" '
    .result.panes[] | select(.tab_id == $tab and ((.label // "") | startswith($prefix))) | .pane_id')" || exit 1
  grep -qxF "$1" <<<"$slots"
}

geometry() {
  herdr_json pane layout --pane "$conductor" | jq -r --arg c "$conductor" '
    .result.layout as $l
    | ($l.panes[] | select(.pane_id == $c) | .rect) as $cr
    | [$l.panes[] | select(.pane_id != $c)] as $others
    | [$others[] | select(.rect.x >= $cr.x + $cr.width)] as $right
    | [$others[] | select(.rect.x < $cr.x + $cr.width and .rect.y >= $cr.y + $cr.height)] as $below
    | "\($l.area.width) \($others | length) \($right | length) \($right[0].pane_id // "-") \($below[0].pane_id // "-")"'
}

move_beside_conductor() {
  herdr_json pane move "$1" --new-tab --workspace "$workspace" --no-focus >/dev/null
  herdr_json pane move "$1" --tab "$tab" --split right --target-pane "$conductor" --ratio "$ratio" --no-focus >/dev/null
}

split_pane() {
  herdr_json pane split "$1" --direction "$2" --ratio "$ratio" --cwd "$root" --no-focus | jq -r '.result.pane.pane_id'
}

open_pane() {
  local layout width others right first_right below
  layout="$(geometry)" || exit 1
  read -r width others right first_right below <<<"$layout"
  [ "$others" -lt $((max_panes - 1)) ] || refuse "the tab already holds $max_panes panes"
  [ "$width" -ge "$min_width" ] || refuse "the tab is $width columns wide, under $min_width"
  if [ "$right" -eq 0 ] && [ "$below" != - ] && is_slot "$below"; then
    move_beside_conductor "$below"
    right=1 first_right="$below"
  fi
  case "$right" in
    0) split_pane "$conductor" right ;;
    1) split_pane "$first_right" down ;;
    *) split_pane "$conductor" down ;;
  esac
}

session_base() {
  local base
  base="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g')"
  case "$base" in [a-z]*) ;; *) base="r-$base" ;; esac
  printf '%s\n' "${base:0:$name_length}"
}

suffixed_name() { printf '%s\n' "${1:0:$((name_length - ${#2} - 1))}-$2"; }

session_name() {
  local base taken candidate n=2
  base="$(session_base "$1")"
  taken="$(herdr_json agent list | jq -r '.result.agents[].name // empty')" || exit 1
  candidate="$base"
  while grep -qxF "$candidate" <<<"$taken"; do
    candidate="$(suffixed_name "$base" "$n")"
    n=$((n + 1))
  done
  printf '%s\n' "$candidate"
}

open_under_tui() {
  local place tab workspace pane name start start_error start_status seq
  place="$(herdr_json pane get "$conductor" | jq -r '.result.pane | "\(.tab_id) \(.workspace_id)"')" || exit 1
  read -r tab workspace <<<"$place"
  if [ -n "$replace" ]; then
    is_slot "$replace" || refuse "'$replace' is not a $slot_prefix pane of this tab"
    herdr_json pane close "$replace" >/dev/null
  fi
  pane="$(open_pane)" || exit $?
  herdr_json pane rename "$pane" "$slot_prefix$folder" >/dev/null
  name="$(session_name "$folder")" || exit 1
  start=(herdr agent start "$name" --kind "$kind" --pane "$pane")
  [ "${#agent_args[@]}" -eq 0 ] || start+=(-- "${agent_args[@]}")
  start_error="$("${start[@]}" 2>&1)"
  start_status=$?
  seq="$(herdr agent get "$name" 2>/dev/null | jq -r '.result.agent.state_change_seq // empty')"
  [ -n "$seq" ] || fail "${start_error:-herdr agent get $name found no agent}"
  printf 'pane %s\nsession %s\nseq %s\n' "$pane" "$name" "$seq"
  [ "$start_status" -eq 0 ] && exit 0
  printf 'not-ready\n%s\n' "$start_error"
  exit 4
}

hc_json() {
  local out
  out="$(hc "$@" 2>&1)" || fail "$out"
  printf '%s' "$out"
}

core_place() {
  local labels
  labels="$(hc_json get "$HC_TERMINAL_ID" --json | jq -r --arg space "$space_label" --arg tab "$tab_label" '.labels[$space] // "", .labels[$tab] // ""')" || exit 1
  { IFS= read -r space; IFS= read -r tab; } <<<"$labels"
  [ -n "$space" ] && [ -n "$tab" ] && return
  echo "open-slot.sh: terminal $HC_TERMINAL_ID carries no $space_label and $tab_label labels: run inside a terminal of the app's tab" >&2
  exit 2
}

core_slots() {
  local addresses address terminal line code found=
  addresses="$(hc_json ls --json --label "$tab_label=$tab" | jq -r '.terminals[].address')" || exit 1
  while IFS= read -r address; do
    [ -n "$address" ] || continue
    code=0
    terminal="$(hc get "$address" --json 2>&1)" || code=$?
    if [ "$code" -ne 0 ]; then
      [ "$code" = "$hc_not_found" ] && [ "$(printf '%s' "$terminal" | jq -r '.error.kind? // ""' 2>/dev/null)" = not_found ] && continue
      fail "$terminal"
    fi
    line="$(printf '%s' "$terminal" | jq -r --arg slot "$slot_label" 'select(.labels[$slot] != null) | "\(.address)\t\(.name // "")"')"
    [ -z "$line" ] || found+="$line"$'\n'
  done <<<"$addresses"
  printf '%s' "$found" | awk 'END { print NR }'
  printf '%s' "$found"
}

core_wait_finished() {
  local deadline=$((SECONDS + end_wait_seconds)) state
  while [ "$SECONDS" -lt "$deadline" ]; do
    state="$(hc_json get "$1" --json | jq -r '.state // ""')" || exit 1
    [ "$state" != finished ] || return 0
    sleep "$poll_seconds"
  done
  fail "$1 did not finish after hc kill"
}

core_replace() {
  local target
  target="$(awk -F '\t' -v want="$replace" 'NR > 1 && ($1 == want || $2 == want) { print $1; exit }' <<<"$slots")"
  [ -n "$target" ] || refuse "'$replace' is not a $slot_label terminal of this tab"
  hc_json kill "$target" >/dev/null
  core_wait_finished "$target"
  hc_json rm "$target" >/dev/null
}

core_start() {
  local base candidate code n=2 out rest
  rest=(--cwd "$root" --outlive-parent --no-notify
    --label "$space_label=$space" --label "$tab_label=$tab" --label "$slot_label=$folder" claude)
  [ "${#agent_args[@]}" -eq 0 ] || rest+=("${agent_args[@]}")
  base="$(session_base "$folder")"
  candidate="$base"
  while :; do
    code=0
    out="$(hc run --bg --json --name "$candidate" "${rest[@]}" 2>&1)" || code=$?
    [ "$code" -ne 0 ] || break
    [ "$(printf '%s' "$out" | jq -r '.error.kind? // ""' 2>/dev/null)" = name_taken ] && [ "$n" -le "$max_name_tries" ] || fail "$out"
    candidate="$(suffixed_name "$base" "$n")"
    n=$((n + 1))
  done
  name="$candidate"
  address="$(printf '%s' "$out" | jq -r '.address // empty')"
  [ -n "$address" ] || fail "hc run answered without an address: $out"
}

core_await_status() {
  local deadline=$((SECONDS + status_wait_seconds)) out
  while :; do
    out="$(hc_json get "$address" --json)" || exit 1
    [ "$(printf '%s' "$out" | jq -r '.state // ""')" != finished ] || fail "$name finished at start: $out"
    status="$(printf '%s' "$out" | jq -r '.status.state // ""')"
    if [ -n "$status" ] || [ "$SECONDS" -ge "$deadline" ]; then break; fi
    sleep "$poll_seconds"
  done
  seq="$(printf '%s' "$out" | jq -r '.turn // 0')"
  notice="$(printf '%s' "$out" | jq -r '[.status.kind // "", .status.msg // ""] | map(select(. != "")) | join(": ")')"
}

open_under_core() {
  local space tab slots address name status seq notice
  core_place
  slots="$(core_slots)" || exit 1
  if [ -n "$replace" ]; then
    core_replace
  elif [ "${slots%%$'\n'*}" -ge "$max_slots" ]; then
    refuse "the tab already holds $max_slots slots"
  fi
  core_start
  core_await_status
  printf 'pane %s\nsession %s\nseq %s\n' "$address" "$name" "$seq"
  [ -n "$status" ] && [ "$status" != blocked ] && exit 0
  printf 'not-ready\n%s\n' "${notice:-${status:-no status reported within $status_wait_seconds s}}"
  exit 4
}

if [ "$runtime" = core ]; then open_under_core; else open_under_tui; fi
