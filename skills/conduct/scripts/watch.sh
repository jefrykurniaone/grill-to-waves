#!/usr/bin/env bash
# Wait until one of several targets settles, then print which one and how.
#
# Read-only. The runtime is the herdr TUI inside a TUI pane (HERDR_ENV=1, a terminal nested in one
# included), herdr-core (the herdr app) where HC_TERMINAL_ID is set outside a TUI pane, and the TUI
# otherwise. One process watches every target given, polling each of them:
#   <name>:<after-seq>        a herdr agent in flight. The seq is state_change_seq under the TUI and
#                             `turn` under herdr-core. It settles when the seq is above <after-seq>
#                             and the status is idle, done, blocked or unknown; under herdr-core, when
#                             `turn` is above it and the status read-session maps from `hc get <name>
#                             --json` is not working. When an idle or done session's last outcome line
#                             on screen (`herdr agent read`, or `hc read`) is `orchestrate: waiting on
#                             executors`, that is a pause, not a settle: the watcher takes that number
#                             as the new baseline and keeps waiting. Under herdr-core, where its first
#                             poll read blocked, it also settles at the first poll that reads idle,
#                             done, unknown or no-agent at that same turn: a dialog answered without a
#                             turn, never a pause. From blocked to working it waits for the turn.
#   <name>:<after-seq>:held   a held herdr agent: settles at any state change after <after-seq>,
#                             which is the user answering or resuming it in its pane. Under herdr-core
#                             it settles when `turn` is above <after-seq>, the first poll included,
#                             and otherwise when `turn` or the status differs from its first poll's.
#                             Under herdr-core neither form sees a change made without a turn between
#                             the conductor's read and the first poll, such as a dialog answered in
#                             those seconds: that target waits for a later change or the timeout.
#   <folder>!<n>              review request <n> of the repository in <folder>, on GitLab or GitHub
#                             as its origin remote says: settles when it is merged or closed.
#   <folder>@<sha>            the pipeline of the full commit <sha> there: settles when it finishes.
#
# On a settle it prints `settled <name> <status>` and herdr's JSON (`hc get`'s under herdr-core) for
# an agent, `settled <target> merged` and `commit <sha>` (the commit it left on its target branch) or
# `settled <target> closed` for a review request, and `settled <target> <status>` and `url <url>` for
# a pipeline, then exits 0. A change that happened before the watcher started is caught on the first
# poll. Exits 1 with `gone <name>` and herdr's error when an agent is gone, or `unreadable <target>`
# and the forge's error after three failed reads in a row; 2 on a malformed argument; and 3 with
# `timeout` when the timeout runs out (0 waits indefinitely). Under herdr-core an agent is gone only
# when `hc get` exits 3 with error kind not_found or answers state finished: any other failed `hc get`
# is no reading, neither a settle nor gone, and the next poll tries again until the timeout. Forge
# targets need jq, and gh or glab; agent targets under herdr-core need jq.
#
# herdr-core's native waiting is not used: `hc wait <t>` waits for one named terminal and returns when
# it stops working or exits, which is not this condition. It has no turn-above-seq test and no
# any-change test for a held target, cannot see the pause line, cannot watch forge targets beside
# sessions, and returns on its own timeout (180 s by default). The watcher polls `hc get` instead.
# `--interval` and `--timeout` (seconds; 60 and 3600) are what the tests shorten.
#
#   ./scripts/watch.sh [--interval <seconds>] [--timeout <seconds>] [--lines <n>] <target> ...
set -u

usage() {
  echo "usage: watch.sh [--interval <seconds>] [--timeout <seconds>] [--lines <n>] <target> ..." >&2
  exit 2
}

malformed() {
  echo "watch.sh: '$1' $2" >&2
  exit 2
}

runtime=tui
if [ "${HERDR_ENV:-}" != 1 ] && [ -n "${HC_TERMINAL_ID:-}" ]; then runtime=core; fi
hc_not_found=3
interval=60
timeout=3600
lines=25
max_failures=3
targets=()
kinds=()
refs=()
afters=()
forges=()
hosts=()
paths=()
failures=()
held_seen=()
first_reads=()

is_number() {
  case "$1" in '' | *[!0-9]*) return 1 ;; esac
}

remote_of() {
  local url rest host path forge
  url="$(git -C "$1" remote get-url origin 2>/dev/null)" || return 1
  case "$url" in
    *://*) rest="${url#*://}" && rest="${rest#*@}" && host="${rest%%/*}" && path="${rest#*/}" ;;
    *:*) rest="${url#*@}" && host="${rest%%:*}" && path="${rest#*:}" ;;
    *) return 1 ;;
  esac
  host="${host%%:*}"
  path="${path%/}"
  path="${path%.git}"
  if [ "$host" = github.com ]; then forge=github; else forge=gitlab; fi
  printf '%s %s %s\n' "$forge" "$host" "$path"
}

