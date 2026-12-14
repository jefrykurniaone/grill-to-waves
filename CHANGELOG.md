# Changelog

What changed in the pipeline's rules and agent set, newest first. Releases are tagged `vX.Y.Z`: a
`## vX.Y.Z — <date>` heading opens each one, its body becomes the release's notes on GitHub, and the
dated entries under it, down to the previous release heading, are what that release ships. Tiers are
named by alias only, as everywhere else in this repository.

## v0.3.1 — 2026-12-14

A patch release.

### After updating

Nothing to do.

### Fixed

- **`conduct`:** the watcher settles a GitHub pull request again. It parses only what `gh api`,
  `glab api`, `hc get` and `herdr agent get` write to stdout, so the hint a recent `gh` writes to
  stderr no longer turns every `<folder>!<n>` target `unreadable`.

## 2026-12-14 — the watcher reads a pull request past gh's hint

### Fixed

- **`conduct`:** `scripts/watch.*` parse only what `gh api`, `glab api`, `hc get` and `herdr agent
  get` write to stdout. A recent `gh` writes a hint about `gh event listen` to stderr when it reads
  a pull request, the watcher read that hint into the JSON, and every `<folder>!<n>` target on
  GitHub ended `unreadable`. A failed read still reports the command's stderr, after its stdout.

### After updating

Nothing to do.

## v0.3.0 — 2026-12-08

A minor release: `orchestrate` and `conduct` run under the herdr app (herdr-core, driven with `hc`)
as well as the herdr TUI, where nothing a session does changes. The entry dated 2026-12-08 in
`CHANGELOG.md` has the detail.

### After updating

Run the installer again, so `skills/conduct/RUNTIMES.md` and the herdr-core branches of the
`conduct` scripts are installed, then restart the session. Under the herdr app, `/conduct` refuses
Codex, and a session target of `watch` needs `jq`.

### Changed

- **`orchestrate`:** a claim written in a herdr app pane names its core and its terminal, and the
  guard, `+ check` and `/conduct` read it through `hc`; a live session that never reports its
  status is asked about, never taken over.
- **`conduct`:** one protocol for both runtimes, with `RUNTIMES.md` giving each act's command; the
  session read, the slot opener and the watcher work under herdr-core, and its sends arrive
  untagged so slash commands run as commands.

## 2026-12-08 — the skill set runs under the herdr app

`/conduct` and the claims `/orchestrate` writes now work under the herdr app (herdr-core, driven
with `hc`) as well as the herdr TUI. Under the herdr TUI nothing a session does changes: every
command, field and outcome is as before.

### After updating

Run the installer again, so `skills/conduct/RUNTIMES.md` and the herdr-core branches of the
`conduct` scripts are installed, then restart the session. Nothing else to do. Under the herdr app,
`/conduct` needs `jq` for a session target of `watch`, and refuses Codex.

### Changed

- **`orchestrate`:** Stage 1 picks the runtime: the herdr TUI inside a TUI pane (`HERDR_ENV=1`),
  herdr-core where `HC_TERMINAL_ID` is set outside one, and neither runtime otherwise, outside
  herdr. A claim's server and pane are the runtime's own (`hc:<core id>` and a terminal under
  herdr-core); its fields are unchanged, and a claim written under the other runtime is read as
  another server's. A pane read under herdr-core takes the status as the core reports it; a terminal
  that holds no agent is told apart only by a reported status that is gone and a foreground process
  that is the terminal's own, so a live session that never reports is asked about, never taken over.
  Only a terminal the core no longer has, or one that finished, is gone; any other failed read is
  unknown.
- **`conduct`:** `RUNTIMES.md` is new: one table of every act the stages name with its herdr TUI
  and herdr-core command, and the herdr-core facts behind them. Stages 0 to 5 name the runtime
  where they differ. `scripts/read-session.*` reads a session under herdr-core, with the screen and
  a transcript only where one is unambiguous. `scripts/open-slot.*` opens a conductor slot under
  herdr-core: at most three beside the conductor, `--replace` refilling one, a slot that stops on a
  question reported as not ready. `scripts/watch.*` waits for a session under herdr-core, with the
  pause line read and waited through, a target first read `blocked` settling when its dialog is
  answered without a turn, and a held target settling at once where a turn ended since its read.
  Its sends under herdr-core go untagged, so a slash command such as `/orchestrate` or `/clear`
  runs as a command and not as plain text. A new script contract test,
  `tests/test-conduct-scripts.sh` and `.ps1`, runs in CI.

## v0.2.1 — 2026-12-07

A patch release.

### After updating

Nothing to do.

### Changed

- **`conduct`:** when a session it starts in a repository you asked for stops on the folder-trust
  question for exactly that repository's root, the conductor answers it itself. A sign-in, bypass
  mode's first-use warning, and a trust question for any other folder stay yours.

## 2026-12-07 — the conductor trusts the folders it starts sessions in

### Changed

- **`conduct`:** a session it starts in a repository you asked for, whether a launch, a command or a
  side task, can stop on Claude Code's folder-trust question the first time that folder is opened
  on a machine. The conductor now answers it itself when the question names exactly that
  repository's root, then reads the session until it is idle. A sign-in, bypass mode's first-use
  warning, or a trust question for any other folder stays yours.

### After updating

Nothing to do.

## v0.2.0 — 2026-12-07

A minor release: a new skill, and rules that changed in `orchestrate`, `grill-to-waves` and
`conduct`. The two entries dated 2026-12-07 in `CHANGELOG.md` have the detail.

### After updating

Run the installer again, so `review-request` and the new `conduct` and `orchestrate` scripts are
installed, then restart the session. `/conduct` lines with `+ watch` keep working; its forge targets
need `jq`, and `glab` or `gh`.

### Added

- **`review-request`:** reviews someone else's pull or merge request, or answers the review on your
  own. Every finding and reviewer comment is checked against the code; comments, replies and
  approvals stay drafts until you say to post them.
- **`orchestrate/scripts/diff-guard.*`:** fails new comments in code and code files grown past a
  line cap; the ticket gate, verification and the close run it when the standards in force ask.
- **`conduct`:** runs any skill's command in a new or existing pane, and a finished grill's launch
  lines; `/conduct` with no lead map does only that. `scripts/open-slot.*` builds a 2x2 grid,
  `scripts/read-session.*` reads a session in one call, and `+ effort <level>` sets the effort of
  the sessions it starts.

### Changed

- **`orchestrate`:** a finding that breaks a written rule is hard at the close; a repeated close
  reviews only the new diff; a repository whose tickets write no tracked file has no integration
  branch.
- **`grill-to-waves`:** a fact in the brief is a claim a scout checks; a question names where its
  term lives; a ticket's write surface is complete by `git grep`.
