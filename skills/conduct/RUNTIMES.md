# Runtimes

`/conduct`'s stages ([SKILL.md](SKILL.md)) name acts: open a slot, start a session, prompt it, send
keys, read it, list sessions, end a slot and create a tab. This file gives each act's command under
the two herdr runtimes: the **herdr TUI**, and **herdr-core**, the herdr app's runtime, whose CLI is
`hc`. Stage 0 picks the runtime by the rule `/orchestrate` Stage 1, *The runtime*, states, and a
conductor drives only sessions of the runtime it runs under.

`<name>` is a session's name (Stage 3, step 1) and `<pane>` the pane it runs in: a herdr pane id
under the TUI, a terminal address such as `t7` under herdr-core. `<root>` is the folder the session
runs in: a repository's root, or the folder a side task works in. The three helper scripts choose
the runtime themselves and print the same lines with the same exit codes under both, so their calls
stay in SKILL.md and this table names them only.

| Act | herdr TUI | herdr-core |
|---|---|---|
| **Read the guide** (Stage 0) | the Skill tool for `herdr`; where that skill is not installed, `herdr --skill` | `hc --skill`, and `herdr-app --skill` for the layout commands, in place of the `herdr` skill |
| **Your own place** | your pane, `HERDR_PANE_ID`, its tab and its workspace | your terminal, `HC_TERMINAL_ID`, and the `herdr.space` and `herdr.tab` labels in `hc get "$HC_TERMINAL_ID" --json`: your space and your tab |
| **List panes** (Stage 1, step 3) | `herdr pane list` in every workspace; a pane's folder is its cwd | `hc ls --json` for every live terminal, then `hc get <pane> --json` for each: a pane shown in the app carries a `herdr.space` label, and its folder is `foreground.cwd`, or `cwd`, where it started, without one |
| **Read a pane** (Stage 1, step 4) | `herdr agent get <pane>` | `hc get <pane> --json`, read by `/orchestrate`'s CLAIMS.md, *A pane read under herdr-core* |
| **Find your slots** (Stage 3) | the panes of your tab labelled `conduct:<folder>` | `hc ls --json --label herdr.tab=<your tab>`, then each one's `labels` in `hc get <pane> --json`: a slot carries `conduct.slot=<folder>` |
| **Open a slot** | `open-slot` (Stage 3, *The slots*): splits your tab for its 2x2 grid, labels the pane and starts the session with `herdr agent start` | `open-slot`, the same call: one `hc run` as *Start a session* gives it, with `--label herdr.tab=<your tab>` and `--label conduct.slot=<folder>`; the app chooses the split |
| **End a slot** | `open-slot --replace <pane>` closes the pane, which ends its session at once | `open-slot --replace <pane>`: `hc kill <pane>`, then `hc rm <pane>` once it has finished |
| **Create a tab** | `herdr tab create --cwd <root> --label <label> --no-focus`; under `+ tabs`, in your own workspace | no command of its own: the session's start labels it with a new tab id (*Slots and tabs under herdr-core*), which makes an unnamed tab in your space, then `herdr-app do tab.rename --id <tab id> --name <label>` where the app answers |
| **Start a session** in a pane with none | `herdr agent start <name> --kind <host> --pane <pane>`, the agent arguments after `--` | into a new tab only, never inside an existing terminal: `hc run --bg --json --name <name> --cwd <root> --outlive-parent --no-notify --label herdr.space=<your space> --label herdr.tab=<new tab id> claude <agent arguments>`; the JSON it prints names its address |
| **Prompt**: a launch line, a command line, `/clear`, `/compact`, `/model` or `/effort` | `herdr agent prompt <name> '<text>'` | to a session that reads `idle`: `env -u HC_TERMINAL_ID -u HC_SCOPE hc send --if idle <name> '<text>'`; to one that reads `done`, the same without `--if idle` (*Sending under herdr-core*); never `--force` |
| **Prompt and wait**: the one `/compact` | `herdr agent prompt <name> '/compact' --wait` | `env -u HC_TERMINAL_ID -u HC_SCOPE hc send --if idle --wait <name> '/compact'`, without `--if idle` to a session that reads `done` |
| **Relay text**: the user's verbatim words | `herdr agent prompt <name> '<text>'` | `env -u HC_TERMINAL_ID -u HC_SCOPE hc send <name> '<text>'`; into a `blocked` session whose dialog asks for text, and only there, `env -u HC_TERMINAL_ID -u HC_SCOPE hc send --force <name> '<text>'` |
| **Send keys**: a dialog choice | `herdr agent send-keys <name> <key>...` | `hc keys <name> <key>...` |
| **Read the screen** | `herdr agent read <name> --source visible` | `hc read <name>`: the visible screen, and `--lines <n>` adds that much history |
| **Read a session** | `read-session` (Stage 4, *Reading a session*) | the same call (*Reading under herdr-core*) |
| **List sessions** (Stage 5) | `herdr agent list` | `hc ls` |
| **Watch** | `watch` (Stage 3, *There is one watcher*): a session's seq is its `state_change_seq` | the same call: a session's seq is its `turn`. A `<name>:<seq>` target whose first poll reads `blocked` also settles at the first poll that reads `idle`, `done`, `unknown` or `no-agent` at that turn, and a `:held` target settles at once where the turn is already above its seq (*Reading under herdr-core*). A change made without a turn between your read and the first poll is not seen: such a target waits for a later change or the hour's timeout |
| **A dialog at start** | `agent_not_ready`, or `open-slot`'s exit 4 | `open-slot`'s exit 4, `not-ready` with the reported kind and message, or a session that reads `blocked` after its start |