add_target() {
  targets+=("$1")
  kinds+=("$2")
  refs+=("$3")
  afters+=("$4")
  forges+=("${5:-}")
  hosts+=("${6:-}")
  paths+=("${7:-}")
  failures+=(0)
}

add_forge_target() {
  local remote forge host path
  command -v jq >/dev/null 2>&1 || malformed "$1" "needs jq: https://jqlang.github.io/jq/"
  remote="$(remote_of "$3")" || malformed "$1" "names no folder with an origin remote"
  read -r forge host path <<<"$remote"
  add_target "$1" "$2" "$3" "$4" "$forge" "$host" "$path"
}

add_agent_target() {
  local pair="${1%:held}" kind=$2
  is_number "${pair##*:}" || malformed "$1" "is not <name>:<after-seq>[:held]"
  [ "$runtime" != core ] || command -v jq >/dev/null 2>&1 || malformed "$1" "needs jq: https://jqlang.github.io/jq/"
  add_target "$1" "$kind" "${pair%:*}" "${pair##*:}"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --interval | --timeout | --lines)
      if [ "$#" -lt 2 ] || ! is_number "$2"; then usage; fi
      case "$1" in
        --interval) interval="$2" ;;
        --timeout) timeout="$2" ;;
        --lines) lines="$2" ;;
      esac
      shift
      ;;
    ?*@*)
      [[ "${1##*@}" =~ ^[0-9a-f]{40}$ ]] || malformed "$1" "is not <folder>@<full commit sha>"
      add_forge_target "$1" pipeline "${1%@*}" "${1##*@}"
      ;;
    ?*!*)
      is_number "${1##*!}" || malformed "$1" "is not <folder>!<review request number>"
      add_forge_target "$1" review "${1%!*}" "${1##*!}"
      ;;
    ?*:*:held) add_agent_target "$1" held ;;
    ?*:*) add_agent_target "$1" agent ;;
    *) usage ;;
  esac
  shift
done
[ "${#targets[@]}" -gt 0 ] || usage

read_screen() {
  [ "$runtime" = core ] && { hc read "$1" --lines "$lines" 2>/dev/null; return; }
  herdr agent read "$1" --source recent-unwrapped --lines "$lines" 2>/dev/null
}

paused() {
  local screen last
  screen="$(read_screen "$1")" || return 1
  last="$(printf '%s\n' "$screen" | grep -oE 'orchestrate: (done|stopped|waiting on executors)' | tail -n 1)"
  [ "$last" = 'orchestrate: waiting on executors' ]
}

# shellcheck disable=SC2016
core_filter='
  def mapped:
    (.status.state // null) as $state
    | if $state == "working" or $state == "blocked" or $state == "idle" or $state == "done" then $state
      elif $state == "error" then "done"
      elif $state == null and .reported == true and .pid != null and .foreground.pid == .pid then "no-agent"
      else "unknown" end;
  if type == "object" and .state == "live" then "\(mapped)\t\(.turn // 0 | floor)" else empty end'

core_gone() {
  local code=$1 out=$2 kind
  kind="$(printf '%s' "$out" | jq -r 'if type == "object" then .error.kind // .state // "" else "" end' 2>/dev/null)"
  { [ "$code" = "$hc_not_found" ] && [ "$kind" = not_found ]; } || { [ "$code" = 0 ] && [ "$kind" = finished ]; }
}

core_changed() {
  local seen="$3 $2"
  [ "$3" -le "${afters[$1]}" ] || return 0
  [ -n "${held_seen[$1]:-}" ] || { held_seen[$1]="$seen"; return 1; }
  [ "${held_seen[$1]}" != "$seen" ]
}

core_answered() {
  [ -n "${first_reads[$1]:-}" ] || first_reads[$1]="$3 $2"
  [ "${first_reads[$1]}" = "$3 blocked" ] && [[ "$2" =~ ^(idle|done|unknown|no-agent)$ ]]
}

core_settled() {
  local i=$1 status=$2 turn=$3
  [ "${kinds[$i]}" = held ] && { core_changed "$i" "$status" "$turn"; return; }
  core_answered "$i" "$status" "$turn" && return 0
  [ "$turn" -gt "${afters[$i]}" ] && [ "$status" != working ] || return 1
  [ "$status" = idle ] || [ "$status" = done ] || return 0
  paused "${refs[$i]}" || return 0
  afters[i]="$turn"
  return 1
}

poll_core() {
  local i=$1 name="${refs[$1]}" out code=0 status turn
  out="$(hc get "$name" --json 2>&1)" || code=$?
  if core_gone "$code" "$out"; then
    printf 'gone %s\n%s\n' "$name" "$out"
    exit 1
  fi
  [ "$code" = 0 ] || return 1
  read -r status turn < <(printf '%s' "$out" | jq -r "$core_filter" 2>/dev/null)
  [ -n "$turn" ] || return 1
  core_settled "$i" "$status" "$turn" || return 1
  printf 'settled %s %s\n%s\n' "$name" "$status" "$out"
}

poll_agent() {
  local i=$1 name="${refs[$1]}" out seq status
  [ "$runtime" = core ] && { poll_core "$i"; return; }
  if ! out="$(herdr agent get "$name" 2>&1)"; then
    printf 'gone %s\n%s\n' "$name" "$out"
    exit 1
  fi
  seq="$(printf '%s' "$out" | sed -n 's/.*"state_change_seq":[[:space:]]*\([0-9][0-9]*\).*/\1/p')"
  status="$(printf '%s' "$out" | sed -n 's/.*"agent_status":[[:space:]]*"\([a-z_]*\)".*/\1/p')"
  [ -n "$seq" ] && [ "$seq" -gt "${afters[$i]}" ] || return 1
  if [ "${kinds[$i]}" = agent ]; then
    case "$status" in
      idle | done)
        if paused "$name"; then
          afters[i]="$seq"
          return 1
        fi
        ;;
      blocked | unknown) ;;
      *) return 1 ;;
    esac
  fi
  printf 'settled %s %s\n%s\n' "$name" "$status" "$out"
}

