# grill-to-waves

Skills and agent definitions for delivering software with coding agents, on Claude Code and Codex
CLI: a three-skill pipeline that plans, executes and promotes, a conductor for runs that span several
repositories, a reviewer for pull and merge requests, and two reporting skills.

| Skill | What it does |
|---|---|
| `/grill-to-waves` | Plans: grills the idea, writes one spec per shippable slice, tickets each spec, orders the tickets into waves by what they write, publishes an execution map, then stops. |
| `/orchestrate` | Executes the map: dispatches ticket executors as subagents, verifies their work itself, merges each wave under one gate, and closes with one review request to the base branch. |
| `/ship-it-to stg\|prd` | Promotes what landed: reads the repository's promotion contract and branch protections, gates a pivot, names whose commits travel, opens the request. |
| `/conduct` | Drives one run across several repositories from [herdr](https://herdr.dev), the TUI or the app (herdr-core, `hc`): starts `/orchestrate` in each repository in run order and relays every decision to you. Starts any other skill's command you ask for in a pane of its own. |
| `/review-request` | Reviews someone else's pull or merge request, or answers the review on your own: checks every claim against the code, fixes what a reviewer rightly asks, and drafts each comment or reply for you to post. |
| `/daily-recap` | Drafts the end-of-day Done / Next / Blocker recap from the day's commits and agent sessions. |
| `/jira-comment` | Drafts the Jira comment for a ticket whose fix has moved: state, cause and fix, retest steps, what was verified. |

Planning, execution and promotion are separate sessions on purpose. Execution starts on a fresh
context with the published map as its only input, and promotion happens once per release, not once
per run.

## Install

```powershell
# Windows / PowerShell
irm https://github.com/jefrykurniaone/grill-to-waves/releases/latest/download/install.ps1 | iex
```

```bash
# macOS / Linux
curl -fsSL https://github.com/jefrykurniaone/grill-to-waves/releases/latest/download/install.sh | bash
```

The installer asks whether to install for Claude Code, Codex CLI or both, installs the latest release
with the Matt Pocock skills the pipeline needs, and reports whether `gh` and `glab` are signed in.
Restart the session afterwards. Pinning a version, the flags, linking a clone to work on the skills,
MCP servers, `--status`, the tests and what differs on Codex: [INSTALL.md](INSTALL.md).

## Use

```
/grill-to-waves <the idea, in whatever shape it is in>
```

It stops at a published map and prints the launch lines, to run in a **new** session:

```
/orchestrate map <map> + check      # read-only preflight, writes nothing
/orchestrate map <map>              # wave by wave
/orchestrate map <map> + all        # every wave, no stop between
/orchestrate map <map> + landed     # after its review request merged: the pipeline, the analysis, the deployed app
```

A run across several repositories has one map in each, the lead map carrying the run order, and is
driven from herdr, the TUI or the app, with the conductor opened in the folder that holds them:

```
/conduct <lead map> + check         # read-only: the order, each repository's pane, the next step
/conduct <lead map>                 # launch what is ready now, then stop
/conduct <lead map> + watch         # every step of the run order, waking as sessions settle
```

The conductor keeps its sessions in its own tab, a 2x2 grid with itself top-left, clears a session
before each launch, and sends a session only launch lines and what you tell it to. Ask it to run
any skill's command in a new pane or an existing one, a grill, an orchestrator or a review, or the
launch lines a finished grill printed; `/conduct` with no lead map does only that.

Once the work has reached the base branch, and around it:

```
/ship-it-to stg                     # or prd; stops where the forge reserves the merge to another role
/jira-comment SHOP-412              # or no argument: the keys come from the branch and the commits
/review-request <request>           # review someone else's pull or merge request
/review-request respond             # answer the review on the current branch's request
/daily-recap                        # or yesterday, or a date
```

On Codex CLI each command starts with `$` instead of `/`.

## Requirements

- **A git repository with a remote**, and its forge CLI: `gh` or `glab`. Without a remote, the
  tracker is local markdown under `.scratch/`.
- **A host with subagent dispatch** (Claude Code's `Agent`, Codex's `spawn_agent`) for parallel
  execution. Without one, the session runs the tickets itself, one at a time
  (`skills/orchestrate/HOSTS.md`).
- **An Opus-class session at `high`**, the floor the pipeline is written for. Fable is optional and
  spent per ticket on high-consequence work (`skills/grill-to-waves/DEFAULTS.md`).
- **[mattpocock/skills](https://github.com/mattpocock/skills)**: `grilling`, `domain-modeling` and
  `code-review`. The installer fetches them.
- Optional: Playwright MCP for runtime walks, herdr for `/conduct` (either runtime: the
  [herdr](https://herdr.dev) TUI and its agent guide `herdr --skill`, or the herdr app, herdr-core, with
  `hc --skill` and `herdr-app --skill`), an Obsidian vault for `vault-scribe`.

A repository's own `CLAUDE.md` or `AGENTS.md` (its gate, its seams, its hard rules) overrides
`DEFAULTS.md` where they differ.

## What is in the repository

| Path | What it holds |
|---|---|
| `skills/grill-to-waves/` | The seven-stage planning pipeline. `SESSIONS.md`: write surfaces, the collision rule, worktrees. `PAIRED.md`: runs across repositories. `TRACKERS.md`: GitHub, GitLab and local markdown. `DEFAULTS.md`: the model floor, the effort ladder, the Fable tier. |
| `skills/orchestrate/` | Dispatch, verification, the merge gate and the close. `CLAIMS.md`, `BORROWING.md`, `HOSTS.md` and `LANDED.md` are read only on their branch. `scripts/diff-guard.*` flags new comments and files grown past a line cap. |
| `skills/conduct/` | The conductor. `scripts/watch.*` waits for a session, review request or pipeline to settle, `read-session.*` reads a session in one call, `open-slot.*` opens a slot, in the TUI's 2x2 grid or where the app places it; each runs under both runtimes. |
| `skills/review-request/` | Review and respond; `FORGE.md` holds the GitHub and GitLab commands it reads and posts with. |
| `skills/ship-it-to/`, `skills/daily-recap/`, `skills/jira-comment/` | Promotion, the daily recap (`scripts/collect-evidence.*`), the ticket comment. |
| `agents/` | Eight ticket executors, one per tier and effort, four read-only scouts, the clerk and `vault-scribe`. `agents/codex/*.toml` holds the same fourteen for Codex. |
| `statusline/statusline.js` | Claude Code statusline: the model, the context used, and the 5h and 7d limits with their reset times. |
| `GLOSSARY.md`, `CHANGELOG.md` | The canonical terms; what changed in each release and what to do after updating. |

Every script ships in PowerShell and bash. `skills/*/agents/openai.yaml` keeps each skill
user-invoked on Codex.

## Design notes

- **Write surfaces order the waves.** Every ticket declares what it may write, tickets whose writes
  overlap are never in flight together, and a write outside the surface is a stop.
- **The orchestrator verifies; the executor does not self-certify.** It reads the diff, runs the
  gate, and measures rather than eyeballs.
- **Tier and effort are separate axes.** Consequence picks Sonnet, Opus or Fable, open decisions pick
  `medium` or `high`, and `xhigh` is earned by a hand-back. The most capable model is spent per
  ticket, never per session.
- **One integration branch per run, pushed once**, with one review request to the base branch at the
  close. Executors push nothing.
- **Two agent sessions never share one working copy.** Each `/orchestrate` claims its working copy
  from its guard to its outcome line.
- **Nothing is true until it is on the tracker.** The map's body is where a resuming session looks
  first. A vault keeps what the next run should not have to relearn, and `vault-scribe` writes it at
  a subagent's cost.

## Releases

Versions are SemVer tags, `vX.Y.Z`. Before 1.0.0 a minor release may change the rules or the
installers' flags, and its `CHANGELOG.md` entry says what to do after updating. Cutting a release:
[RELEASING.md](RELEASING.md).

## License

MIT — see [LICENSE](./LICENSE).
