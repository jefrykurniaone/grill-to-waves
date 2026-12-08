# shellcheck shell=bash

OS_SPACE=sp-1
OS_TAB=tab-7
OS_AGENT_ARGS=(--dangerously-skip-permissions --effort high)
OS_LS_CALL='hc ls --json --label herdr.tab=tab-7'

os_setup() {
  OS_ROOT="$HOME/repos/Portal"
  mkdir -p "$OS_ROOT"
}

os_slot() {
  jq -cn --arg address "$1" --arg name "$2" --arg space "$OS_SPACE" --arg tab "$OS_TAB" \
    '{address: $address, name: $name, state: "live", labels: {"herdr.space": $space, "herdr.tab": $tab, "conduct.slot": $name}}'
}

os_terminal() {
  jq -cn --arg address "$1" --argjson status "$2" --argjson turn "$3" \
    '{address: $address, state: "live", status: $status, turn: $turn, labels: {}}'
}

os_run_args() {
  jq -cn --arg name "$1" --arg root "$OS_ROOT" --arg space "$OS_SPACE" --arg tab "$OS_TAB" \
    --argjson extra "$(printf '%s\n' "${OS_AGENT_ARGS[@]}" | jq -R . | jq -cs .)" '
    ["run", "--bg", "--json", "--name", $name, "--cwd", $root, "--outlive-parent", "--no-notify",
     "--label", "herdr.space=\($space)", "--label", "herdr.tab=\($tab)", "--label", "conduct.slot=Portal", "claude"] + $extra'
}

os_run_call() {
  printf 'hc run --bg --json --name %s --cwd %s --outlive-parent --no-notify --label herdr.space=%s --label herdr.tab=%s --label conduct.slot=Portal claude %s\n' \
    "$1" "$OS_ROOT" "$OS_SPACE" "$OS_TAB" "${OS_AGENT_ARGS[*]}"
}

os_conductor_entry() {
  jq -cn --arg space "$OS_SPACE" --arg tab "$OS_TAB" --argjson labels "$1" \
    '{program: "hc", args: ["get", "t1", "--json"], stdout: {address: "t1", state: "live", labels: $labels}}'
}

os_fixture() {
  local labels
  labels="$(jq -cn --arg space "$OS_SPACE" --arg tab "$OS_TAB" '{"herdr.space": $space, "herdr.tab": $tab}')"
  jq -n --argjson conductor "$(os_conductor_entry "$labels")" --argjson terminals "$1" --argjson extra "$2" '
    def listed: del(.labels, .gone, .custom) + {agent: "claude-code", cwd: "/work", status: "idle", turn: 1, where: "tab-7"};
    def get_call:
      if .gone then {program: "hc", args: ["get", .address, "--json"], exit: 3,
        stderr: {error: {kind: "not_found", message: "no terminal \(.address)"}}}
      else {program: "hc", args: ["get", .address, "--json"], stdout: del(.custom)} end;
    {calls: ([$conductor,
      {program: "hc", args: ["ls", "--json", "--label", "herdr.tab=tab-7"],
       stdout: {terminals: ($terminals | map(listed)), hidden_finished: 0}}]
      + $extra + ($terminals | map(select(.custom | not) | get_call)))}' | fixture
}

os_start_entries() {
  jq -cn --argjson args "$(os_run_args "$1")" --arg address "$2" --argjson terminal "$3" \
    '[{program: "hc", args: $args, stdout: {address: $address}}, {program: "hc", args: ["get", $address, "--json"], stdout: $terminal}]'
}

os_open() {
  under_core
  os_setup
  run_script open-slot.sh "$@" Portal "$OS_ROOT" -- "${OS_AGENT_ARGS[@]}"
}

os_case_first_slot() {
  under_core
  os_setup
  os_fixture '[]' "$(os_start_entries portal t5 "$(os_terminal t5 '{"app": "claude-code", "state": "idle"}' 2)")"
  os_open
  expect_code 0
  printf 'pane t5\nsession portal\nseq 2\n' | expect_out
  printf 'hc get t1 --json\n%s\n%s\nhc get t5 --json\n' "$OS_LS_CALL" "$(os_run_call portal)" | expect_calls
}

os_case_name_clash() {
  local taken
  under_core
  os_setup
  taken='{"error": {"kind": "name_taken", "message": "the name portal is taken"}}'
  os_fixture "$(os_slot t3 other | jq -cs .)" "$(jq -cn --argjson first "$(os_run_args portal)" --argjson second "$(os_run_args portal-2)" \
    --argjson terminal "$(os_terminal t6 '{"app": "claude-code", "state": "idle"}' 0)" --argjson taken "$taken" '
    [{program: "hc", args: $first, stderr: $taken, exit: 1},
     {program: "hc", args: $second, stdout: {address: "t6"}},
     {program: "hc", args: ["get", "t6", "--json"], stdout: $terminal}]')"
  os_open
  expect_code 0
  printf 'pane t6\nsession portal-2\nseq 0\n' | expect_out
  printf 'hc get t1 --json\n%s\nhc get t3 --json\n%s\n%s\nhc get t6 --json\n' "$OS_LS_CALL" "$(os_run_call portal)" "$(os_run_call portal-2)" | expect_calls
}

