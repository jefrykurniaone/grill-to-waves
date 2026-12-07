# grill-to-waves

A three-skill delivery pipeline for coding agents, plus the executor, scout, clerk and scribe agent
definitions it dispatches, a conductor for runs that span several repositories, and two reporting
skills: one for the end of the day, one for the ticket.

- **`/grill-to-waves`** plans: it grills the idea, writes one spec per shippable slice, tickets each
  spec, checks the tickets for collisions and orders them into waves, publishes an execution map —
  then stops.
- **`/orchestrate`** executes that map: it dispatches ticket executors as subagents, verifies their
  work itself, merges a whole wave under one gate onto the run's integration branch, takes that
  branch to the base branch in one review request at the close, and closes the specs and the map.
- **`/ship-it-to stg|prd`** promotes what landed: it reads the repo's own promotion contract and the
  forge's branch protections, cuts a pivot, gates it, names whose commits are travelling, opens the
  request — and stops where the rules say someone else must merge.

- **`/conduct`** drives a paired run — one run slug across several repositories — from one
  [herdr](https://herdr.dev) pane: it starts `/orchestrate` in each repository's own pane in the lead
  map's run order, wakes when a session settles, starts what that releases, parks a launch whose
  tickets went to a human, and relays every decision to you. It sits beside the pipeline: each
  repository's run is still an ordinary `/orchestrate`.
- **`/daily-recap`** reports: at the end of the day it reads that day's commits and agent sessions,
  drafts the Done / Next / Blocker recap you post to your team, and asks once for the meetings and
  offline work no file records. It sits beside the pipeline rather than inside it.
- **`/jira-comment`** reports on a ticket: once its fix has a request, is deployed or is promoted,
  it drafts the comment you paste into Jira — the state, cause and fix, the retest steps, what was
  verified and on which environment — in the ticket's language. It sits beside the pipeline too.

Planning and execution are deliberately separate sessions. The pipeline ends at a published map so
that execution starts on a fresh context window with the plan as its only input. Promotion is
separate again: it starts from the base branch a run delivers to, happens once per release rather
than once per run, and its failure mode is a production deploy rather than a handed-back ticket.

## What it gives you

| Piece | What it is |
|---|---|
| `GLOSSARY.md` | Canonical distinctions: executor tier and reasoning effort, base branch and integration branch. |
| `CHANGELOG.md` | What changed in the pipeline's rules and agent set, by release and date, and what to do after updating. |
| `skills/grill-to-waves/SKILL.md` | The seven-stage pipeline (Stage 0 tracker → Stage 6 stop). |
| `skills/grill-to-waves/SESSIONS.md` | The solo and paired shapes, write surfaces, the collision rule that orders the waves, worktrees and the run's own ignored paths, and the breach stop. The protocol the skills share. |
| `skills/grill-to-waves/PAIRED.md` | A paired run across repositories, borrowing included: its format and how it is planned. Read only by a run that spans several repositories. |
| `skills/grill-to-waves/TRACKERS.md` | The five tracker operations for GitHub (`gh`), GitLab (`glab`) and local markdown, and the blocking edges between repositories. |
| `skills/grill-to-waves/DEFAULTS.md` | The session's model floor, the effort ladder, high-consequence tickets and the Fable tier, scouts and the clerk, and the junction-safe worktree teardown. |
| `skills/orchestrate/SKILL.md` | The integration branch, wave dispatch, verification, merge gate, the close and closing upward. |
| `skills/orchestrate/scripts/diff-guard.*` | Diff-scoped check, PowerShell and bash: new comments in code and code files grown past a line cap, from a base to the working tree. The ticket gate, verification and the close run it when the standards in force ban either. |
| `skills/orchestrate/{CLAIMS,BORROWING,HOSTS,LANDED}.md` | Read only on their branch: judging a working-copy claim the guard finds, borrowing another repository's working copy for a walk, hosts without subagent dispatch, and `+ landed` — checking the merge, its pipeline and its quality analysis, and walking the deployed app once the run's review request has merged. |
| `skills/conduct/SKILL.md` | The conductor of a paired run, inside herdr: reading the run order, the states of each launch, launching each repository's session, relaying decisions, and where it stops. Sized for one laptop: one tab of up to four panes in a 2x2 grid, two sessions in flight, five executors in each. Work outside the run goes to a side session of its own. |
| `skills/conduct/scripts/watch.*` | Read-only watcher, PowerShell and bash: one process waits until one target settles: a herdr session in flight or held, a review request merged or closed, or a commit's pipeline finished. It waits through an orchestrator's pause by itself. Forge targets need `jq` and `glab` or `gh`. |
| `skills/conduct/scripts/read-session.*` | One read of a session: its status, `seq`, outcome line, whether the user answered after its last message, and that message, from the transcript herdr names. |
| `skills/conduct/scripts/open-slot.*` | Opens a slot in the conductor's 2x2 grid: picks the split, labels the pane `conduct:<folder>`, starts the session, and refuses a fifth pane. |
| `skills/ship-it-to/SKILL.md` | Promotion to staging or production: contract resolution, branch protections, the pivot, the gate on the pivot, authorship of what travels, the request body, and where the run stops. |
| `skills/daily-recap/SKILL.md` | The end-of-day recap: evidence collection, what never goes into a team message, the Done / Next / Blocker template. |
| `skills/daily-recap/scripts/collect-evidence.*` | Read-only collector, PowerShell and bash: the day's commits per repository, and each Claude Code or Codex session's prompts and closing report. |
| `skills/jira-comment/SKILL.md` | The ticket comment: which event it reports, when "deployed" and "ready for retest" may be written, the language rule, the Jira markup, the template. |
| `statusline/statusline.js` | Claude Code statusline: `model │ ctx: 46k (23%) │ 5h │ 7d`: the context segment shows the tokens used and the used percentage, each usage percentage is coloured, and the 5h and 7d limits carry their reset time. Installed for Claude Code only. |
| `agents/executor-fable-{high,xhigh}.md`, `agents/executor-{opus,sonnet}-{medium,high,xhigh}.md` | Eight ticket executors, one per tier/effort pairing the ladder uses. |
| `agents/scout-{haiku-medium,sonnet-high,opus-medium,opus-high}.md` | Four read-only scouts: locate, sweep, focused judgment, broad analysis. |
| `agents/clerk-haiku-medium.md` | The orchestrator's clerk: runs a gate command and condenses its output, reads the tracker, drafts records from given facts, copies a spec into its mirror. Decides, posts and commits nothing. |
| `agents/vault-scribe.md` | Optional Obsidian scribe. Owns every vault read and write so the orchestrator's session spends no context on note prose. Available on both hosts. |
| `agents/codex/*.toml` | The same fourteen executor, scout, clerk and scribe agents as Codex custom agents — same names, same bodies, Codex models per the `Hosts` table in `DEFAULTS.md`. |
| `skills/*/agents/openai.yaml` | Codex skill metadata: user-invocation only, the equivalent of `disable-model-invocation`. Claude Code ignores it. |

The tracker is the state store — specs, tickets and the map are issues, and the repo keeps a durable
docs mirror of each spec, written by the run that delivers it. Nothing depends on a local file that
a context clear would lose.

## Install

### Run the installer

```powershell
# Windows / PowerShell
irm https://github.com/jefrykurniaone/grill-to-waves/releases/latest/download/install.ps1 | iex
```

```bash
# macOS / Linux
curl -fsSL https://github.com/jefrykurniaone/grill-to-waves/releases/latest/download/install.sh | bash
```

Each one installs the latest release. To pin one, replace `latest/download` with
`download/vX.Y.Z`; to install `main` as it stands, fetch the installer from
`https://raw.githubusercontent.com/jefrykurniaone/grill-to-waves/main/` instead. See *Releases*.

With no arguments, either installer asks whether to install for Claude Code, Codex CLI, or both.
Use `-Target` / `--target` to skip the prompt in automation.

Or from a clone, which is also how you get the flags:

```bash
git clone https://github.com/jefrykurniaone/grill-to-waves.git
cd grill-to-waves
./install.sh                       # or  ./install.ps1
```

| Flag | Effect |
|---|---|
| `--target claude\|codex\|both\|auto` (`-Target`) | Skip the prompt and choose a host. `auto` does Claude Code, and Codex too when `~/.codex` exists. |
| `--project PATH` (`-Project`) | Install into the project instead of the home directory: `PATH/.claude` for Claude Code; `PATH/.agents/skills` and `PATH/.codex/agents` for Codex. |
| `--no-backup` (`-NoBackup`) | Do not move a replaced directory or file to `<backups>/<name>-<timestamp>` first (`~/.claude/backups`, `~/.codex/backups`). |
| `--ref REF` (`-Ref`) | Branch, tag or commit to fetch when running without a local checkout. Default: the release the installer came from, or `main` for the installer on `main`. |
| `--skip-mattpocock` (`-SkipMattPocock`) | Do not fetch the Matt Pocock skill collection — offline, or where it is installed some other way. |
| `--mattpocock-exclude "NAME NAME"` (`-MattPocockExclude NAME,NAME`) | Matt Pocock skills to leave out. Default: `pr`. |
| `--status` (`-Status`) | Install nothing; report each installed skill and agent as `identical`, `linked`, `differs` or `not installed`. See *Status and tests*. |
| `--link` (`-Link`) | From a clone only: install symbolic links to the clone's skill folders, agent files and `statusline.js` instead of copies. See *Linking to a clone*. |
| `--with-playwright-mcp` (`-WithPlaywrightMcp`) | Register the Playwright MCP server on each chosen host. See *MCP servers*. |
| `--with-context7-mcp` (`-WithContext7Mcp`) | Register the Context7 MCP server on each chosen host. |
| `--with-markitdown-mcp` (`-WithMarkitdownMcp`) | Register the markitdown MCP server on each chosen host. |

Where it lands:

```
Claude Code                          Codex CLI
~/.claude/skills/grill-to-waves/     ~/.agents/skills/grill-to-waves/
~/.claude/skills/orchestrate/        ~/.agents/skills/orchestrate/
~/.claude/skills/conduct/            ~/.agents/skills/conduct/
~/.claude/skills/ship-it-to/         ~/.agents/skills/ship-it-to/
~/.claude/skills/daily-recap/        ~/.agents/skills/daily-recap/
~/.claude/skills/jira-comment/       ~/.agents/skills/jira-comment/
~/.claude/skills/<matt-pocock>/      ~/.agents/skills/<matt-pocock>/      one folder per skill
~/.claude/agents/*.md                ~/.codex/agents/*.toml
~/.claude/statusline.js
~/.claude/settings.json  (attribution, statusLine)
~/.claude.json  (MCP servers)        ~/.codex/config.toml  (MCP servers)      only with --with-*-mcp
```

For Claude Code the installer also adds `"attribution": { "commit": "", "pr": "" }` to
`~/.claude/settings.json`, so commits carry no `Co-Authored-By` trailer and pull request bodies no
"Generated with Claude Code" line. It always writes the user settings, even with `--project`, and
leaves an `attribution` key that is already there untouched — set your own before installing to keep
attribution.

It installs the statusline the same way: `statusline.js` into `~/.claude/`, and a `statusLine`
command pointing at it into the same user settings. An existing `statusLine` is left alone, and if
`node` is not on `PATH` the script is installed but the settings file is not touched. Codex has no
statusline, so nothing about it is installed there.

The report ends with `gh` and `glab`, the CLIs the pipeline drives GitHub and GitLab with: whether
each is installed, and whether it is signed in (`gh auth status`, `glab auth status`). The installer
installs neither and signs in to nothing. With neither installed it warns, because the pipeline then
falls back to local Markdown under `.scratch/`.

Restart the session afterwards so the host re-reads its skill and agent directories.

### Linking to a clone

To work on the skills themselves, install from your clone with `--link` (`-Link`):

```bash
./install.sh --target both --link          # or  ./install.ps1 -Target both -Link
```

Every skill folder, agent file and `statusline.js` the installer would copy becomes a symbolic link
to the clone's own, by absolute path. An edit made to an installed skill, in any session, lands in
the clone's working tree and shows in `git status`, ready for a pull request — no copying back by
hand.

- A target that already links to the clone is left alone, so a second run changes nothing. Anything
  else there is backed up first, as any replaced copy is (`--no-backup` skips that).
- Codex skills stay copies: the installer rewrites their text for Codex, and a link cannot carry the
  rewrite. Codex agent files are linked.
- The Matt Pocock skills, `settings.json` and the MCP servers are installed as without `--link`, and
  `--project` works the same way.
- An install without `--link` later replaces the links with copies and leaves the clone untouched.
- It needs a clone: run through `curl … | bash` or `irm … | iex`, it stops before changing anything.
- The links are symbolic links, never junctions: a recursive delete follows a junction and empties
  its target (*Worktree teardown — the junction trap* in `skills/grill-to-waves/DEFAULTS.md`). On
  Windows a symbolic link needs Developer Mode with PowerShell 7, or an elevated shell; without
  either, the installer says so and stops before changing anything.

### MCP servers

The installer registers none unless asked. Each flag registers one server on every host you chose,
through that host's own CLI, at user scope — even with `--project`, because the tools you work with
are yours, not the repository's:

| Flag | Server | Claude Code runs | Codex CLI runs | Needs on `PATH` |
|---|---|---|---|---|
| `--with-playwright-mcp` | `playwright` | `npx -y @playwright/mcp@latest` | the same | `npx` |
| `--with-context7-mcp` | `context7` | the remote server, `https://mcp.context7.com/mcp` | `npx -y @upstash/context7-mcp` | `npx`, on Codex only |
| `--with-markitdown-mcp` | `markitdown` | the `markitdown-mcp` found on `PATH` | the same | `markitdown-mcp` (`pip install markitdown-mcp`) |

- Claude Code gets `claude mcp add --scope user …`, which writes `~/.claude.json`; Codex gets
  `codex mcp add …`, which writes `~/.codex/config.toml`. The installer never edits either file
  itself, so `--no-backup` has nothing to do with them.
- A server the host already has under that name is kept, never overwritten, even when the program it
  runs is not on `PATH` (a `markitdown-mcp` in a virtualenv, say). To change one, remove it first
  (`claude mcp remove <name> -s user`, `codex mcp remove <name>`) and run the installer again.
- When the host CLI, or the program a server runs, is not on `PATH`, the installer warns, says what
  to install or which command to run, and carries on.
- Codex runs Context7's local package because `codex mcp add` with Context7's URL starts a browser
  OAuth login and waits for it. Both forms work without an API key, at a lower rate limit. The
  installer never writes a key: add your own to the host's configuration if you have one.
- On Linux, Playwright's default browser is Chrome at `/opt/google/chrome/chrome`. Where that is
  missing — on an immutable distribution such as Bazzite, Chrome is a Flatpak — the installer adds
  `--executable-path` with the Flatpak Chrome
  (`/var/lib/flatpak/app/com.google.Chrome/current/active/files/extra/chrome`, then the same path
  under `~/.local/share/flatpak`), and otherwise `--browser chromium`, saying to run
  `npx playwright install chromium` once. It says which it chose. macOS and Windows get the plain
  arguments. A `playwright` server registered earlier is kept as it is: remove it first to pick up
  the browser.
- `npx` downloads a package the first time it starts it, which can outlast the host's MCP startup
  timeout. If the server shows as failed on that first start, start the session again, or raise the
  timeout (`MCP_TIMEOUT` for Claude Code, `startup_timeout_sec` under the server in
  `~/.codex/config.toml`).
- `--status` leaves MCP servers out.

### Status and tests

From a clone, `--status` (`-Status`) installs nothing and reports how the installed copies relate to
the checkout — each skill folder and agent file as `identical`, `linked`, `differs` or
`not installed`. `linked` is a symbolic link to the checkout's own copy, as `--link` leaves it; a
link to anywhere else `differs`:

```bash
./install.sh --status --target both        # or  ./install.ps1 -Status -Target both
```

It is read-only and offline, honours `--target` and `--project`, and leaves the Matt Pocock
collection out. It lists `gh` and `glab` as installed or not, without asking either whether it is
signed in, since that goes online. A Codex skill is compared against its rewritten text, so a fresh install is
`identical` on both hosts. It exits 0 whatever it finds: a copy that `differs` — the files are named
beside it — may be a private variant you keep on purpose, and it stays until the installer runs
without `--status`.

The installers are tested from `tests/`. Every run installs into a scratch directory under the
system temp path and checks at the end that the real `~/.claude`, `~/.agents` and `~/.codex` are
untouched. `gh`, `glab`, `claude` and `codex` are stand-ins throughout (`tests/lib/stub-cli.js`, run
with `node`), so no test signs in to a forge or registers an MCP server. `G2W_CHROME_ROOT` moves the
installers' Chrome lookup (`/opt/google/chrome`, `/var/lib/flatpak`) under a scratch root, so the
Playwright test covers each browser choice without a real Chrome, and no other test depends on the
machine's browser:

```
pwsh -NoProfile -File tests/test-install.ps1           # install.ps1 under PowerShell 7
powershell -NoProfile -File tests/test-install.ps1     # install.ps1 under Windows PowerShell 5.1
bash tests/test-install.sh                             # install.sh
bash tests/test-release.sh                             # the release notes and installer stamp
pwsh -NoProfile -File tests/check-docs.ps1             # no Claude model named with a version
```

The parity test runs both installers and compares the trees, so the PowerShell suite needs a bash
(Git Bash, or a WSL distribution named in `G2W_WSL_DISTRO`) and the bash suite needs `pwsh`; without
one that test is skipped, or fails when `G2W_REQUIRE_PARITY=1`. The bash suite also runs
`install.ps1` for `--link` and the Playwright browser choice when `pwsh` is there, under the same
rule, so CI covers `install.ps1` on Linux too. CI (`.github/workflows/ci.yml`) runs
all of it on branch push and pull request, and before every release, with PSScriptAnalyzer and
shellcheck.

### The Matt Pocock skill collection

The pipeline requires three skills from [mattpocock/skills](https://github.com/mattpocock/skills):

| Skill | Used by |
|---|---|
| `grilling` | Stage 1 — the grill itself. |
| `domain-modeling` | Stage 1, whenever vocabulary is in play. |
| `setup-matt-pocock-skills` | Stage 0, optionally — run before a run, it writes `docs/agents/issue-tracker.md`, which Stage 0 then reads. Without it, Stage 0 detects the tracker and the run's orchestrator writes that file. |

The installer fetches the collection for you, straight from that GitHub repository at its **latest
release**: the tag GitHub names as latest, or the highest `vX.Y.Z` tag when the API does not answer.
It installs the skills that release ships — the list in its `.claude-plugin/plugin.json` — one folder
each, beside the pipeline's own skills on every host you chose. `git` is the only requirement.
Re-run the installer to move to a newer release.

- `pr` is left out by default: it dictates a pull request body template, and the pipeline leaves the
  body to the repository's own convention. `--mattpocock-exclude` changes the list.
- `--skip-mattpocock` installs without fetching. The installer still reports any of the three
  required skills it cannot find.
- A skill folder that is a link — what an `npx skills` install leaves in `.claude/skills/` — is
  unlinked and replaced by a real copy; the link's target is not touched.
- Do not install the `mattpocock-skills` Claude Code plugin as well. It registers every skill a
  second time under a `mattpocock-skills:` prefix, which the pipeline does not call. The installer
  warns when it finds it; remove it with `claude plugin uninstall mattpocock-skills@mattpocock`.

Running `/setup-matt-pocock-skills` (`$setup-matt-pocock-skills` on Codex) in a repository before
its first pipeline run is optional; the `docs/agents/issue-tracker.md` it writes must reach the base
branch before the run starts, the way any change does in that repository. Otherwise skip the
command. Planning writes no file: Stage 0 records the tracker it
detected in the map, and the run's orchestrator writes `docs/agents/issue-tracker.md` and commits it
with the first merge batch's spec mirrors.

### Codex CLI specifics

Codex reads skills from `~/.agents/skills/` (the agent-skills standard; `~/.codex/skills/` is its
legacy root and the installer warns if a copy is there too) and custom agents from
`~/.codex/agents/*.toml`. Subagents are on by default (`agents.enabled`); the installer warns if
`~/.codex/config.toml` turns them off, and prints `agents.max_concurrent_threads_per_session` when
it is set, because a map's in-flight ceiling must not exceed it.

The skill text in this repo is written in Claude Code's vocabulary. For Codex the installer
rewrites, and only rewrites: `/orchestrate`, `/conduct`, `/grill-to-waves`, `/ship-it-to`,
`/daily-recap`, `/jira-comment`, `/setup-matt-pocock-skills`, `/grilling` and `/domain-modeling` to
Codex `$` mentions; `.claude/worktrees` and `.claude/scratch` to `.codex/…`; and it drops the
`disable-model-invocation` line, whose Codex equivalent is each skill's `agents/openai.yaml`
(`allow_implicit_invocation: false`).

The tier names in the labels and agent names are tiers, not vendors or model generations. Claude
Code agents use the host's aliases (`fable`, `opus`, `sonnet`, `haiku`), so each tier follows the
current generation without an edit. The Codex agents pin these models; edit the `.toml` to re-map:

| Tier (label) | Claude Code | Codex CLI |
|---|---|---|
| Fable (`executor:fable`) | Fable (alias `fable`) at `high` / `xhigh` | `gpt-6-astra` at the same effort |
| frontier (`executor:opus`) | Opus at `medium` / `high` / `xhigh` | `gpt-5.6-sol` at the same effort |
| mid (`executor:sonnet`) | Sonnet at `medium` / `high` / `xhigh` | `gpt-5.6-terra` at the same effort |
| narrow (`scout-haiku-medium`, `clerk-haiku-medium`) | Haiku at `medium` | `gpt-5.6-luna` at `medium` |
| `scout-sonnet-high` | Sonnet at `high` | `gpt-5.6-terra` at `high` |
| `scout-opus-*` | Opus at `medium` / `high` | `gpt-5.6-sol` at the same effort |

Codex positions the four models as Astra "our most capable", Sol "the most capable GPT-5.6 model
for complex coding", Terra "balanced ... for everyday work" and Luna "fast and affordable ... lowest
cost in the family" (`learn.chatgpt.com/docs/models`), so the three executor tiers land on Astra,
Sol and Terra, and Luna takes only the narrowly scoped agents: the locate scout, the clerk and the
scribe. A plan without access to a pinned model may be served a cheaper one without an error
(openai/codex#46632); check the plan before trusting the Fable tier on Codex.

`vault-scribe` is installed on both hosts. Its Codex definition uses `workspace-write` and
`gpt-5.6-luna` at `medium` effort, as defined in `DEFAULTS.md`. Pass the vault's absolute path
in the dispatch brief. Writing requires the session's permissions to cover that path; when access
is denied, the scribe reports the target and proposed note to the calling session for permission
handling. The installer does not grant vault access or disable the sandbox.

To update an existing Codex installation, rerun `./install.ps1 -Target codex` on Windows or
`./install.sh --target codex` on macOS/Linux, then restart Codex. Both installers copy the complete
current skills and every Codex agent, backing up the previous installation by default. Host-specific
rewrites preserve the workflow, including execution-progress updates in the map body after each wave.

Read-only scouts are read-only by `sandbox_mode = "read-only"` (on Claude Code, by
`permissionMode: plan`). Codex subagents share the parent's
working directory, so the orchestrator names each executor's worktree path in its brief. Executors
on either host commit on their ticket branch and report it with the commit; they push nothing and
open no review request. The full table, including dispatch tool names, is the `Hosts` section of
`skills/grill-to-waves/DEFAULTS.md`.

## Use

```
/grill-to-waves <the idea, in whatever shape it is in>      # Claude Code
$grill-to-waves <the idea, in whatever shape it is in>      # Codex CLI
```

It stops at Stage 6 and prints the launch lines; for a run in one repository they are these (on
Codex the prefix is `$`):

```
/orchestrate map <map> + check      # read-only preflight, writes nothing
/orchestrate map <map>              # one session, wave by wave
/orchestrate map <map> + all        # one session, every wave, no stop between
/orchestrate map <map> + landed     # after its review request merged: the pipeline, the analysis, the deployed app
```

Run those in a **new** session. `+ check` is the cheap way to see what a run would do; its report
ends with the reply that runs the next step in the same session (`all`, `wave <k>`), so the skill
is not loaded into that context a second time.

A paired run — one run across several repositories, one map in each, the lead map carrying the run
order — is planned by one `/grill-to-waves` session in the lead repository, and driven from one herdr
pane opened in the folder that holds the repositories:

```
/conduct <lead map> + check          # read-only: the order, each repository's pane, the next step
/conduct <lead map>                  # launch what is ready now, then stop
/conduct <lead map> + watch          # every step of the run order, waking as sessions settle
```

It starts or reuses one session per repository and clears its conversation before each launch, so
every wave starts on a fresh context. The sessions it starts live in its own tab, split: the
conductor top-left and up to three orchestrators filling a 2x2 grid around it, each pane reused
for the next repository once its session is free. `+ tabs` gives every repository a tab instead. At most two
repositories run at once with five executors in each, and no background process is left running
unless you pass `+ watch`, which starts one watcher for the whole run. It leaves every permission
prompt and question to you: besides `/clear` and the launch line, it sends a session only what you
tell it to.

A launch whose walk needs another repository's running app borrows that repository, so no session
runs there meanwhile, and only while that repository passes the borrow check: a clean tree, no
other worktree, no working-copy claim (a move-aside file left by a take-over counts as one), and its
`HEAD` where its map says it may be. A repository held by a claim that is not one of the run's own
launches' by server and pane, and that its launch's guard would not take over, is occupied by a
session outside the run order, and its launches wait; a claim that guard would take over leaves the
launch ready. `+ check` shows each launch's borrows, each repository's
claim and each parked launch, whose tickets are the owner's to re-plan, close or go on without.

Once a run's work has reached the base branch, promoting it is its own session:

```
/ship-it-to stg      # to the staging branch
/ship-it-to prd      # to the production branch
```

It reads the repository's own promotion contract rather than assuming one, so it fits a repo that
promotes through a pivot branch and a repo that fast-forwards. It stops at the opened request
wherever the forge reserves the merge to a role you do not hold, and says who must finish it.

When a ticket's fix has moved — a request opened, a merge deployed, a promotion requested — draft
the comment for it, in the same session or a new one:

```
/jira-comment SHOP-412      # or no argument: the keys are read from the branch and the commits
```

It only drafts, in Jira wiki markup: you paste the comment into the **Text** tab of Jira's comment
box, then flip to **Visual** to check it.

## Requirements

- **A git repository with a remote**, and an issue tracker CLI for it: `gh` (GitHub) or `glab`
  (GitLab). With no remote, the pipeline falls back to local markdown under `.scratch/`. The
  installer reports which of the two it finds and whether each is signed in; it installs neither.
- **A host with subagent dispatch** for the parallel path — Claude Code's `Agent` tool, or Codex
  CLI's `spawn_agent` with the custom agents this repo installs. A host without one still runs the
  skills: the session executes tickets itself, one at a time, with the agent definitions read as
  role briefs (see `skills/orchestrate/HOSTS.md`).
- **An Opus-class session at `high`** is the floor the pipeline is written for, on both hosts: it
  plans, orchestrates and verifies. Fable is optional and used per ticket — as the executor of a
  high-consequence ticket that leaves a decision open, as that ticket's second verifier, and on
  Claude Code as the session's advisor. Without it those tickets run on Opus with an independent
  check, and an irreversible one waits for your go-ahead. Haiku runs only the locate scout and the
  clerk. `DEFAULTS.md` has the rules.
- **[mattpocock/skills](https://github.com/mattpocock/skills)**, required — `grilling` and
  `domain-modeling` for Stage 1, `code-review` for the review at the `/orchestrate` close, and
  `setup-matt-pocock-skills`, optional to run, for recording the tracker before a run, on both hosts. The installer fetches them; see *The Matt Pocock skill collection* above.
- **Playwright MCP**, optional, for runtime verification of `runtime: dev-server` tickets. Without it
  the walk falls back to scripted Playwright or plain HTTP, and says which it used.
  `--with-playwright-mcp` registers it; see *MCP servers*.
- **[herdr](https://herdr.dev)**, optional, for `/conduct` only. Its `herdr` skill is what
  `/conduct` drives the panes with: install it from `herdr --skill`, or let `/conduct` read that
  output when it is not installed. The installer installs neither.
- **An Obsidian vault**, optional, for `vault-scribe`. The agent works on the vault as Markdown files,
  so neither the desktop app nor its CLI has to be running. It takes the vault path from the calling
  session's brief, then from the instructions already in its context, and stops rather than
  guessing. Nothing in the pipeline depends on it.

Per-repository conventions — the completion gate, the seams, the hard rules an executor brief has to
carry — are read from the repository's own `CLAUDE.md` or `AGENTS.md`, and override `DEFAULTS.md`
where they differ. `docs/agents/issue-tracker.md` keeps Stage 0 from re-detecting the tracker every
run; planning writes no file, and where it is missing the run's orchestrator writes it and commits it
with the first merge batch's spec mirrors.

## Design notes

- **Write surfaces order the waves.** Every ticket declares what it may write, and two tickets whose
  writes overlap are never in flight together. A write outside the declared surface is a stop, never
  a widening.
- **The orchestrator verifies; the executor does not self-certify.** An executor's account of its own
  work is a claim. The orchestrator reads the diff, runs the gate, and measures rather than eyeballs.
- **Executor tier and effort are separate axes.** Consequence and reach choose Sonnet, Opus or Fable;
  exploration and unresolved decisions choose `medium` or `high`, and `xhigh` is earned by a hand-back
  rather than planned. Fable takes a ticket whose failure would be irreversible, run-wide or
  adversarial *and* that leaves a decision open; with the design settled, the same ticket runs on
  Opus and keeps its second verification. Fallback preserves effort.
- **The most capable model is spent per ticket, never per session.** The session's floor is Opus at
  `high`, so the pipeline runs on an account without Fable, and an account with it pays for Fable
  where a wrong decision cannot be caught afterwards.
- **One integration branch per run, pushed once.** Tickets merge into it locally, it is kept current
  with the base branch, and the close pushes it and opens one review request to the base. A
repository whose tickets write no tracked file gets no integration branch and no review request. Executors
  push nothing and open no review request; until the close, the run's code exists only in the
  working copy.
- **Two agent sessions never share one working copy.** They contend on the tree, the dev server and
  the dev database at once. Each `/orchestrate` session marks its working copy with a claim from its
  guard to its outcome line, so a second launch there stops or asks first; an agent session that runs
  no `/orchestrate` takes no claim, so it is seen only by `/conduct`'s pane read, and not at all
  outside herdr.
- **Nothing is true until it is on the tracker** — and the map's *body* is where a resuming session
  looks first. Sessions share no context window, so a fact that was never posted did not happen, and
  a fact posted only as a comment on a long thread is a fact the next session acts without.
- **A knowledge base is not the tracker.** The tracker carries what a run needs in order to resume;
  a vault carries what the *next* run needs in order not to relearn — the decisions and why, the
  traps, the environment quirks that cost an hour once. `vault-scribe` exists so recording those
  costs a Sonnet subagent's context instead of the orchestrator's.

## Releases

Versions follow SemVer and are tagged `vX.Y.Z`. Before 1.0.0, a minor release may change the rules or
the installers' flags, and its `CHANGELOG.md` entry says what to do after updating. Each GitHub
Release carries `install.sh` and `install.ps1` whose default `--ref` is that release's tag.

To cut one:

1. On a branch, add a `## vX.Y.Z — <date>` heading at the top of `CHANGELOG.md`, above the dated
   entries it ships, with a summary under it: that section becomes the release notes. Merge it
   through a pull request.
2. Tag the merge commit on `main` with a lightweight tag and push the tag:

   ```bash
   git switch main && git pull
   git tag vX.Y.Z
   git push origin vX.Y.Z
   ```

`.github/workflows/release.yml` then runs CI and publishes the release as latest, with the notes and
both stamped installers. It stops before publishing on an annotated tag (a shallow clone of one warns
that it is not a commit), on a tag off `main`, and on a missing or empty `CHANGELOG.md` section.
`bash .github/scripts/prepare-release.sh vX.Y.Z dist` previews the notes and installers locally.

## License

MIT — see [LICENSE](./LICENSE).