- **`conduct`:** the watcher also covers held sessions, review requests and pipelines; a wake with
  nothing to decide is one line; work outside the run goes to a side session.
- **README:** shortened; installer reference moves to `INSTALL.md`, releasing to `RELEASING.md`.

## 2026-12-07 — a reviewer for requests, a conductor that starts any command, a shorter README

### Added

- **`review-request`:** reviews someone else's pull or merge request, or answers the review on
  your own. It checks out the head, checks every finding and every reviewer comment against the
  code, fixes and pushes what a reviewer rightly asks, and keeps every comment, reply and approval
  a draft until you say to post it. It resolves no thread and changes no draft flag; a fix that
  reaches past its comment goes to you as a proposal. `FORGE.md` holds the GitHub and GitLab
  commands.
- **`conduct`, *Commands*:** ask the conductor to run any skill's command line, such as
  `/grill-to-waves`, `/orchestrate`, `/review-request` or `/ship-it-to`, in a new pane or an
  existing one, or to run the launch lines a finished grill printed. A paired run's lead map
  becomes its run. `/conduct` with no lead map starts and tracks commands and side tasks only.

### Changed

- **README:** a page of what each skill does, how to install and how to use them. The flags, where
  each piece lands, linking a clone, MCP servers, status and tests, the Matt Pocock collection and
  the Codex specifics move to `INSTALL.md`; cutting a release moves to `RELEASING.md`.

### After updating

Run the installer again so `review-request` is installed; restart the session.

## 2026-12-07 — checks before closes, a conductor that watches more and holds less

From a retro over a week of paired runs: the owner corrected new code comments by hand at least
four times, one close took four rounds and about twelve hours over findings a script could have
caught, a brief's unchecked fact cost a whole follow-up run, and the conductor's user typed
"sudah saya jawab" or "tolong pantau" about thirty times.

### Added

- **`orchestrate/scripts/diff-guard.*`:** a diff-scoped check that fails new comments in code and
  code files grown past a line cap, tool directives and generated files excepted.
- **`conduct/scripts/read-session.*`:** one read of a session — status, `seq`, outcome line, whether
  the user answered after its last message, and that message.
- **`conduct/scripts/open-slot.*`:** opens a slot of the conductor's grid, labels it and starts its
  session; it refuses a fifth pane and refills a replaced slot in place.
- **`conduct`, `+ effort <level>`:** the sessions it starts run at that effort (Claude Code).

### Changed

- **`orchestrate`:** when the standards in force ban new comments or cap file length, the ticket
  gate, the orchestrator's verification and the close run `diff-guard`. The close review grades a
  finding that breaks a written rule — the repository's, the user's standards file, a row of a
  table of patterns a review rejects — as hard; a repeated close reviews only the diff since the
  last reviewed commit and keeps every earlier grade.
- **`orchestrate`:** a recorded gate run stands across commits that only regenerate spec mirrors. A
  process is stopped by its recorded PID, a `pkill -f` pattern gets the same bracket as `pgrep`, and
  a cleanup runs as its own command.
- **`grill-to-waves`, Stage 1:** a fact in the brief that a decision rests on is a claim, checked by
  a scout against live state; a question names where its term, flag, file or record lives.
- **`grill-to-waves`, `SESSIONS.md`:** a surface is complete when `git grep -l` for everything the
  ticket changes hits only `writes:` paths or paths the ticket names as left alone.
- **`grill-to-waves` and `orchestrate`:** a repository whose tickets write no tracked file gets
  `Integration branch: none, base <base>` and closes at *tickets closed*: no mirror, no push and no
  docs-only review request.
- **`conduct`:** the layout is a 2x2 grid with the conductor top-left and three slots, each half the
  width. The watcher also covers held sessions, review requests (`<folder>!<n>`) and pipelines
  (`<folder>@<sha>`), and prints `settled <target> <state>`; `watch.ps1` takes `-Targets` and still
  accepts `-Sessions`. Under `+ watch` the run stops only when nothing is in flight, held or ready.
- **`conduct`:** a wake with nothing to decide reports in one line; a question already answered in
  its pane is not relayed; a new instruction to an idle session follows a `/compact`; work outside
  the run goes to a side session with a brief file, tracked like a launch. Stage 0 accepts a parent
  repository that keeps the run's repositories as untracked clones.

### After updating

Nothing to do. `/conduct` lines with `+ watch` keep working; forge targets need `jq`, and `glab` or
`gh`.

## v0.1.1 — 2026-12-05

A patch release.

### After updating

Nothing to do.

### Changed

- **`orchestrate`:** a gate that waits on another process uses a check that cannot match its own
  wait loop, such as `pgrep -f '[g]o test'`.
- **`grill-to-waves`, `PAIRED.md`:** a note under the run order names such a check in that form.
- **CI and the release workflow** check out with `actions/checkout@v7`.

## 2026-12-05 — a wait loop that cannot find itself

### Changed