## Starting a session under herdr-core

- **Options go before the program.** Every `hc run` option comes before `claude`: anything after the
  program passes to Claude Code, which exits on an option it does not know. The agent arguments
  follow the program: `--dangerously-skip-permissions` under `+ bypass`, `--effort <level>` under
  `+ effort`, and a command's `--model <model>` and `--effort <level>`.
- **`--bg`** returns at once. Without it the session's whole screen streams into your output.
- **`--outlive-parent`** keeps the session your child while it keeps running when your own program
  ends: ending or restarting the conductor never ends a repository's orchestrator. Without it a
  child ends with its parent.
- **`--no-notify`**, because herdr-core types a note into the parent's conversation only when a
  child exits or cannot report (`hc --skill`: blocked, error, exited), never when a turn ends. Such
  a note cannot replace the watcher, which settles on a turn's end, and it would start a turn in
  you, carrying `<hc>` text that is not the user's.
- **The three labels.** `herdr.space=<your space>` and `herdr.tab=<a tab id>` place the session in
  the app: your own tab for a slot, a new tab id for a tab of its own. `conduct.slot=<folder>` tags a
  slot, so you find it again after a compact or a clear; a session in a tab of its own carries no
  slot label. No app window is needed: the core keeps the labels, and every app that shows that
  space, the laptop's viewing this machine included, lays them out.
- **Names** allow `a-z 0-9 - _ .`, 1 to 32 characters, and are unique among live terminals. The
  naming rule (Stage 3, step 1) always yields one, and a name taken by a live terminal gets its
  `-2` suffix, then `-3`.
- **Claude Code only.** A program that reports no status reads as `unknown` for its whole run, and
  Codex's status reporting under herdr-core is unverified, so no Codex session is started (Stage 0).

## Sending under herdr-core

- **Sends arrive untagged.** A send from inside a herdr-core terminal arrives tagged
  `<hc from="t<n>">…</hc>`, herdr-core's mark of a report from another agent, and Claude Code does
  not run a tagged slash command: `/orchestrate map #89 + all` sent that way arrived as plain text.
  Every send of yours is the user's instruction relayed verbatim, never an agent's report: launch
  lines, command lines, `/clear`, `/compact`, `/model`, `/effort`, a side task's opening prompt and
  the user's relayed text. So each runs `hc send` with your terminal's identity removed from that one
  command's environment, which is how `/clear` and a launch line were measured to run as commands
  (2026-12-08). In PowerShell, the same removal for one send:

  ```powershell
  & { $id = $env:HC_TERMINAL_ID, $env:HC_SCOPE; Remove-Item Env:HC_TERMINAL_ID, Env:HC_SCOPE -ErrorAction SilentlyContinue; try { hc send [--if idle] <name> '<text>' } finally { $env:HC_TERMINAL_ID, $env:HC_SCOPE = $id } }
  ```

  `--if idle` goes with a send to a session that reads `idle` and is dropped for one that reads
  `done`, as the table's *Prompt* row says.
- **`hc send` refuses a blocked terminal without `--force`**: it exits 9, kind `blocked`, and types
  nothing. `--force` goes only with the user's verbatim text into a dialog that asks for text; never
  with a launch line, a command line, `/clear` or `/compact`, and never to pass a permission decision.
