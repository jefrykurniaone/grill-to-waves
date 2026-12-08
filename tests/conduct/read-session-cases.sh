# shellcheck shell=bash

RS_CREATED=1796690000000
RS_FOLDER=/work/repo-a
RS_DIR=-work-repo-a
RS_SCREEN='  Wave 2 merged.
  orchestrate: waiting on executors
> '

rs_terminal() {
  jq -cn --argjson status "$1" --argjson reported "$2" --argjson foreground "$3" --argjson turn "$4" \
    --argjson changed "$5" --argjson created "$RS_CREATED" --arg folder "$RS_FOLDER" '
    {address: "t5", name: "repo-a", state: "live", argv: ["claude"], cwd: "/home/u", pid: 4100,
     foreground: {pid: $foreground, name: "claude", argv: ["claude"], cwd: $folder},
     reported: $reported, status: $status, status_ms: $changed, created_ms: $created, turn: $turn, labels: {}}'
}

rs_fixture() {
  jq -n --argjson terminal "$1" --arg screen "$RS_SCREEN" '{calls: [
    {program: "hc", args: ["get", "t5", "--json"], stdout: $terminal},
    {program: "hc", args: ["read", "t5", "--lines", "40"], stdout: $screen}]}' | fixture
}

rs_expect_screen_read() {
  printf 'status %s\nseq %s\ntranscript none\noutcome orchestrate: waiting on executors\nuser-turn-after unknown\nscreen\n%s\n' \
    "$1" "$2" "$RS_SCREEN" | expect_out
  printf 'hc get t5 --json\nhc read t5 --lines 40\n' | expect_calls
}

rs_case_status() {
  under_core
  rs_fixture "$(rs_terminal "{\"app\": \"claude-code\", \"state\": \"$1\"}" true 4100 7 "$((RS_CREATED + 9000))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_screen_read "$2" 7
}

rs_case_silent() {
  under_core
  turn_lines "$((RS_CREATED + 1000))" "Go" "orchestrate: done" | write_transcript "$RS_DIR/s1.jsonl" "$((RS_CREATED + 2000))"
  rs_fixture "$(rs_terminal null "$1" "$2" 3 "$((RS_CREATED + 2000))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_screen_read "$3" 3
}

rs_case_gone_missing() {
  under_core
  fixture <<'EOF'
{"calls": [{"program": "hc", "args": ["get", "t5", "--json"], "exit": 3,
  "stderr": {"error": {"kind": "not_found", "message": "no terminal \"t5\"", "hint": "see `hc ls --all`"}}}]}
EOF
  run_script read-session.sh t5
  expect_code 1
  expect_out <<'EOF'
gone t5
{"error":{"kind":"not_found","message":"no terminal \"t5\"","hint":"see `hc ls --all`"}}
EOF
  printf 'hc get t5 --json\n' | expect_calls
}

rs_case_gone_finished() {
  local terminal
  under_core
  terminal='{"address":"t5","state":"finished","reason":"exited","exit_code":0,"status":null,"turn":4}'
  jq -n --argjson terminal "$terminal" '{calls: [{program: "hc", args: ["get", "t5", "--json"], stdout: $terminal}]}' | fixture
  run_script read-session.sh t5
  expect_code 1
  printf 'gone t5\n%s\n' "$terminal" | expect_out
  printf 'hc get t5 --json\n' | expect_calls
}

rs_case_get_fails() {
  local answer
  under_core
  answer="$(jq -cn --arg kind "$2" '{error: {kind: $kind, message: "the core did not answer"}}')"
  jq -n --argjson code "$1" --arg answer "$answer" '{calls: [
    {program: "hc", args: ["get", "t5", "--json"], stderr: $answer, exit: $code},
    {program: "hc", args: ["read", "t5", "--lines", "40"], stderr: $answer, exit: $code}]}' | fixture
  run_script read-session.sh t5
  expect_code 0
  printf 'status unknown\nseq 0\ntranscript none\noutcome none\nuser-turn-after unknown\nscreen\n%s\n' "$answer" | expect_out
  printf 'hc get t5 --json\nhc read t5 --lines 40\n' | expect_calls
}