os_three_slots() {
  jq -cn --argjson a "$(os_slot t3 alpha)" --argjson b "$(os_slot t4 beta)" --argjson c "$(os_slot t5 gamma)" \
    --argjson shell '{"address": "t8", "state": "live", "labels": {"herdr.tab": "tab-7"}}' \
    '[$a, $b, $shell, $c]'
}

os_slot_gets() {
  printf 'hc get t3 --json\nhc get t4 --json\nhc get t8 --json\nhc get t5 --json\n'
}

os_case_three_refused() {
  under_core
  os_setup
  os_fixture "$(os_three_slots)" '[]'
  os_open
  expect_code 3
  printf 'refused: the tab already holds 3 slots\n' | expect_file "$CASE_DIR/stderr" stderr
  printf 'hc get t1 --json\n%s\n%s\n' "$OS_LS_CALL" "$(os_slot_gets)" | expect_calls
}

os_case_replace() {
  local finishing
  under_core
  os_setup
  finishing="$(jq -cn --argjson slot "$(os_slot t4 beta)" '{program: "hc", args: ["get", "t4", "--json"], replies: [
    {stdout: $slot}, {stdout: {address: "t4", state: "live"}}, {stdout: {address: "t4", state: "finished"}}]}')"
  os_fixture "$(os_three_slots | jq -c 'map(if .address == "t4" then . + {custom: true} else . end)')" "$(jq -cn --argjson finishing "$finishing" --argjson start "$(os_start_entries portal t9 "$(os_terminal t9 '{"app": "claude-code", "state": "idle"}' 1)")" '
    [{program: "hc", args: ["kill", "t4"], stdout: {stopped: true}}, $finishing, {program: "hc", args: ["rm", "t4"], stdout: {removed: "t4"}}] + $start')"
  os_open --replace "$1"
  expect_code 0
  printf 'pane t9\nsession portal\nseq 1\n' | expect_out
  printf 'hc get t1 --json\n%s\n%s\nhc kill t4\nhc get t4 --json\nhc get t4 --json\nhc rm t4\n%s\nhc get t9 --json\n' \
    "$OS_LS_CALL" "$(os_slot_gets)" "$(os_run_call portal)" | expect_calls
}

os_case_replace_not_slot() {
  under_core
  os_setup
  os_fixture "$(os_three_slots)" '[]'
  os_open --replace t8
  expect_code 3
  printf "refused: 't8' is not a conduct.slot terminal of this tab\n" | expect_file "$CASE_DIR/stderr" stderr
  printf 'hc get t1 --json\n%s\n%s\n' "$OS_LS_CALL" "$(os_slot_gets)" | expect_calls
}

os_case_vanished() {
  under_core
  os_setup
  os_fixture "$(jq -cn --argjson slot "$(os_slot t3 alpha)" '[$slot, {address: "t4", state: "live", gone: true}]')" \
    "$(os_start_entries portal t5 "$(os_terminal t5 '{"app": "claude-code", "state": "idle"}' 0)")"
  os_open
  expect_code 0
  printf 'pane t5\nsession portal\nseq 0\n' | expect_out
  printf 'hc get t1 --json\n%s\nhc get t3 --json\nhc get t4 --json\n%s\nhc get t5 --json\n' "$OS_LS_CALL" "$(os_run_call portal)" | expect_calls
}

os_case_dialog() {
  local blocked
  under_core
  os_setup
  blocked='{"app": "claude-code", "state": "blocked", "kind": "permission", "msg": "trust this folder"}'
  os_fixture '[]' "$(os_start_entries portal t5 "$(os_terminal t5 "$blocked" 1)")"
  os_open
  expect_code 4
  printf 'pane t5\nsession portal\nseq 1\nnot-ready\npermission: trust this folder\n' | expect_out
  printf 'hc get t1 --json\n%s\n%s\nhc get t5 --json\n' "$OS_LS_CALL" "$(os_run_call portal)" | expect_calls
}