- **`orchestrate`, *Merge the batch*:** a gate that waits on another process first (another
  session's heavy gate, say) uses a check that cannot match its own loop. `pgrep -f` reads every
  command line, the waiting shell's included, so `until ! pgrep -f 'go test'` never ends: bracket
  one character of each alternative (`'[g]o test'`), keep the plain words out of the loop's
  messages, and print what the check matched before the first sleep. Two sessions of one paired run
  each waited on their own loop before this rule, one of them for more than an hour.
- **`grill-to-waves`, `PAIRED.md`:** a note under the run order that has a session wait for another
  repository's process names the check in that form.

## 2026-11-21 — actions/checkout v7

### Changed

- **CI and the release workflow** check out with `actions/checkout@v7`, which runs on Node.js 24.
  `@v4` ran on Node.js 20, which GitHub has deprecated and was forcing onto Node.js 24 with a
  warning on every job.

## v0.1.0 — 2026-11-21

The first tagged release. It ships everything in `CHANGELOG.md` up to this release: the seven-stage
`grill-to-waves` pipeline, `orchestrate`, `conduct`, `ship-it-to`, `daily-recap` and `jira-comment`,
the fourteen executor, scout, clerk and scribe agents for Claude Code and Codex CLI, the statusline,
and the two installers.

Versions follow SemVer. Before 1.0.0, a minor release may change the rules or the installers' flags;
its entry says what to do under *After updating*.

### After updating

Nothing to do for an installed copy. The README's one-liners now install the latest release; the
`raw.githubusercontent.com/…/main/` one-liners still work and install `main` as it stands.

### Added

- **Installers attached to each release.** Every GitHub Release carries `install.sh` and
  `install.ps1` whose `--ref` (`-Ref`) default is the release's own tag, so the installer and the
  tree it clones always come from the same release. The one-liners fetch them from
  `https://github.com/jefrykurniaone/grill-to-waves/releases/latest/download/`, or from
  `…/releases/download/vX.Y.Z/` to pin one.
- **`.github/workflows/release.yml`.** Pushing a lightweight `vX.Y.Z` tag on `main` runs CI, then
  `.github/scripts/prepare-release.sh` takes the notes from the `## vX.Y.Z` section of
  `CHANGELOG.md` and stamps the installers, and the release is published as latest. An annotated
  tag, a tag off `main`, or a missing or empty section stops it before anything is published.
- **`tests/test-release.sh`**, run by CI: the notes, the stamp, and each refusal.

### Changed

- **CI** runs on branch pushes and pull requests, and as the first job of a release; a tag push no
  longer runs it twice.
- **The installers' clone** without a local checkout passes `-c advice.detachedHead=false`, so a
  tag ref no longer prints Git's detached-HEAD note.

## 2026-11-21 — Linked installs, and a Playwright browser that is there

The installers take `--link` (`-Link`): from a clone, every skill folder, agent file and
`statusline.js` they would copy becomes a symbolic link to the clone's own, so an edit made to an
installed skill lands in the clone's working tree instead of drifting from it. On Linux,
`--with-playwright-mcp` now registers Playwright with a browser that exists: Chrome where Playwright
looks for it, else a Flatpak Chrome, else Playwright's own Chromium.

### After updating

To keep editing the installed skills in place, run the installer from your clone with `--link` on
each machine (`./install.sh --target both --link` or `./install.ps1 -Target both -Link`); it backs
up the copies it replaces. On Windows that needs Developer Mode with PowerShell 7, or an elevated
shell. Without `--link`, run it again as usual.

On Linux without `/opt/google/chrome/chrome`, a `playwright` server registered earlier still points
at the missing Chrome, and the installer keeps a server it already has. Remove it
(`claude mcp remove playwright -s user`, `codex mcp remove playwright`) and run the installer again
with `--with-playwright-mcp`. With `--browser chromium` in the note, run
`npx playwright install chromium` once.

### Added

- **`--link` / `-Link`** (`install.sh`, `install.ps1`). Valid only from a local checkout: run
  through `curl … | bash` or `irm … | iex` it stops with one line before changing anything. A
  target that already links to the checkout is left alone (`already linked`); anything else there is
  backed up or, with `--no-backup`, removed, as a replaced copy is, then replaced by the link. Codex
  skills stay copies, since the installer rewrites them for Codex; Codex agent files are linked. The
  Matt Pocock skills, `settings.json` and the MCP servers are unchanged, and `--project` composes.
  Windows gets symbolic links only, never junctions (*Worktree teardown — the junction trap* in
  `DEFAULTS.md`); both installers create a probe link before anything else and stop, naming
  Developer Mode, when the system refuses it.
- **`linked`**, a fourth `--status` state: a symbolic link that resolves to the checkout's own copy.
  A link to anywhere else reports `differs (links elsewhere)`. The summary line counts it.
- **Tests** in `tests/test-install.sh` and `tests/test-install.ps1`: a link install and its re-run,
  the backup (and `--no-backup`) of an existing copy, `--status` reporting `linked`, a copy install
  replacing the links without touching the checkout, the refusal without a checkout, and the three
  Playwright browser choices. The bash suite also runs `install.ps1` for both when `pwsh` is there,
  under `G2W_REQUIRE_PARITY`.

### Changed

- **`--with-playwright-mcp` on Linux**, for both hosts. With `/opt/google/chrome/chrome` present the
  arguments are as before. Otherwise the first Flatpak Chrome that exists,
  `/var/lib/flatpak/app/com.google.Chrome/current/active/files/extra/chrome` then the same path under
  `~/.local/share/flatpak`, is passed as `--executable-path <path>`; with neither, the server gets
  `--browser chromium` and the installer says to run `npx playwright install chromium` once. Either
  way it prints which it chose. macOS and Windows are unchanged. `G2W_CHROME_ROOT` moves the system
  paths under another root for the tests.
- **An install without `--link` over a link** now unlinks an agent file or `statusline.js` before it
  copies, as it already did a skill folder, so it never writes through a link into its target.

## 2026-11-21 — Solo runs carry less, and a run's landing is checked

A retro over the week's runs found three costs and two gaps. Every `/orchestrate` turn carried the
paired-run, claim-judging and Codex-host protocol that a solo run never reaches, and every
`/grill-to-waves` session read the whole paired-run format. A `+ check` followed by a fresh
`/orchestrate … + all` loaded the 85 KB skill into one context twice. After a run's review request
merged, nothing checked the deployed app or the quality analysis that runs only after a merge, and a
security advisory a build printed was never filed. `/daily-recap` drafted in English for a team
that writes in Indonesian.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`):
the skill folders gained files, and the installer copies whole folders. For `+ landed` to read a
SonarQube analysis, give the session a read-only `SONAR_TOKEN`; without one it reads the job's log.

### Changed

- **Progressive disclosure.** Material only one branch reaches moved behind a pointer that names the
  branch, word for word:
  - `skills/grill-to-waves/PAIRED.md` is the old SESSIONS.md §6, paired runs. SESSIONS.md keeps §1–§5
    and a §6 stub pointing there; every `SESSIONS.md §6` reference now names PAIRED.md.
  - `skills/orchestrate/CLAIMS.md`: the guard's table for a claim found, the one question it asks,
    a move-aside file, and its residual risk. Read whenever the guard or `+ check` finds a claim
    other than this conversation's own, or a move-aside file.
  - `skills/orchestrate/BORROWING.md`: a borrowed working copy and a borrowed walk that died.
  - `skills/orchestrate/HOSTS.md`: hosts without subagent dispatch.
- **`/orchestrate`.**
  - *Arguments*: **a reply carries the next argument.** A `+ check` report, and a stop whose remedy
    the report proposes, end with the reply that runs it in the same conversation (`all`,
    `wave <k>`, `landed`, `go`). A map with no `Integration branch:` line is now such a stop: it
    proposes the line and an amendment, and writes both on `go`.
  - **`+ landed`** (`skills/orchestrate/LANDED.md`): once the review request has merged, it reads the
    merge commit, every job of its pipeline, the analysis behind a failed quality job, each issue
    attributed to the run's code or not, and walks the deployed app with the walker. Failures are
    filed without the run label, linking the map and the merge commit, and recorded on the map in a
    `landed:` entry. It writes no code, takes no claim, and leaves the map's state as it is.
  - *Closing upward*, step 4: **findings outside the run's scope** that no other rule filed or
    stopped on — an advisory, a warning the gate prints and passes, a defect on a surface no ticket
    owns — are filed as their own items without the run label and named in the review request's
    body. They stop nothing.
- **`/conduct`.** Its `+ check` report ends with the reply that launches what is ready.
- **`/daily-recap`.** A *Language* section: the language the user works in with this session, mixed
  with English development terms the way the team writes; English, and a question, when neither
  tells.

## 2026-11-21 — The close reviews the run before it pushes

`/orchestrate` now runs the `code-review` skill at the close, after the gate and the walk and before
the integration branch is pushed. Its Standards axis holds the diff to the repository's documented
standards, its Spec axis to the run's specs. A hard finding stops the push the way a failed close
check does; judgement calls are only recorded.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
It fetches `code-review` with the rest of the Matt Pocock collection; an install with
`--skip-mattpocock` needs `code-review` present already, and the installer now warns when it is not.

### Changed

- **`/orchestrate`.**
  - *Closing upward*, step 4: after the walk, **the review** runs the `code-review` skill on `HEAD`
    against `origin/<base>`, with the run's specs as its spec source. A hard violation of a
    documented standard, or a spec requirement missing or wrong, is filed as its own item and stops
    the close before the push (step 5), then becomes a ticket in a new wave or is waived by the
    owner, recorded like a waived check. Judgement calls (the smell baseline, scope notes) go in the
    map's last log entry and the review request's body, and stop nothing.
  - The map's close condition includes the review, its per-axis totals are recorded on the map's
    execution progress beside the gate, and the review request's body (step 6) carries the totals
    and the judgement calls.
- **Installers.** `code-review` joins the required Matt Pocock skills (`install.sh`, `install.ps1`,
  README *Requirements*).

## 2026-11-18 — The claim names its server, and a held claim is renewed

A working-copy claim now names its pane together with its herdr server, so a pane id is read only
on the server it belongs to, and a session counts only a pane it runs in directly as its own. A
pane on another server, or one a claim names without a server, is never read: the guard asks about
it instead. The "gone" rule counts every pane inside the working copy, and the guard asks about the
open tickets' worktrees only together with a question about the claim.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
Before that, finish or stop every `/orchestrate` session in flight: a claim written by the old rules
names a pane without a server, and costs the next session one question.

### Changed

- **`/orchestrate`.**
  - *The working-copy claim* (Stage 1): the claim file carries `server:` beside `pane:`, and the
    claim line names the pane as `<server>/<pane id>`. The server is a fingerprint, the first 8
    hexadecimal digits of the SHA-256 of the host name and `HERDR_SOCKET_PATH`, so two machines or
    two herdr servers never share a pane id and a map that may be public carries no path. A session
    has an own pane only where it runs in a herdr pane directly: a terminal nested inside one
    (tmux, screen, zellij or an editor's terminal) has none, and reads the outer pane as another
    session's. A claim whose server differs, one naming a pane without a server, and every claim
    where the session has no fingerprint are judged in the table's *pane unreadable* column.
  - *The single-session guard*: the "gone" rule counts every pane whose cwd is the working copy's
    root or any path under it, compared whole path component by whole path component. The open
    tickets' worktrees are asked about only where the guard asks about a claim; where it finds no
    claim, takes a stale one over or renews its own, they go to the reconcile without a question,
    and the one question names the claim's pane with its server.
  - *This conversation's own claim*: a claim carrying the conversation's own token is its own only
    where its server and pane equal the session's own pane, or where neither names one. Every later
    turn that finds it renews it with a new token, which the earlier entry left unstated for the
    held case; where the panes differ it is judged by the table's rows, and a live reading means a
    second process of one conversation, which stops.
  - *A take-over* reads the claim file before it moves it, and stops where the file no longer
    carries the token being taken over. It moves the file aside to `working-copy-claim.<the new
    token>`. *A move-aside file* that the guard does not restore is judged by every guard and
    `+ check` as a claim where a second read still finds it and it holds a claim of this run, by the
    table beside the claim file and the claim line, the strictest verdict holding; one judged stale
    stays for the owner to remove.
  - *The ownership check* also confirms the claim's pane is the session's own, and where the claim
    file is missing restores it from a move-aside file that carries the session's token, so a
    take-over that died mid-move heals at its holder's next check. It runs before every rewrite of
    the execution progress, which then writes the session's own `claimed:` line from its token, never
    the line as re-read: a line a session taken over wrote back over the holder's is healed at the
    holder's next rewrite and stops no one.
  - *This conversation's own claim*: the guard restores this conversation's own claim from a
    move-aside file, as the ownership check does. Where it finds no claim file and a move-aside file
    that a second read still finds carries the conversation's own token and own pane, it creates the
    claim file exclusively with that content, deletes the move-aside file and renews the claim, so a
    take-over that died mid-move, or a release that died mid-way, heals at the holder's next turn.
    Only where the guard restores no move-aside file is a claim line of its own without a claim
    file renewed by creating the file. Where the restore's create fails and the claim file now
    carries the conversation's own token and own pane, the guard deletes the move-aside file before
    it renews, as the ownership check does; otherwise it keeps the file, judged by the table.
  - *Stop rule*: a stop of the guard's own releases nothing, a claim file it restored before the
    stop included.
  - *Its residual risk* (Stage 1) is widened to a claim written under another server or machine, a
    nested terminal that neither renames the terminal program nor sets a multiplexer's marker, the
    window between a take-over's read and its move, and a race in which a resumed conversation's
    restore lands in a live holder's renewal and both stop, at the cost of one prompt.
- **`/conduct`.**
  - Stage 1 reads a claim's pane only where its server equals the conductor's own fingerprint, and
    judges every move-aside file as a claim beside the claim file and the claim line, the strictest
    verdict holding. Its "gone" count includes every pane inside the repository.
  - *Occupied by a session outside the run order* (Stage 2): a claim is a launch's own only where it
    names the conductor's server and that launch's pane, so a claim of another server or naming a
    pane without a server is outside the run order. The reports name the pane with its server and
    whether the file, the line or a move-aside file holds the claim.
  - *A lender that fails the borrow check* names the claim's server and where it is held; a
    move-aside file leaves the borrower waiting on the owner.
- **`/grill-to-waves` and its shared files.**
  - *The borrow check* (SESSIONS §6): the second condition now holds only with all four of no
    registered worktree, no claim file, no move-aside file that a second read still finds and no
    claim line. A move-aside file is a claim standing, a leftover included, and no other session's
    guard removes one: its holder's next guard or ownership check restores it, or deletes it once
    the claim file carries the holder's token again, or the owner removes it.
  - *The residual risk* (SESSIONS §6) adds the nested terminal and the take-over's window to what
    no claim can show or judge without asking. SESSIONS §5 stops on a claim whether the claim file,
    the claim line or a move-aside file holds it.
  - GLOSSARY: an **Own pane** entry, avoiding current pane and focused pane.

## 2026-11-17 — The working-copy claim

An `/orchestrate` session now marks the working copy it acts in, from its guard to its outcome line,
so a second launch there stops or asks first, whichever host runs it. The claim is a file in the
clone's git common directory, which is the only mutual exclusion, and a claim line on the map. The
borrow check and `/conduct` read it, so a lender in use is not borrowed and a repository held by a
session outside the run order is not launched into.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
Before that, finish or stop every `/orchestrate` session in flight: a session on the old rules takes
no claim, and a session on the new rules cannot see it. A map needs no change, because its claim
line appears at the first take.

### Changed

- **`/orchestrate`.**
  - *The working-copy claim* (Stage 1): the claim file, `working-copy-claim` at the top of the
    clone's git common directory, holds the token, run, map, host, time and, under herdr, pane. A
    token names one take: every take, take-over and re-take mints a new one, its time that take's,
    the same as `since`, and the conversation keeps its latest take's token to compare against. The
    map is written and compared in one form: its reference as its tracker writes it (`#54`, or a key
    such as `ABC-12`), or the local map's path from the repository root with no leading `./`. The
    file is created exclusively, so of two sessions taking at once one create fails and stops. The claim
    line, `claimed: <token> since <time> · <host>[ · pane <id>]`, sits on the map's execution
    progress and carries no path and no machine name. The file is the authority. Only a take, a
    take-over and a release write the line: every other rewrite of the execution progress keeps it
    exactly as the map carries it when re-read, so a session taken over cannot write its own line
    back, and a re-read line carrying another token than the session's stops the rewrite with
    nothing written.
  - *Lifecycle*: take before any other write, held while the launch is in flight, a turn that ends
    on `orchestrate: waiting on executors` included, and released as the last act before
    `orchestrate: done` or `orchestrate: stopped — …`, a stop that asks a question included. A
    take-over moves the stale file aside to `working-copy-claim.<token>` and reads it first; a file
    of that name is never a claim, is a leftover only where a second read still finds it, and the
    owner removes it. A later turn of the same conversation, such as an answer to a stop, takes the
    claim again with a new token and compares Stage 1's reads against what the stopped turn left:
    the integration branch's `HEAD`, the execution progress, the worktrees, and the run's tickets'
    states and labels. Where none changed, its guard asks nothing about worktrees that
    conversation registered, and it acts on the answer from where it stopped; where any changed,
    Stage 1 runs in full, with no such exemption.
  - *The single-session guard* reads the claim file and the claim line beside `git worktree list`,
    before Stage 1 writes anything. Its table judges a claim from the pane it names under herdr: with
    no claim file and no claim line, the session takes one; another run's or an unreadable file
    stops, and the owner removes it and its map's claim line; a gone pane, a pane holding no
    agent, the session's own pane, or a turn that ended without
    release is stale and taken over; a `working` or `blocked` agent, or one `idle` or `done` on the
    pause line, is live and stops; an `unknown` pane or a claim without a pane asks. Outside herdr,
    or with the pane unreadable, a claim of this run that would be taken over or stopped on by its
    pane asks instead. Its one question now covers the claim as well as the open tickets' worktrees.
    A claim carrying the conversation's own token is held still, but under herdr only where it
    names no pane or the session's own: where it names another pane whose agent is live, the
    conversation is running in a second process, and the guard stops and names that pane; where
    that other pane reads any other way, the claim is judged by the table's rows. Where the claim
    file and the claim line differ, in token or in pane, each is judged and the stricter verdict
    holds.
  - *The ownership check* confirms the claim file carries this session's token before the tree
    preflight, at each step of the close and at release, in every session but `+ check`. A
    mismatch or a missing file stops with nothing written, and neither file nor line is removed.
  - `+ check` prints the claim file's fields, the claim line, any leftover beside the file and the
    table's verdict, and takes, releases and takes over nothing. It takes no claim, so it skips the
    ownership check and never reports that another session took the working copy.
