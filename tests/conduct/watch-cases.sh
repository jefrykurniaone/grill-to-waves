# shellcheck shell=bash

WC_GET='hc get t5 --json'
WC_READ='hc read t5 --lines 25'
WC_SCREEN_PAUSED='  Wave 2 merged.
  orchestrate: waiting on executors
> '
WC_SCREEN_DONE='  All merged.
  orchestrate: done - 2 tickets merged
> '
WC_FAST=(--interval 1 --timeout 20)
WC_PULL='gh api --hostname github.com repos/acme/widgets/pulls/7'
WC_HINT='Tip: gh event listen waits for the pull request. Events carry no details; read the pull request.'

wc_terminal() {
  jq -cn --arg state "$1" --argjson turn "$2" '
    {address: "t5", name: "repo-a", state: "live", argv: ["claude"], cwd: "/work/repo-a", pid: 4100,
     foreground: {pid: 4100, name: "claude", argv: ["claude"], cwd: "/work/repo-a"},
     reported: true, status: {app: "claude-code", state: $state}, status_ms: 1796690009000,
     created_ms: 1796690000000, turn: $turn, labels: {}}'
}

wc_replies() { jq -cn '$ARGS.positional | map({stdout: .})' --args "$@"; }

wc_fixture() {
  jq -n --argjson gets "$1" --argjson reads "${2:-[]}" '{calls: [
    {program: "hc", args: ["get", "t5", "--json"], replies: $gets},
    {program: "hc", args: ["read", "t5", "--lines", "25"], replies: ($reads + [{stdout: ""}])}]}' | fixture
}

wc_expect_calls() {
  local call
  for call in "$@"; do printf '%s\n' "$call"; done | expect_calls
}

wc_case_already_settled() {
  local terminal
  under_core
  terminal="$(wc_terminal idle 5)"
  wc_fixture "$(wc_replies "$terminal")" "$(wc_replies "$WC_SCREEN_DONE")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 idle\n%s\n' "$terminal" | expect_out
  wc_expect_calls "$WC_GET" "$WC_READ"
}

wc_case_error_settles_as_done() {
  local terminal
  under_core
  terminal="$(wc_terminal error 5)"
  wc_fixture "$(wc_replies "$terminal")" "$(wc_replies "$WC_SCREEN_DONE")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 done\n%s\n' "$terminal" | expect_out
  wc_expect_calls "$WC_GET" "$WC_READ"
}

wc_case_working_not_settled() {
  local blocked
  under_core
  blocked="$(wc_terminal blocked 6)"
  wc_fixture "$(wc_replies "$(wc_terminal working 6)" "$(wc_terminal working 6)" "$blocked")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 blocked\n%s\n' "$blocked" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_GET"
}

wc_case_turn_not_above() {
  local settled
  under_core
  settled="$(wc_terminal 'done' 5)"
  wc_fixture "$(wc_replies "$(wc_terminal 'done' 4)" "$settled")" "$(wc_replies "$WC_SCREEN_DONE")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 done\n%s\n' "$settled" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_READ"
}

wc_case_timeout() {
  under_core
  wc_fixture "$(wc_replies "$(wc_terminal working 6)")"
  run_script watch.sh --interval 1 --timeout 1 t5:4
  expect_code 3
  printf 'timeout\n' | expect_out
}

wc_case_held() {
  local changed
  under_core
  changed="$(wc_terminal working 4)"
  wc_fixture "$(wc_replies "$(wc_terminal idle 4)" "$(wc_terminal idle 4)" "$changed")"
  run_script watch.sh "${WC_FAST[@]}" t5:4:held
  expect_code 0
  printf 'settled t5 working\n%s\n' "$changed" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_GET"
}

wc_case_held_turn() {
  local changed
  under_core
  changed="$(wc_terminal idle 5)"
  wc_fixture "$(wc_replies "$(wc_terminal idle 4)" "$changed")"
  run_script watch.sh "${WC_FAST[@]}" t5:4:held
  expect_code 0
  printf 'settled t5 idle\n%s\n' "$changed" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET"
}

