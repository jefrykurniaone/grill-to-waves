#!/usr/bin/env bash
# Print what a conductor needs from one herdr agent session, in one call.
#
# Read-only. It prints, one per line:
#   status <agent_status>            from `herdr agent get`
#   seq <state_change_seq>           the number a watcher starts from
#   transcript <path>|none           the session's transcript, from herdr's agent_session: Claude Code's
#                                    under ~/.claude/projects/, Codex's under ~/.codex/sessions/
#   outcome <line>|none              the last message's last line where it is an /orchestrate outcome line
#   user-turn-after yes|no|unknown   whether the user typed a prompt, or answered the question dialog,
#                                    after the last message
#   message                          then the last assistant message, verbatim, with any question
#                                    dialog's questions and options
# and, when the session is blocked or unknown, or has no transcript, `screen` and its last lines.
# Exits 1 with `gone <name>` and herdr's error when the agent is gone, 2 on a malformed argument.
# Requires jq.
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

if ! out="$(herdr agent get "$name" 2>&1)"; then
  printf 'gone %s\n%s\n' "$name" "$out"
  exit 1
fi
read -r status seq kind session value < <(printf '%s' "$out" | jq -r '.result.agent
  | [.agent_status, .state_change_seq, (.agent // "claude"), (.agent_session.kind // "-"), (.agent_session.value // "")]
  | @tsv')
transcript="$(transcript_of "$kind" "$session" "${value:-}")"

printf 'status %s\nseq %s\ntranscript %s\n' "$status" "$seq" "${transcript:-none}"
if [ -n "$transcript" ] && tac "$transcript" | jq -nr --arg kind "$kind" "$last_message_filter"; then
  case "$status" in blocked | unknown) ;; *) exit 0 ;; esac
  screen="$(herdr agent read "$name" --source recent-unwrapped --lines "$lines" 2>&1)"
else
  screen="$(herdr agent read "$name" --source recent-unwrapped --lines "$lines" 2>&1)"
  outcome="$(printf '%s\n' "$screen" | grep -oE 'orchestrate: (done|stopped|waiting on executors).*' | tail -n 1)"
  printf 'outcome %s\nuser-turn-after unknown\n' "${outcome:-none}"
fi
printf 'screen\n%s\n' "$screen"