rs_settled_terminal() {
  rs_terminal '{"app": "claude-code", "state": "done"}' true 4100 "$1" "$2"
}

rs_expect_transcript_read() {
  printf 'status done\nseq %s\ntranscript %s\noutcome orchestrate: done - 2 tickets merged\nuser-turn-after no\nmessage\nAll merged.\n\norchestrate: done - 2 tickets merged\n' \
    "$1" "$(projects_dir)/$RS_DIR/$2" | expect_out
  printf 'hc get t5 --json\n' | expect_calls
}

rs_case_single_transcript() {
  under_core
  turn_lines "$((RS_CREATED - 7200000))" "Old" "orchestrate: stopped - old" \
    | write_transcript "$RS_DIR/s0.jsonl" "$((RS_CREATED - 3600000))"
  turn_lines "$((RS_CREATED + 60000))" "Run the map" $'All merged.\n\norchestrate: done - 2 tickets merged' \
    | write_transcript "$RS_DIR/s1.jsonl" "$((RS_CREATED + 120000))"
  turn_lines "$((RS_CREATED + 90000))" "Sub task" "orchestrate: stopped - subagent" \
    | write_transcript "$RS_DIR/s1/subagents/agent-a.jsonl" "$((RS_CREATED + 300000))"
  rs_fixture "$(rs_settled_terminal 4 "$((RS_CREATED + 121000))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_transcript_read 4 s1.jsonl
}

rs_case_windows_folder() {
  RS_FOLDER='C:\work\repo-a'
  RS_DIR=C--work-repo-a
  rs_case_single_transcript
}

rs_case_clear_then_turn() {
  under_core
  turn_lines "$((RS_CREATED + 10000))" "Run the map" "orchestrate: waiting on executors" \
    | write_transcript "$RS_DIR/s1.jsonl" "$((RS_CREATED + 200100))"
  turn_lines "$((RS_CREATED + 200000))" "Run the map again" $'All merged.\n\norchestrate: done - 2 tickets merged' \
    | write_transcript "$RS_DIR/s2.jsonl" "$((RS_CREATED + 500000))"
  rs_fixture "$(rs_settled_terminal 6 "$((RS_CREATED + 500500))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_transcript_read 6 s2.jsonl
}

rs_case_clear_just_now() {
  local cleared
  under_core
  cleared="$((RS_CREATED + 200000))"
  turn_lines "$((RS_CREATED + 10000))" "Run the map" "orchestrate: waiting on executors" \
    | write_transcript "$RS_DIR/s1.jsonl" "$((cleared + 100))"
  jq -cn --arg at "$(iso_of "$cleared")" \
    '{type: "user", message: {role: "user", content: "<command-name>/clear</command-name>"}, uuid: "c1", timestamp: $at}' \
    | write_transcript "$RS_DIR/s2.jsonl" "$((cleared + 50))"
  rs_fixture "$(rs_terminal '{"app": "claude-code", "state": "idle"}' true 4100 5 "$cleared")"
  run_script read-session.sh t5
  expect_code 0
  printf 'status idle\nseq 5\ntranscript %s\noutcome none\nuser-turn-after unknown\nmessage\n\n' \
    "$(projects_dir)/$RS_DIR/s2.jsonl" | expect_out
  printf 'hc get t5 --json\n' | expect_calls
}

rs_case_second_session() {
  under_core
  turn_lines "$((RS_CREATED + 60000))" "Run the map" "orchestrate: done - ours" \
    | write_transcript "$RS_DIR/s1.jsonl" "$((RS_CREATED + 600000))"
  turn_lines "$((RS_CREATED + 300000))" "Fix a typo" "orchestrate: done - theirs" \
    | write_transcript "$RS_DIR/s2.jsonl" "$((RS_CREATED + 590000))"
  rs_fixture "$(rs_settled_terminal 8 "$((RS_CREATED + 600500))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_screen_read 'done' 8
}