wc_case_held_turn_above() {
  local settled
  under_core
  settled="$(wc_terminal idle 5)"
  wc_fixture "$(wc_replies "$settled")"
  run_script watch.sh "${WC_FAST[@]}" t5:4:held
  expect_code 0
  printf 'settled t5 idle\n%s\n' "$settled" | expect_out
  wc_expect_calls "$WC_GET"
}

wc_case_blocked_answered() {
  local answered
  under_core
  answered="$(wc_terminal idle 4)"
  wc_fixture "$(wc_replies "$(wc_terminal blocked 4)" "$(wc_terminal blocked 4)" "$answered")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 idle\n%s\n' "$answered" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_GET"
}

wc_case_blocked_to_working() {
  local settled
  under_core
  settled="$(wc_terminal 'done' 5)"
  wc_fixture "$(wc_replies "$(wc_terminal blocked 4)" "$(wc_terminal working 4)" "$settled")" \
    "$(wc_replies "$WC_SCREEN_DONE")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 done\n%s\n' "$settled" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_GET" "$WC_READ"
}

wc_case_gone_missing() {
  under_core
  fixture <<'EOF2'
{"calls": [{"program": "hc", "args": ["get", "t5", "--json"], "exit": 3,
  "stderr": {"error": {"kind": "not_found", "message": "no terminal \"t5\"", "hint": "see `hc ls --all`"}}}]}
EOF2
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 1
  expect_out <<'EOF2'
gone t5
{"error":{"kind":"not_found","message":"no terminal \"t5\"","hint":"see `hc ls --all`"}}
EOF2
  wc_expect_calls "$WC_GET"
}

wc_case_gone_finished() {
  local terminal
  under_core
  terminal='{"address":"t5","state":"finished","reason":"exited","exit_code":0,"status":null,"turn":9}'
  wc_fixture "$(wc_replies "$terminal")"
  run_script watch.sh "${WC_FAST[@]}" t5:4:held
  expect_code 1
  printf 'gone t5\n%s\n' "$terminal" | expect_out
  wc_expect_calls "$WC_GET"
}

wc_case_get_fails() {
  local blocked
  under_core
  blocked="$(wc_terminal blocked 5)"
  jq -n --arg blocked "$blocked" '{calls: [{program: "hc", args: ["get", "t5", "--json"], replies: [
    {stderr: {error: {kind: "unavailable", message: "the core did not answer"}}, exit: 1},
    {stderr: {error: {kind: "machine_unknown", message: "no such machine"}}, exit: 3},
    {stdout: $blocked}]}]}' | fixture
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 blocked\n%s\n' "$blocked" | expect_out
  wc_expect_calls "$WC_GET" "$WC_GET" "$WC_GET"
}

wc_case_get_stderr_beside_answer() {
  local settled
  under_core
  settled="$(wc_terminal idle 5)"
  jq -n --arg settled "$settled" --arg hint "$WC_HINT" --arg screen "$WC_SCREEN_DONE" '{calls: [
    {program: "hc", args: ["get", "t5", "--json"], stdout: $settled, stderr: $hint},
    {program: "hc", args: ["read", "t5", "--lines", "25"], stdout: $screen}]}' | fixture
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 idle\n%s\n' "$settled" | expect_out
  wc_expect_calls "$WC_GET" "$WC_READ"
}

wc_repo() {
  git init -q "$CASE_DIR/repo"
  git -C "$CASE_DIR/repo" remote add origin https://github.com/acme/widgets.git
  printf '%s!7' "$CASE_DIR/repo"
}

wc_pull_fixture() {
  jq -n --argjson replies "$1" '{calls: [
    {program: "gh", args: ["api", "--hostname", "github.com", "repos/acme/widgets/pulls/7"], replies: $replies}]}' | fixture
}

wc_case_forge_hint() {
  local target
  target="$(wc_repo)"
  wc_pull_fixture "$(jq -cn --arg hint "$WC_HINT" '[
    {stdout: "{\"state\":\"open\",\"merged\":false}", stderr: $hint},
    {stdout: "{\"state\":\"closed\",\"merged\":true,\"merge_commit_sha\":\"abc123\"}", stderr: $hint}]')"
  run_script watch.sh "${WC_FAST[@]}" "$target"
  expect_code 0
  printf 'settled %s merged\ncommit abc123\n' "$target" | expect_out
  wc_expect_calls "$WC_PULL" "$WC_PULL"
}

