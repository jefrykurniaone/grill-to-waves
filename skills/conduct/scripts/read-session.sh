#!/usr/bin/env bash
# Print what a conductor needs from one agent session, in one call, under either herdr runtime.
#
# Read-only. The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one
# included), herdr-core (the herdr app) where HC_TERMINAL_ID is set outside a TUI pane, and the TUI
# otherwise. Under both it prints, one per line:
#   status <state>                   the TUI: `herdr agent get`'s agent_status. herdr-core: from
#                                    `hc get <name> --json`, its status as is for working, blocked,
#                                    idle and done; error as done; no-agent where no status is
#                                    reported now, one was before (reported: true) and the foreground
#                                    pid is the terminal's pid (its shell is back); unknown otherwise,
#                                    and wherever `hc get` fails other than not_found (seq 0)
#   seq <n>                          the number a watcher starts from: state_change_seq, or turn
#   transcript <path>|none           the session's transcript: the TUI's from herdr's agent_session,
#                                    Claude Code's under ~/.claude/projects/, Codex's under
#                                    ~/.codex/sessions/; herdr-core's by the rule below
#   outcome <line>|none              the last message's last line where it is an /orchestrate outcome line
#   user-turn-after yes|no|unknown   whether the user typed a prompt, or answered the question dialog,
#                                    after the last message
#   message                          then the last assistant message, verbatim, with any question
#                                    dialog's questions and options
# and, when the session is blocked or unknown, or has no transcript, `screen` and its last lines:
# `herdr agent read`, or `hc read <name> --lines <n>`. A screen is plain text, so Claude Code's prompt
# suggestion, the dim ghost text on its empty input line, reads there as typed: the input line is
# never evidence that the user typed anything.
# Exits 1 with `gone <name>` and herdr's error when the agent is gone, or with herdr-core's answer
# when the terminal does not exist (exit 3, kind not_found) or has finished; 2 on a malformed
# argument. Requires jq.
#
# herdr-core's transcript is Claude Code's, read only where a status is reported. The folder is the
# foreground's cwd, or the launch cwd without one. Its project directory is <config>/projects/<dir>,
# <dir> being the folder with every character but A-Z, a-z and 0-9 turned to `-`: checked against
# ~/.claude/projects on Linux on 2026-12-08 (/home/u/.claude is -home-u--claude). On Windows the
# drive-letter path C:\Users\u\x is C--Users-u-x, the form anthropics/claude-code issue 85798 shows
# (~/.claude/projects/C--Users-<user>-Prosculpt/<session-id>.jsonl). The files counted are its
# top-level *.jsonl, never a subagent's in a subdirectory, modified at or after created_ms. The newest,
# the one begun last by its first record's timestamp (its mtime without one), is the transcript
# unless it is ambiguous, which prints none and the screen instead:
#   - it began over 5 s after status_ms: another session began it after this one last changed state;
#   - another counted file was modified more than 5 s after it began: two conversations ran at once,
#     such as a second live session writing during this session's latest turn.
# A /clear is never ambiguous: it moves the status, done to idle, as it begins the new file, and the
# old file's last write lands within a second after the new file's first (0.1 s measured on Linux).
#
#   ./scripts/read-session.sh [--lines <n>] <name>
set -u

usage() {
  echo "usage: read-session.sh [--lines <n>] <name>" >&2
  exit 2
}

lines=40
name=

while [ "$#" -gt 0 ]; do
  case "$1" in
    --lines)
      case "${2:-}" in '' | *[!0-9]*) usage ;; esac
      lines="$2"
      shift
      ;;
    -*) usage ;;
    *)
      [ -z "$name" ] || usage
      name="$1"
      ;;
  esac
  shift
done
[ -n "$name" ] || usage
command -v jq >/dev/null 2>&1 || { echo "read-session.sh: jq is required: https://jqlang.github.io/jq/" >&2; exit 2; }