forge_api() {
  if [ "${forges[$1]}" = github ]; then
    gh api --hostname "${hosts[$1]}" "repos/${paths[$1]}/$2" 2>&1
  else
    glab api --hostname "${hosts[$1]}" "projects/${paths[$1]//\//%2F}/$2" 2>&1
  fi
}

review_filter='
  if .merged == true or .state == "merged" then
    "merged \(.merge_commit_sha // .squash_commit_sha // .sha // "")"
  elif .state == "closed" then "closed -"
  else "open -" end'

# shellcheck disable=SC2016
pipeline_filter='
  def finished: test("^(success|failed|canceled|skipped|manual)$");
  def outcome($runs):
    first($runs[] | select(.conclusion | test("^(success|skipped|neutral)$") | not))
    // $runs[0] | "\(.conclusion) \(.html_url)";
  if type == "array" then
    (.[0] // {status: "none"}) | if (.status | finished) then "\(.status) \(.web_url)" else "running -" end
  else
    .workflow_runs as $runs
    | if ($runs | length) == 0 then "running -"
      elif any($runs[]; .status != "completed" and .status != "waiting") then "running -"
      elif any($runs[]; .status == "waiting") then "waiting \(first($runs[] | select(.status == "waiting")).html_url)"
      else outcome($runs) end
  end'

forge_state() {
  local i=$1 out path filter
  case "${forges[$i]}:${kinds[$i]}" in
    github:review) path="pulls/${afters[$i]}" filter="$review_filter" ;;
    gitlab:review) path="merge_requests/${afters[$i]}" filter="$review_filter" ;;
    github:pipeline) path="actions/runs?head_sha=${afters[$i]}&per_page=100" filter="$pipeline_filter" ;;
    gitlab:pipeline) path="pipelines?sha=${afters[$i]}&per_page=1" filter="$pipeline_filter" ;;
  esac
  out="$(forge_api "$i" "$path")" && printf '%s' "$out" | jq -r "$filter" 2>/dev/null && return 0
  printf '%s\n' "$out"
  return 1
}

poll_forge() {
  local i=$1 out state detail
  if ! out="$(forge_state "$i")"; then
    failures[i]=$((failures[i] + 1))
    [ "${failures[$i]}" -lt "$max_failures" ] && return 1
    printf 'unreadable %s\n%s\n' "${targets[$i]}" "$out"
    exit 1
  fi
  failures[i]=0
  read -r state detail <<<"$out"
  case "$state" in open | running | '') return 1 ;; esac
  printf 'settled %s %s\n' "${targets[$i]}" "$state"
  [ "${kinds[$i]}" = review ] && [ "$state" = merged ] && printf 'commit %s\n' "$detail"
  [ "${kinds[$i]}" = pipeline ] && printf 'url %s\n' "$detail"
  return 0
}

started="$(date +%s)"

while :; do
  for i in "${!targets[@]}"; do
    case "${kinds[$i]}" in
      agent | held) poll_agent "$i" && exit 0 ;;
      *) poll_forge "$i" && exit 0 ;;
    esac
  done
  if [ "$timeout" -gt 0 ] && [ $(($(date +%s) - started)) -ge "$timeout" ]; then
    echo timeout
    exit 3
  fi
  sleep "$interval"
done