- **`--if idle`** types only where the status is exactly `idle`, and otherwise exits 10, kind
  `status_mismatch`, typing nothing. A session whose turn has ended reads `done` while it waits for
  input, and `--if` takes only `idle` or `working`, so a send to a session that reads `done` goes
  without it, still never forced: `hc` then refuses it if a dialog has blocked the session meanwhile.
  Read the session first, and send nothing to one that reads anything else.
- **`--wait`** goes only on the one `/compact` before a new instruction (Stage 4, *Relay*). It
  returns when that turn ends, or after `hc`'s wait timeout (180 s unless configured) as a check-in
  with the turn still running: read the session then, and send the instruction once it reads `idle`
  or `done`.

## Reading under herdr-core

- **The status** is the session read's mapping of `hc get <name> --json`, the claim table's
  (`/orchestrate`'s CLAIMS.md, *A pane read under herdr-core*): `working`, `blocked`, `idle` and
  `done` as reported; `error` read as `done`; `no-agent` where no status is reported now, one was
  before and the terminal's own shell is back in the foreground; `unknown` for any other running
  terminal without a status, and wherever `hc get` fails other than `not_found`. A `blocked` status
  carries `status.kind`, `permission`, `question` or `auth`, and `status.msg`: they name the dialog.
- **`turn` is the seq.** It rises each time the status leaves `working`, and a change that never
  passes through `working` leaves it as it was: folder trust answered moves the status from
  `blocked` to `idle` at the same turn (measured 2026-12-08). The session read prints it as `seq`,
  a watcher's `<name>:<seq>` carries it, and that target settles once the turn is above the seq and
  the status is not `working`. Where the watcher's first poll of it reads `blocked`, it also
  settles at the first poll that reads `idle`, `done`, `unknown` or `no-agent` at that turn: the
  dialog was answered without a turn. From `blocked` to `working` it waits, since the turn rises
  when that turn ends. A `<name>:<seq>:held` target settles at once where the turn is already above
  its seq, since a turn ended after your read, and otherwise when the turn or the status differs
  from what its first poll read. A change made without a turn between your read and the watcher's
  first poll, such as a dialog answered in those seconds, is not seen: such a target waits for a later
  change or the hour's timeout, and a `blocked` session is in flight, so Stage 4 reads it then.
- **Gone** is only a terminal that does not exist (`hc get` exits 3, kind `not_found`) or has
  finished (`state` is `finished`).
- **A `/clear`** moves the status from `done` to `idle` with the turn unchanged, and the cleared
  conversation writes a new transcript, which the session read follows.

## Folder trust under herdr-core

Claude Code's folder-trust question reports `blocked` with kind `permission` and the message "trust
this folder". Read the screen (`hc read <name>`) and confirm that the folder it names is exactly
the root you started the session in. Then choose the yes option with keys: read which option the
cursor is on and which one is yes. As of Claude Code on 2026-12-08, "No, exit" is the first option,
under the cursor, and the yes option the second, which is `hc keys <name> down enter`. Read again
until the session reads `idle`. Every other dialog, a trust question for another folder and bypass
mode's first-use warning among them, goes to the user, named by its reported kind and message.

## Slots and tabs under herdr-core

- **Slots** are the live terminals that carry `conduct.slot` and your `herdr.tab`: at most three.
  The app chooses where each one goes, so the TUI's 2x2 grid and its 120-column refusal do not
  apply. `open-slot` exits 2 where your terminal carries no `herdr.space` or `herdr.tab` label, 3
  with three slots and no `--replace`, or where `--replace` names a terminal without `conduct.slot`,
  4 with `not-ready` and the reported kind and message where the new session is `blocked` on a
  startup dialog, and 1 with herdr-core's error where an `hc` call fails.
- **A new tab id** is one no live terminal carries, in the app's own form: `tb` and 32 hexadecimal
  digits, `printf 'tb%s\n' "$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"` in bash, or
  `'tb' + [guid]::NewGuid().ToString('N')` in PowerShell. A terminal labelled with a tab id the app
  does not know makes that tab, unnamed, in its space.
- **The tab's name**: `herdr-app do tab.rename --id <tab id> --name <label>`, the folder for a
  repository and `side:<slug>` for a side task or a command. It talks to the running window, so it
  answers only where the app is open there. Where it prints an error or exits 1, the tab stays
  unnamed and nothing else changes.
- **Existing terminals.** A repository's own pane is a terminal shown in the app, carrying a
  `herdr.space` label, whose folder is the repository's root. One running an agent is the user's
  own session, addressed by its terminal address. One holding only a shell is ignored, and the
  repository gets a slot: herdr-core starts a session only as a new terminal, so you never start one
  inside an existing terminal.