- **`/conduct`.**
  - Stage 1 reads every repository's claim at every recompute and judges it by `/orchestrate`'s
    table with its own pane reads; it takes, releases, takes over and removes none.
  - *Occupied by a session outside the run order* (Stage 2): a claim the table would stop or ask on,
    which is not the claim of a launch in flight or held in that repository, makes every launch that
    occupies it not ready. A claim the table would take over leaves the launch ready, and its own
    guard takes it over. `+ check`, each wake's report and the stop report name it and say that the
    owner ends that session or removes its claim file and its map's claim line, and under
    `+ watch` a run held only by such claims is a nothing-ready stop.
  - `+ check` prints each repository's claim and any leftover beside the file, counted only where
    a second read still finds it.
- **`/grill-to-waves` and its shared files.**
  - *The borrow check* (SESSIONS §6): the second condition now holds only with all three of no
    registered worktree besides the lender's main working copy, no claim file at the top of its git
    common directory and no claim line on its map. It reads whether a claim stands, never whether
    it is stale, so a stale claim fails it until the lender's next session takes it over or the
    owner removes its claim file and its map's claim line. *A borrow that outlived its session*
    still waives only the first condition,
    and a claim, like a registered worktree, is no walk's leftover, since a borrower takes no claim
    in its lender: a claim still fails the check even for the cleanup launch.
  - *The residual risk* (SESSIONS §6) is narrowed to what no claim can show: an agent session that
    runs no `/orchestrate`, seen only by `/conduct`'s pane read and not at all outside herdr, and a
    claim left by a session that died outside herdr, which costs the next session one question.
  - SESSIONS §5 stops on a second agent session found by its registered worktree or by a live
    claim. `/grill-to-waves` Stage 5's *How this is executed* names the claim beside one agent session per
    working copy.
  - GLOSSARY: a **Working-copy claim** entry, avoiding lock, session lock and marker.