# shellcheck disable=SC2016
last_message_filter='
  def blocks: .message.content | if type == "string" then [{type: "text", text: .}] else (. // []) end;
  def is_human($b):
    if .origin then .origin.kind == "human"
    else .isMeta != true and .isCompactSummary != true
      and ([$b[] | select(.type == "text") | .text][0] // "<" | test("^(<|\\[Request interrupted)") | not)
    end;
  def claude:
    select((.type == "user" or .type == "assistant") and .isSidechain != true)
    | blocks as $b
    | if .type == "assistant" then
        {role: "assistant", mid: (.message.id // .uuid), texts: [$b[] | select(.type == "text") | .text],
         asks: [$b[] | select(.type == "tool_use" and .name == "AskUserQuestion")]}
      else
        {role: "user", human: is_human($b), answers: [$b[] | select(.type == "tool_result") | .tool_use_id]}
      end;
  def codex:
    select(.type == "event_msg")
    | if .payload.type == "user_message" then {role: "user", human: true, answers: []}
      elif .payload.type == "agent_message" then
        {role: "assistant", mid: input_line_number, texts: [.payload.message], asks: []}
      else empty end;
  def step($e):
    if .found then
      if $e.role == "assistant" and $e.mid == .mid then .texts = $e.texts + .texts | .asks = $e.asks + .asks
      else .stop = true end
    elif $e.role == "assistant" and (($e.texts | length) > 0 or ($e.asks | length) > 0) then
      .found = true | .mid = $e.mid | .texts = $e.texts | .asks = $e.asks
    elif $e.role == "user" then .human = (.human or $e.human) | .answers += $e.answers
    elif $e.role == "eof" then .stop = true
    else . end;
  def answered:
    .answers as $answers
    | if .found | not then "unknown"
      elif .human or any(.asks[]; .id as $id | $answers | index($id)) then "yes"
      else "no" end;
  def asked: [.asks[] | .input.questions[]? | .question, (.options[]? | "- \(.label)")] | join("\n");
  first(foreach ((inputs | if $kind == "codex" then codex else claude end), {role: "eof"}) as $e
    ({found: false, stop: false, human: false, answers: [], texts: [], asks: []}; step($e);
     select(.stop)))
  | ([(.texts | join("\n\n")), asked] | map(select(. != "")) | join("\n\n")) as $message
  | ([$message | splits("\n") | select(test("\\S"))] | last // "") as $last
  | "outcome \(if $last | test("^\\s*orchestrate: (done|stopped|waiting on executors)") then $last | sub("^\\s+"; "") else "none" end)",
    "user-turn-after \(answered)",
    "message",
    $message'

transcript_of() {
  local kind=$1 session=$2 value=$3 root
  [ -n "$value" ] || return 1
  if [ "$session" = path ]; then
    [ -f "$value" ] && printf '%s\n' "$value"
    return
  fi
  case "$kind" in
    codex) root="${CODEX_HOME:-$HOME/.codex}/sessions" ;;
    *) root="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" ;;
  esac
  [ -d "$root" ] && find "$root" -name "*$value.jsonl" 2>/dev/null | head -n 1
}

runtime=tui
if [ "${HERDR_ENV:-}" != 1 ] && [ -n "${HC_TERMINAL_ID:-}" ]; then runtime=core; fi
hc_not_found=3
core_tolerance_ms=5000

# shellcheck disable=SC2016
core_status_filter='
  def mapped:
    (.status.state // null) as $state
    | if $state == "working" or $state == "blocked" or $state == "idle" or $state == "done" then $state
      elif $state == "error" then "done"
      elif $state == null and .reported == true and .pid != null and .foreground.pid == .pid then "no-agent"
      else "unknown" end;
  ([mapped, (.turn // 0), (.created_ms // 0), (.status_ms // 0)] | @tsv), (.foreground.cwd // .cwd // "")'

started_ms() {
  local stamp
  stamp="$(grep -m 1 -o '"timestamp": *"[^"]*"' "$1" | sed 's/.*"\([^"]*\)"$/\1/')"
  if [ -n "$stamp" ] && date -u -d "$stamp" +%s%3N 2>/dev/null; then return; fi
  awk -v mtime="$2" 'BEGIN { printf "%.0f\n", mtime * 1000 }'
}

core_transcript() {
  local folder=$1 created=$2 changed=$3 dir counted mtime path
  dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "$folder" | LC_ALL=C sed 's/[^A-Za-z0-9]/-/g')"
  if [ -z "$folder" ] || [ ! -d "$dir" ]; then return 0; fi
  counted="$(find "$dir" -maxdepth 1 -type f -name '*.jsonl' -printf '%T@\t%p\n' \
    | awk -F '\t' -v created="$created" '$1 * 1000 >= created')"
  [ -n "$counted" ] || return 0
  while IFS=$'\t' read -r mtime path; do
    printf '%s\t%s\t%s\n' "$(started_ms "$path" "$mtime")" "$mtime" "$path"
  done <<<"$counted" | LC_ALL=C sort -t $'\t' -k 1,1 -rn \
    | awk -F '\t' -v changed="$changed" -v tolerance="$core_tolerance_ms" '
      NR == 1 { begun = $1; newest = $3; if (begun > changed + tolerance) ambiguous = 1; next }
      $2 * 1000 > begun + tolerance { ambiguous = 1 }
      END { if (!ambiguous) print newest }'
}

core_answer() {
  local code=$1 out=$2
  if [ "$code" = 0 ]; then
    printf '%s' "$out" | jq -r 'if type == "object" then .state // "?" else "?" end' 2>/dev/null || echo '?'
    return
  fi
  [ "$code" = "$hc_not_found" ] && [ "$(printf '%s' "$out" | jq -r '.error.kind? // ""' 2>/dev/null)" = not_found ] && echo gone
}

read_core() {
  local out code=0 answer folder created changed
  out="$(hc get "$name" --json 2>&1)" || code=$?
  answer="$(core_answer "$code" "$out")"
  if [ "$answer" = gone ] || [ "$answer" = finished ]; then
    printf 'gone %s\n%s\n' "$name" "$out"
    exit 1
  fi
  kind=claude
  transcript=
  if [ "$answer" != live ]; then
    status=unknown
    seq="$(printf '%s' "$out" | jq -r '.turn? // 0' 2>/dev/null | head -n 1)"
    seq="${seq:-0}"
    return
  fi
  { IFS=$'\t' read -r status seq created changed && IFS= read -r folder; } < <(printf '%s' "$out" | jq -r "$core_status_filter")
  case "$status" in unknown | no-agent) ;; *) transcript="$(core_transcript "$folder" "$created" "$changed")" ;; esac
}

read_screen() {
  if [ "$runtime" = core ]; then
    hc read "$name" --lines "$lines" 2>&1
    return
  fi
  herdr agent read "$name" --source recent-unwrapped --lines "$lines" 2>&1
}

if [ "$runtime" = core ]; then
  read_core
else
  if ! out="$(herdr agent get "$name" 2>&1)"; then
    printf 'gone %s\n%s\n' "$name" "$out"
    exit 1
  fi
  read -r status seq kind session value < <(printf '%s' "$out" | jq -r '.result.agent
    | [.agent_status, .state_change_seq, (.agent // "claude"), (.agent_session.kind // "-"), (.agent_session.value // "")]
    | @tsv')
  transcript="$(transcript_of "$kind" "$session" "${value:-}")"
fi

printf 'status %s\nseq %s\ntranscript %s\n' "$status" "$seq" "${transcript:-none}"
if [ -n "$transcript" ] && tac "$transcript" | jq -nr --arg kind "$kind" "$last_message_filter"; then
  case "$status" in blocked | unknown) ;; *) exit 0 ;; esac
  screen="$(read_screen)"
else
  screen="$(read_screen)"
  outcome="$(printf '%s\n' "$screen" | grep -oE 'orchestrate: (done|stopped|waiting on executors).*' | tail -n 1)"
  printf 'outcome %s\nuser-turn-after unknown\n' "${outcome:-none}"
fi
printf 'screen\n%s\n' "$screen"
