# Install

The README's one-liners install the latest release for Claude Code, Codex CLI or both. This page
covers the rest: versions and flags, where each piece lands, linking a clone, MCP servers, status
and tests, the Matt Pocock skill collection, and what differs on Codex.

## Versions and flags

The README's one-liners install the latest release. To pin one, replace `latest/download` with
`download/vX.Y.Z`; to install `main` as it stands, fetch the installer from
`https://raw.githubusercontent.com/jefrykurniaone/grill-to-waves/main/` instead. See [RELEASING.md](RELEASING.md).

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

## Where it lands

```
Claude Code                          Codex CLI
~/.claude/skills/grill-to-waves/     ~/.agents/skills/grill-to-waves/
~/.claude/skills/orchestrate/        ~/.agents/skills/orchestrate/
~/.claude/skills/conduct/            ~/.agents/skills/conduct/
~/.claude/skills/ship-it-to/         ~/.agents/skills/ship-it-to/
~/.claude/skills/daily-recap/        ~/.agents/skills/daily-recap/
~/.claude/skills/jira-comment/       ~/.agents/skills/jira-comment/
~/.claude/skills/review-request/     ~/.agents/skills/review-request/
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

## Linking to a clone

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

## MCP servers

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

## Status and tests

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

## The Matt Pocock skill collection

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

## Codex CLI specifics

Codex reads skills from `~/.agents/skills/` (the agent-skills standard; `~/.codex/skills/` is its
legacy root and the installer warns if a copy is there too) and custom agents from
`~/.codex/agents/*.toml`. Subagents are on by default (`agents.enabled`); the installer warns if
`~/.codex/config.toml` turns them off, and prints `agents.max_concurrent_threads_per_session` when
it is set, because a map's in-flight ceiling must not exceed it.

The skill text in this repo is written in Claude Code's vocabulary. For Codex the installer
rewrites, and only rewrites: `/orchestrate`, `/conduct`, `/grill-to-waves`, `/ship-it-to`,
`/daily-recap`, `/jira-comment`, `/review-request`, `/setup-matt-pocock-skills`, `/grilling` and `/domain-modeling` to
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