## 2026-11-17 — Parked launches, complete merge-batch exits and a clean cut

A paired run no longer holds a launch whose tickets went to a human: it parks the launch and says
how it ends. A borrowed working copy is checked before it is used and stays lent after its
borrower's session dies. A merge conflict, a failed pinned check and a third failed hand-back each
take a path, a dropped irreversible ticket settles the dev database with the owner, and the
integration branch is cut without the base as its upstream.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
An integration branch cut before this change has the base as its upstream until the next preflight
removes it. A ticket stopped on a third hand-back before this change carries no label, so label it
`ready-for-human` by hand before the next session, or its reconcile reads the worktree as a lost
report. A paired run's held launches are re-read as parked where they qualify. A hand-back made
before this change has no `hand-back:` line, so its count restarts from zero.

### Changed

- **`/grill-to-waves` and its shared files.**
  - *The borrow check* (SESSIONS §6) says whether a lender is somewhere a walk can use. A lender
    passes when all three hold: `git --no-optional-locks -C ../<folder> status --porcelain` is
    empty; `git -C ../<folder> worktree list` shows no registered worktree besides its main working
    copy; and its `HEAD` matches its map's state, read through its own tracker. The check only
    reads, and a read that keeps failing fails its condition.
  - *A borrow that outlived its session* (SESSIONS §6): a map's `borrowing <folder> since <time>`
    line holds the lender against every launch but its borrower's own repository's, even after the
    borrower's session died. That launch alone has the check's first condition waived on that
    lender, and its cleanup removes the line.
  - SESSIONS §5 says a third failed hand-back sends the ticket to `ready-for-human`, handled as a
    breach is, and no longer that it changes no label. It also says the count of hand-backs is
    kept on the map's execution progress, so it survives the session, and a surviving
    `ready-for-agent` worktree is read as rework in progress where the map counts hand-backs for it.
  - Stage 6's hand-started launch line waits for every lender to pass the borrow check, for a
    lender held by a `borrowing` line, and for its own repository's earlier steps. A parked launch
    keeps its own repository only.
  - DEFAULTS, *Verifying a high-consequence ticket*: the go-ahead bullet points at the dev
    database question. The rule is unchanged.
  - TRACKERS: an other tracker is never detected by Stage 0. Its record is the owner's, written by
    hand before planning, and `/orchestrate` never writes it.
