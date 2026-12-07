#!/usr/bin/env bash
# Open a conductor slot for one repository in the conductor's own herdr tab, and start its session.
#
# The tab keeps one grid: one slot sits right of the conductor at 50:50, two stack in the right
# column with the conductor full height on the left, and three make a 2x2 with the conductor top-left.
# The script counts the tab's panes, picks the split target and direction from where the open slots
# sit (so a slot closed by --replace, or by hand, is refilled into the same grid), splits at 0.5,
# labels the new pane `conduct:<folder>` at once, and starts the agent with the arguments after `--`
# (`--dangerously-skip-permissions`, `--effort <level>`). The session's name is the folder
# lower-cased, every character outside a-z, 0-9, _ and - replaced by -, prefixed r- when it does not
# start with a letter, cut to 32 characters, and suffixed -2 (then -3, ...) on a clash.
#
# --replace <pane> first closes that slot, which must be a `conduct:` pane of this tab: the caller has
# judged its session free. --conductor names the conductor's pane (default: $HERDR_PANE_ID).
#
# Prints `pane <id>`, `session <name>` and `seq <state_change_seq>`, and exits 0. Exits 4 after the
# same three lines and `not-ready` with herdr's error when the agent waits on a startup dialog;
# 3 with `refused: <why>` on stderr when the tab already holds four panes or is narrower than 120
# columns, or --replace names no slot; 1 with herdr's error on stderr when a herdr call fails; 2 on
# a malformed argument.
# Requires jq.
#
#   ./scripts/open-slot.sh [--kind claude|codex] [--replace <pane>] [--conductor <pane>] <folder> <root> [-- <agent args>]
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
ratio=0.5
max_panes=4
min_width=120
name_length=32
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
[ -n "$conductor" ] || { echo "open-slot.sh: no conductor pane: run inside herdr or pass --conductor" >&2; exit 2; }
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

session_name() {
  local base taken candidate n=2
  base="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g')"
  case "$base" in [a-z]*) ;; *) base="r-$base" ;; esac
  base="${base:0:$name_length}"
  taken="$(herdr_json agent list | jq -r '.result.agents[].name // empty')" || exit 1
  candidate="$base"
  while grep -qxF "$candidate" <<<"$taken"; do
    candidate="${base:0:$((name_length - ${#n} - 1))}-$n"
    n=$((n + 1))
  done
  printf '%s\n' "$candidate"
}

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