os_case_status_later() {
  local waiting
  under_core
  os_setup
  waiting="$(jq -cn '{program: "hc", args: ["get", "t5", "--json"], replies: [
    {stdout: {address: "t5", state: "live", status: null, turn: 0}},
    {stdout: {address: "t5", state: "live", status: {state: "idle"}, turn: 0}}]}')"
  os_fixture '[]' "$(jq -cn --argjson args "$(os_run_args portal)" --argjson waiting "$waiting" \
    '[{program: "hc", args: $args, stdout: {address: "t5"}}, $waiting]')"
  os_open
  expect_code 0
  printf 'pane t5\nsession portal\nseq 0\n' | expect_out
  printf 'hc get t1 --json\n%s\n%s\nhc get t5 --json\nhc get t5 --json\n' "$OS_LS_CALL" "$(os_run_call portal)" | expect_calls
}

os_case_hc_fails() {
  local failure
  under_core
  os_setup
  failure='{"error":{"kind":"spawn_failed","message":"no such program"}}'
  os_fixture '[]' "$(jq -cn --argjson args "$(os_run_args portal)" --arg failure "$failure" '[{program: "hc", args: $args, stderr: $failure, exit: 1}]')"
  os_open
  expect_code 1
  printf '%s\n' "$failure" | expect_file "$CASE_DIR/stderr" stderr
  printf 'hc get t1 --json\n%s\n%s\n' "$OS_LS_CALL" "$(os_run_call portal)" | expect_calls
}

os_case_no_labels() {
  under_core
  os_setup
  jq -n --argjson conductor "$(os_conductor_entry '{}')" '{calls: [$conductor]}' | fixture
  os_open
  expect_code 2
  grep -q 'carries no herdr.space and herdr.tab labels' "$CASE_DIR/stderr" || fail "stderr names no reason: $(cat "$CASE_DIR/stderr")"
  printf 'hc get t1 --json\n' | expect_calls
}

os_case_tui() {
  local root
  under_tui
  [ "$1" != nested ] || under_core t9
  export HERDR_PANE_ID=p1
  root="$HOME/repos/Portal"
  mkdir -p "$root"
  jq -n --arg root "$root" '{calls: [
    {program: "herdr", args: ["pane", "get", "p1"], stdout: {result: {pane: {tab_id: "w1:1", workspace_id: "w1"}}}},
    {program: "herdr", args: ["pane", "layout", "--pane", "p1"], stdout: {result: {layout: {area: {width: 200},
      panes: [{pane_id: "p1", rect: {x: 0, y: 0, width: 200, height: 50}}]}}}},
    {program: "herdr", args: ["pane", "split", "p1", "--direction", "right", "--ratio", "0.5", "--cwd", $root, "--no-focus"],
      stdout: {result: {pane: {pane_id: "p2"}}}},
    {program: "herdr", args: ["pane", "rename", "p2", "conduct:Portal"], stdout: {result: {}}},
    {program: "herdr", args: ["agent", "list"], stdout: {result: {agents: []}}},
    {program: "herdr", args: ["agent", "start", "portal", "--kind", "claude", "--pane", "p2", "--", "--effort", "high"], stdout: {result: {}}},
    {program: "herdr", args: ["agent", "get", "portal"], stdout: {result: {agent: {state_change_seq: 3}}}}]}' | fixture
  run_script open-slot.sh Portal "$root" -- --effort high
  expect_code 0
  printf 'pane p2\nsession portal\nseq 3\n' | expect_out
  printf 'herdr pane get p1\nherdr pane layout --pane p1\nherdr pane split p1 --direction right --ratio 0.5 --cwd %s --no-focus\nherdr pane rename p2 conduct:Portal\nherdr agent list\nherdr agent start portal --kind claude --pane p2 -- --effort high\nherdr agent get portal\n' \
    "$root" | expect_calls
}

run_case "open-slot, herdr-core: a first slot is one background hc run with every option before the program" os_case_first_slot
run_case "open-slot, herdr-core: a name clash gets the -2 suffix" os_case_name_clash
run_case "open-slot, herdr-core: three slots in the tab are refused, counted by the conduct.slot label" os_case_three_refused
run_case "open-slot, herdr-core: --replace by name kills the slot, waits for it to finish, removes it, then opens the new one" os_case_replace beta
run_case "open-slot, herdr-core: --replace by address does the same" os_case_replace t4
run_case "open-slot, herdr-core: a terminal that vanished between hc ls and hc get is not a slot" os_case_vanished
run_case "open-slot, herdr-core: --replace refuses a terminal that is not a slot" os_case_replace_not_slot
run_case "open-slot, herdr-core: a dialog at start exits 4 with the reported kind and message" os_case_dialog
run_case "open-slot, herdr-core: the first reported status is waited for, then the seq is read" os_case_status_later
run_case "open-slot, herdr-core: a failing hc run exits 1 with the core's error on stderr" os_case_hc_fails
run_case "open-slot, herdr-core: a conductor terminal without the space and tab labels exits 2" os_case_no_labels
run_case "open-slot, herdr TUI: a first slot opens as before" os_case_tui alone
run_case "open-slot, herdr TUI: the TUI wins inside a herdr-core terminal" os_case_tui nested