- **`/orchestrate`.**
  - *The runtime walk*: a borrowed walk runs the borrow check first, and the lender's tree is
    re-read once its app is stopped, restoring only the app's own rewrites and stopping on any
    other path. A failed row that names no ticket now has a path.
  - Stage 1 gains *A borrowed walk that died*, run after the single-session guard and before any
    other Stage 1 wait or stop. It stops the leftover app, re-reads the lender's tree, reports the
    walk's data as possibly left in its dev database, and only then removes the `borrowing` line.
    An app that cannot be stopped is a stop that keeps the line.
  - *Merge the batch* step 2: an attributable conflict is resolved and named in the wave report;
    any other conflict is aborted, its ticket dropped with no reset, and handed back for a rebase
    once the batch records green. The delivery contract and the rework paragraph say why that
    rebase is allowed.
  - Step 4: a failed pinned-check row is attributed as a red whole gate is, by reading its
    failures against the batch's diffs. One that points at no ticket merge is a stop: the defect
    is filed and no green point is recorded. *Closing upward* step 4 does the same for a check
    pinned to the close, before the push.
  - One stripping rule, *When the stripping ends*, which *The integration branch* and the stop rule
    point at. A reset and re-run leaves out every ticket the batch has dropped, for a conflict, a
    breach or a third failure.
  - A third failed hand-back goes to `ready-for-human` with its findings posted, then is handled
    as a breach is. *Verify*, the teardown, the stop rule (which stops at the end of the wave) and
    the outcome-line examples agree.
  - A `dev database:` line (Stage 1, `+ check`, *Merge the batch* steps 4 and 5, and *The dev
    database after a dropped irreversible ticket*). The go-ahead question carries three answers,
    and a refusal writes the line with its answer before it swaps the labels. A reset and re-run
    carries the answer out before the walk, a line with no answer is asked again, `+ all` stops on
    it, and the green point replaces it.
  - Hand-backs are written through to the map's execution progress the moment they are spent, as
    `hand-back: #<n> <k> of 2 @ <sha> — <finding>`, one line per ticket, updated in place and
    removed once the ticket is recorded green or its label is swapped. Stage 1 reads a line as
    rework in progress rather than a lost report, so the count survives a session and never
    restarts from zero. `+ check` prints each line, and the wave report and the ticket's closing
    note name the hand-backs it took.
  - A failed check pinned to the close is a stop before the push, and the owner can waive it for
    this run. The waiver is recorded on the execution progress as `waived: <check> — <reason>` and
    named in the review request. A red gate at *Closing upward* step 4 is a stop with a report.
  - *A borrowed walk that died* runs only once the single-session guard has cleared, and a stop of
    the guard's own does no cleanup and leaves the `borrowing` line standing.
  - The integration branch's upstream is read with `git for-each-ref`, whose empty answer is an
    answer and not a failed read, in Stage 1, the preflight and `+ check` alike.
  - *The integration branch* is cut with `git switch --no-track -c <integration branch>
    origin/<base>`. Preflight step 4 unsets any upstream other than `origin/<integration branch>`
    and names it in the wave report, `+ check` reports an upstream and writes nothing, and a
    resumed close keeps its post-push upstream.
  - *Merge the batch* step 3 writes the tracker record only for a tracker Stage 0 detected.