rs_case_later_session() {
  under_core
  turn_lines "$((RS_CREATED + 60000))" "Run the map" "orchestrate: done - ours" \
    | write_transcript "$RS_DIR/s1.jsonl" "$((RS_CREATED + 120000))"
  turn_lines "$((RS_CREATED + 900000))" "Fix a typo" "orchestrate: done - theirs" \
    | write_transcript "$RS_DIR/s2.jsonl" "$((RS_CREATED + 960000))"
  rs_fixture "$(rs_settled_terminal 2 "$((RS_CREATED + 121000))")"
  run_script read-session.sh t5
  expect_code 0
  rs_expect_screen_read 'done' 2
}

rs_case_tui() {
  local session=0a8c2a5e-7f7e-4c55-9d1e-2b6f3c1d9e01
  under_tui
  case "$1" in
    nested) under_core t9 ;;
    multiplexer)
      under_core t9
      export TERM_PROGRAM=tmux
      ;;
  esac
  turn_lines "$((RS_CREATED + 60000))" "Run the map" $'All merged.\n\norchestrate: done - 2 tickets merged' \
    | write_transcript "$RS_DIR/$session.jsonl" "$((RS_CREATED + 120000))"
  jq -n --arg session "$session" '{calls: [{program: "herdr", args: ["agent", "get", "repo-a"], stdout: {result: {agent: {
    agent: "claude", agent_status: "done", state_change_seq: 9, agent_session: {kind: "id", value: $session}}}}}]}' | fixture
  run_script read-session.sh repo-a
  expect_code 0
  printf 'status done\nseq 9\ntranscript %s\noutcome orchestrate: done - 2 tickets merged\nuser-turn-after no\nmessage\nAll merged.\n\norchestrate: done - 2 tickets merged\n' \
    "$(projects_dir)/$RS_DIR/$session.jsonl" | expect_out
  printf 'herdr agent get repo-a\n' | expect_calls
}

run_case "read-session, herdr-core: working reads as working, seq from turn" rs_case_status working working
run_case "read-session, herdr-core: blocked reads as blocked, with the screen" rs_case_status blocked blocked
run_case "read-session, herdr-core: idle reads as idle" rs_case_status idle idle
run_case "read-session, herdr-core: done reads as done" rs_case_status 'done' 'done'
run_case "read-session, herdr-core: error reads as done" rs_case_status error 'done'
run_case "read-session, herdr-core: a status word outside the five reads as unknown" rs_case_status paused unknown
run_case "read-session, herdr-core: a shell back at its prompt after a report holds no agent" rs_case_silent true 4100 no-agent
run_case "read-session, herdr-core: a silent direct program reads as unknown, never as no agent" rs_case_silent false 4100 unknown
run_case "read-session, herdr-core: a silent program under the shell reads as unknown" rs_case_silent true 4200 unknown
run_case "read-session, herdr-core: a terminal that does not exist is gone" rs_case_gone_missing
run_case "read-session, herdr-core: a finished terminal is gone" rs_case_gone_finished
run_case "read-session, herdr-core: any other failed hc get reads as unknown, never gone" rs_case_get_fails 1 unavailable
run_case "read-session, herdr-core: exit 3 of another kind is not not_found, so unknown" rs_case_get_fails 3 machine_unknown
run_case "read-session, herdr-core: the one transcript of the folder, older and subagent files aside" rs_case_single_transcript
run_case "read-session, herdr-core: a drive-letter folder maps to its C-- project directory" rs_case_windows_folder
run_case "read-session, herdr-core: a /clear and a turn after it is not ambiguous" rs_case_clear_then_turn
run_case "read-session, herdr-core: a /clear just made is not ambiguous" rs_case_clear_just_now
run_case "read-session, herdr-core: a second session writing during the turn falls back to the screen" rs_case_second_session
run_case "read-session, herdr-core: a session begun after this one settled falls back to the screen" rs_case_later_session
run_case "read-session, herdr TUI: a settled session reads as before" rs_case_tui alone
run_case "read-session, herdr TUI: the TUI wins inside a herdr-core terminal" rs_case_tui nested
run_case "read-session, herdr TUI: a multiplexer inside a TUI pane, inside the app, reads the TUI" rs_case_tui multiplexer