wc_case_forge_unreadable() {
  local target
  target="$(wc_repo)"
  wc_pull_fixture '[{"stdout": "{\"message\":\"Not Found\",\"status\":\"404\"}", "stderr": "gh: Not Found (HTTP 404)", "exit": 1}]'
  run_script watch.sh "${WC_FAST[@]}" "$target"
  expect_code 1
  printf 'unreadable %s\n{"message":"Not Found","status":"404"}\ngh: Not Found (HTTP 404)\n' "$target" | expect_out
  wc_expect_calls "$WC_PULL" "$WC_PULL" "$WC_PULL"
}

wc_case_paused() {
  local settled
  under_core
  settled="$(wc_terminal 'done' 7)"
  wc_fixture "$(wc_replies "$(wc_terminal idle 5)" "$(wc_terminal idle 5)" "$(wc_terminal 'done' 6)" "$settled")" \
    "$(wc_replies "$WC_SCREEN_PAUSED" "$WC_SCREEN_PAUSED" "$WC_SCREEN_DONE")"
  run_script watch.sh "${WC_FAST[@]}" t5:4
  expect_code 0
  printf 'settled t5 done\n%s\n' "$settled" | expect_out
  wc_expect_calls "$WC_GET" "$WC_READ" "$WC_GET" "$WC_GET" "$WC_READ" "$WC_GET" "$WC_READ"
}

wc_case_tui() {
  local agent='{"result":{"agent":{"agent":"claude","agent_status":"done","state_change_seq":9}}}'
  under_tui
  [ -z "${1:-}" ] || under_core t9
  jq -n --argjson agent "$agent" --arg screen "$WC_SCREEN_DONE" '{calls: [
    {program: "herdr", args: ["agent", "get", "repo-a"], stdout: $agent},
    {program: "herdr", argsPrefix: ["agent", "read", "repo-a"], stdout: $screen}]}' | fixture
  run_script watch.sh "${WC_FAST[@]}" repo-a:8
  expect_code 0
  printf 'settled repo-a done\n%s\n' "$agent" | expect_out
  wc_expect_calls 'herdr agent get repo-a' 'herdr agent read repo-a --source recent-unwrapped --lines 25'
}

run_case "watch, herdr-core: a session at a turn above its seq, idle, settles at once" wc_case_already_settled
run_case "watch, herdr-core: error settles as done" wc_case_error_settles_as_done
run_case "watch, herdr-core: a working session at a higher turn does not settle" wc_case_working_not_settled
run_case "watch, herdr-core: a turn not above the seq does not settle" wc_case_turn_not_above
run_case "watch, herdr-core: a session that never settles times out with exit 3" wc_case_timeout
run_case "watch, herdr-core: a held target settles on a status change, not on its first poll" wc_case_held
run_case "watch, herdr-core: a held target settles on a turn change" wc_case_held_turn
run_case "watch, herdr-core: a held target whose turn is already above its seq settles at once" wc_case_held_turn_above
run_case "watch, herdr-core: a target first polled blocked settles when the dialog is answered without a turn" \
  wc_case_blocked_answered
run_case "watch, herdr-core: a target first polled blocked does not settle on working" wc_case_blocked_to_working
run_case "watch, herdr-core: a terminal that does not exist is gone" wc_case_gone_missing
run_case "watch, herdr-core: a finished terminal is gone" wc_case_gone_finished
run_case "watch, herdr-core: a failed hc get is no reading, never gone, and polling goes on" wc_case_get_fails
run_case "watch, herdr-core: what hc get writes to stderr beside a good answer is not parsed" \
  wc_case_get_stderr_beside_answer
run_case "watch, herdr-core: the pause line is waited through, and the turn becomes the baseline" wc_case_paused
run_case "watch, herdr TUI: a session past its seq settles as before" wc_case_tui
run_case "watch, herdr TUI: the TUI wins inside a herdr-core terminal" wc_case_tui nested
run_case "watch, GitHub: a hint gh api writes to stderr beside a good answer is not parsed" wc_case_forge_hint
run_case "watch, GitHub: a failed gh api read three times is unreadable, with gh's error" wc_case_forge_unreadable