- **`/conduct`.**
  - *Ready* now includes the borrow check for each lender, a `borrowing` line on a lender, and
    wave order. It reads each lender as `<folder>` from the conductor's own folder.
  - A launch is parked when its session's turn ended on `orchestrate: done` or `orchestrate:
    stopped` and every open ticket it names is `ready-for-human` or waits on an open blocker.
    A parked launch occupies its own repository only, its session is free and its slot may be
    reused, and `+ check`, every wake's report and the stop report name it with its three ways out:
    re-plan, close, or go on without it.
  - A launch let out of parking is ready again and relaunched, and after a context clear a launch
    that reads as held but names a ticket with a kept branch is asked about.
  - `orchestrate: done` reads the same in Stages 1 to 4: free where its launch has landed, and held
    or parked where a ticket it names is still open. A parked launch's stop report is relayed to
    the user, who may answer in that tab or through `/conduct`.
  - An unreadable map's report says the read failed, is retried at every recompute, and that the
    owner restores access to that tracker. A lender held by a `borrowing` line is reported with the
    launch that clears it, rather than as waiting on the owner.
  - Stages 1 to 5 read labels, open blockers and kept branches, and recognise parked in `+ check`,
    slot reuse, the watcher and outcome lines, and the stop.
- **`GLOSSARY.md`.** *Lender* joins, and *Tracker record* now holds for every tracker, with the
  record of a tracker TRACKERS has no commands for describing them in prose.
- **Agent definitions.** No agent definition changed.

## 2026-11-16 — Borrowed working copies, ignored run paths and complete batch exits

A paired run's walk can now use another repository's running app, by borrowing that repository's
working copy while no session runs there. The run's own paths no longer show in `git status`, and
every way out of a merge batch now says what it re-runs and what it keeps.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
A paired map written before this change carries no `peer:` entries and no `borrows` suffixes, so a
walk there that needs another repository's app is a stop until the declaration is added on the ticket
and in the run order.

### Changed

- **Borrowing and occupying in a paired run.** A ticket's `runtime:` takes `peer:<folder>` entries
  beside `dev-db` or `dev-server`, never beside `none`, so such a ticket is always walked, and the
  run order's `· borrows <folder>[, <folder>]` suffix carries those of every ticket of the
  repository wave a launch runs. `/grill-to-waves` prints each paired launch line with its borrows,
  and a launch started by hand goes only while no session runs in a repository it occupies. `/conduct` defines *ready* by occupying: a launch occupies its own
  repository and every repository it borrows, symmetrically, and a held launch keeps occupying. A
  launch counts as in flight from its launch line, so readiness is recomputed within one pass, and a
  launch deferred by a dialog goes out only while still ready. `+ check` prints the borrows. The
  runtime walk gains *A borrowed working copy*: the lender's recorded commit must be at `HEAD` with a
  clean tree or the walk waits, the app is started and stopped by the lender's own runbook, nothing is
  written there, and an undeclared need or an app that will not start is a stop. The stop for an
  undeclared need names the `peer:` entry and the `· borrows` suffix to add before the launch runs
  again.
- **The run's own paths stay out of `git status`.** The worktree and scratch folders, and `.scratch/`
  where the tracker is local, are appended to the clone's local exclude file when not yet ignored, and
  nothing is committed. `/orchestrate` applies it at preflight and names what it added, `+ check`
  reports it, and `/grill-to-waves` applies it to `.scratch/` at Stage 0. In a paired run, planning
  also appends that entry to another repository's clone, through `git -C ../<folder>`, when it
  writes that repository's local tracker.
- **The tracker record's layout.** `docs/agents/issue-tracker.md` now has a fixed layout in
  TRACKERS: a title, one paragraph, *Structure*, *Labels* and *Operations*. `/orchestrate` writes it
  to that layout in *Merge the batch*. The record names the tracker and how items, labels and links
  are recorded on it, and its *Operations* rows point at TRACKERS' commands; only a tracker TRACKERS
  has no commands for has each operation described in its record.
- **The ways out of a merge batch.** A red fast gate, a red whole gate and a failed walk row all
  take one path: reset to the recorded commit, sync from the base wherever it holds commits the
  recorded commit lacks, and run the merge steps again without the ticket, which keeps
  `ready-for-agent` and its worktree for the rework. A refused go-ahead takes the same path once the
  refusal is recorded, labels swapped and comments posted first, and a session that resumes after a
  refusal whose re-run did not finish completes that re-run rather than stopping. An
  `awaiting go-ahead:` line blocks dispatch, and `+ all` stops on it. A breach, whether reported or
  read from the diff, drops its ticket; the rest of the batch goes green and the session stops at
  the end of that wave.
- **The `ready-for-human` teardown.** A ticket handed to a human has any uncommitted change in its
  worktree committed onto its branch as a work-in-progress commit, then its worktree torn down but
  its branch kept and named in the wave report, and reconcile leaves that branch alone.
- **Two glossary terms.** *Borrowed working copy* and *Tracker record* join the glossary.

## 2026-11-16 — One integration branch per run

Every run now delivers through a single integration branch and a single review request, instead of
one pull request per ticket. Tickets merge into the integration branch locally, the whole gate runs
on it, and the first push is the close.

### After updating

Run the installer again on both hosts (`./install.ps1 -Target both` or `./install.sh --target both`).
Finish a run already in flight before installing: the updated `/orchestrate` stops on a map with no
`Integration branch:` line, and a map written before this change has none.

### Changed

- **One integration branch per run.** It is cut from `origin/<base>` at the first wave's preflight
  and recorded as `<integration branch> cut at <sha>`. Worktrees branch from the last green point
  recorded per merge batch, never from the base, and ticket branches never nest under it.
- **Nothing is pushed until the close.** Tickets merge locally with a `Merge #<n> ` commit, which is
  also what Stage 1 reconciles against, bounded to the run's own merges.
- **The sync from the base.** The branch merges the base in at every dispatch preflight and before
  the review request, with attributable conflicts resolved and product decisions a stop.
- **One review request per run, optionally a draft.** It opens at the close from the integration
  branch to the base, in the order the orchestrate skill gives: delivery notes, mirror pass, final
  sync, whole gate, push, request. `Run closes at:` settles draft or ready, and a no-forge close
  ends at *branch ready* or *merged*. A resumed close never opens a second request.
- **Executors commit and report.** They never push, never open a review request and never touch the
  integration or base branch; the Codex no-network caveat is gone. An irreversible ticket Fable did
  not verify waits for the user's go-ahead before its wave is recorded green.
- **Mirrors are written by the run.** Planning commits nothing. The spec template opens with an
  `As of <date>: written against <base> @ <sha>.` line, each spec's mirror lands on the integration
  branch after the batch holding its first ticket, and the close regenerates each one whole. No
  `docs/` branch and no docs pull request. *Base branch*, *Integration branch* and *Spec mirror*
  join the glossary.

### Removed

- The team shape and `+ team`, `+ spec` and `+ tail`. Solo and paired are the two shapes.
- The Sessions table, `exclusive:` and assignee handling. SESSIONS renumbers around collision,
  worktrees, breach and paired runs.

## 2026-11-13 — A narrower second verification

The second verification of a high-consequence ticket was a full review on the most expensive tier.
In one five-ticket run it cost close to half of what the five executors cost together, mostly in
reading and in re-running gates the batch gate runs anyway. It now checks what can escape the net,
on the tier that check needs.

### After updating

Run the installer again (`./install.ps1 -Target both` or `./install.sh --target both`). An open map
needs no edit; a ticket whose map names one clause keeps the verifier that clause selects.

### Changed

- **The verifier follows the strongest clause.** Adversarial, irreversible, or a decision left to the
  executor: `executor-fable-high`, as before. Run-wide only, with the design settled in the ticket:
  `scout-opus-high`, because checking an implementation against a written design is a diff review.
- **The brief lists its checks.** The invariant each clause names, and each decision the executor
  made that the ticket did not settle. Scope against `writes:`, layering, regenerated files and lint
  stay with the orchestrator's diff read and the batch gate. A probe runs only where reading leaves a
  check undecided, and the verifier is done when every listed check has a verdict with its evidence.
- **A re-verification reads the delta**: the diff since the verified commit, the findings to close,
  and the original checks for whatever the rework touched, on the same agent.
- **The map names every clause a ticket meets**, since the verifier follows the strongest.

## 2026-11-10 — Opus session floor, Fable per ticket, Haiku for narrow agents

The most capable model is now spent per ticket instead of per session, so the pipeline runs on an
account without Fable and costs less on one that has it.

### After updating

1. Run the installer again (`./install.ps1 -Target both` or `./install.sh --target both`) and
   restart the session. It installs the two new agents and removes the two retired ones, backing
   them up first.
2. Replace `scout-sonnet-medium` with `scout-haiku-medium` wherever a repository's own `CLAUDE.md` or
   `AGENTS.md` names it.
3. An open map needs no edit. A ticket still labelled `executor:fable` + `effort:medium` falls back to
   `executor-opus-medium`, which is where the new rule sends it, and a ticket planned at
   `effort:xhigh` still dispatches.
4. Optional, Claude Code only: `/advisor fable` in a session below Fable.
5. `/conduct <lead map>` now launches what is ready and stops. Add `+ watch` for the earlier
   behaviour of running the whole order, and `+ sessions <n>` for more than two repositories at once.

### Changed

- **Session floor.** The session that plans, orchestrates and verifies runs on the frontier tier
  (Opus) at `high`. It replaces "the most capable model available — Fable, then Opus": no step
  requires Fable. `/orchestrate` stays at `high`; `/grill-to-waves` may run at `xhigh` for a paired
  run, a run of many specs, or one that settles a seam several tickets compose.
- **The Fable tier is narrower.** A ticket is *high-consequence* when it is irreversible, run-wide or
  adversarial. It is `executor:fable` only when it also leaves a decision open to the executor. With
  the design settled it runs on Opus.
- **Every high-consequence ticket gets a second verification** in a fresh context before it merges,
  whichever tier ran it: `executor-fable-high` with a brief that writes nothing, or `scout-opus-high`
  where Fable is unavailable. An irreversible ticket that Fable did not verify waits for the user's
  go-ahead before the push.
- **`xhigh` is earned, never planned.** Tickets are planned at `medium` or `high`. A hand-back for a
  reasoning failure at `high` is re-dispatched at `xhigh` on the same tier. `low` and `max` are not
  executor levels, and `DEFAULTS.md` now says why.
- **An executor that stops on a decision reports one question.** The orchestrator re-grades the
  ticket to Fable where Fable is available, and otherwise decides and names the decision in the wave
  report.
- **Executors dispatch no sub-agents**: `disallowedTools: Agent` on Claude Code, and the executor
  body's own instruction on both hosts.
- **`/orchestrate + check`** also prints the session's model and effort, the advisor, any environment
  variable that overrides an agent file, and every high-consequence ticket with the executor and the
  second verification it will get.
- **Precedence.** `DEFAULTS.md` names `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` and
  `CLAUDE_CODE_EFFORT_LEVEL`, which override an agent file's `model` and `effort`.
- `SESSIONS.md` states the one-session-per-working-copy rule without reference to an earlier
  protocol.

### Changed — `/conduct`, sized for one laptop

- **No watcher unless asked.** Plain `/conduct` launches what is ready, reports, and stops; Stage 1
  and `+ check` never arm one. `+ watch` keeps the run going.
- **One watcher for the whole run** instead of one process per session. It takes every session as
  `<name>:<seq>`, polls once a minute instead of every twenty seconds, exits after an hour without a
  settle instead of waiting indefinitely, and waits through `orchestrate: waiting on executors` by
  itself, so a pause no longer costs the conductor a turn. A held session gets no watcher, and none
  outlives the stop.
- **One tab, split.** The sessions `/conduct` starts run in panes split from its own tab — the
  conductor on the left, two slots stacked on the right, labelled `conduct:<folder>` — instead of
  one new tab per repository. A slot is closed and reused for the next repository once its session
  is free. `+ tabs` keeps the earlier layout, and a session beyond the second gets a tab.
- **Two sessions in flight** by default instead of five; `+ sessions <n>` changes it.
- **Five executors per session**: the launch line carries `+ ceiling 5` when a map plans more.
- **Ticket states** are read through `clerk-haiku-medium` where it is installed.
- **The stop report** marks the sessions whose repository has no launch left as safe to close.
- `watch.ps1` takes `-Sessions <name>:<seq>,…` and `watch.sh` takes `<name>:<seq> …`; the earlier
  `-Agent`/`-AfterSeq` and positional forms are gone.

### Fixed

- **A merge subject carries the ticket as `#<n>`**, on a local tracker too. `/orchestrate`'s
  reconcile grep matches that form, and a sandbox run showed one orchestrator writing
  `merge ticket 02 …` instead, which the grep would not have found.
- **`tests/check-docs.ps1` also checks agent frontmatter.** A plain YAML value holding a colon
  followed by a space fails to parse, and the host then registers no agent for that file, silently.
  Two descriptions written for this change had one, and the test run caught it.

### Added

- **`scout-haiku-medium`** — the locate scout, on the narrow tier (Luna on Codex).
- **`clerk-haiku-medium`** — runs a gate command and condenses its output, reads the tracker into a
  table, drafts a closing comment or log entry from facts the brief supplies, copies a spec body into
  its mirror. It decides, posts and commits nothing; the orchestrator judges and posts.
- **The advisor as a host capability** in the `Hosts` table: a Claude Code session below Fable may
  set Fable as its advisor, and its sub-agents inherit it. No step depends on it.
- `GLOSSARY.md`: *High-consequence ticket*, *Session floor*, *Narrow tier*, *Clerk*.
- This file.

### Removed

- **`executor-fable-medium`** — a fully specified high-consequence ticket runs on Opus.
- **`scout-sonnet-medium`** — replaced by `scout-haiku-medium`, the same job on the narrow tier.

Both are on the installers' retired list, so a copy left by an earlier install is removed.

### Unchanged

The three executor tiers and their labels, Opus as the default tier for judgment, the rule that
Fable is never a scout, the Codex mapping of the three executor tiers, and worktree teardown, which
stays with the orchestrator or `executor-sonnet-medium` and is never a clerk chore.

### Sources

Host facts were read from the Claude Code documentation on 2026-11-10: the advisor tool and its
pairing rules, sub-agent frontmatter (`disallowedTools`, `effort`), sub-agent nesting, and the model
and effort precedence.

### Tested

On 2026-11-10, before the merge, against three throwaway repositories with one paired run on a local
tracker, under herdr with Claude Code: `/orchestrate + check`, `/conduct + check`, `/conduct`,
`/conduct + watch` through to the close of all three repositories, and one `/orchestrate` run on an
Opus session whose high-consequence ticket was verified by `executor-fable-high`. Not exercised: Codex,
a remote tracker, a runtime walk, a hand-back to `xhigh`, an account without Fable, and a session
that sits `idle` at the pause line — herdr kept reporting `working` while executors ran.
