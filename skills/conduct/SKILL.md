---
name: conduct
description: Drive a paired run — one run slug across several repositories — from one pane in herdr, the TUI or the app, starting /orchestrate in each repository's own pane in the lead map's run order, start any skill's command you ask for in a pane of its own, and hand every decision back to you.
disable-model-invocation: true
---

# Conduct

You are the **conductor** of a paired run: one run slug delivered in several repositories, each with
its own working copy, tracker, map and `/orchestrate` session
([../grill-to-waves/PAIRED.md](../grill-to-waves/PAIRED.md)). You run in herdr, the herdr TUI or the
herdr app, and start those sessions in their panes there, in the order the lead map's *Run order
across repositories* gives; [RUNTIMES.md](RUNTIMES.md) gives each command under either. Without
`+ watch` you
launch what is ready, report, and stop; under `+ watch` you also sleep until a session settles and
start what that releases. Each orchestrator owns its own run: dispatch, verification, merges, its map
and its close. You own the schedule only: any other work the user asks for goes to a session of its
own, a skill's command line as that command (*Commands*) and anything else through a brief
(*Side tasks*), so every repository edit and every executor stays a session's. Every decision
stays the user's: you **relay**, verbatim, and leave unanswered what you were not told to send.

```
/conduct                             no run: start and track the commands and side tasks you ask for
/conduct <lead map>                  launch what is ready now, report, and stop
/conduct <lead map> + watch          every remaining launch: wake when a session settles, launch what that releases
/conduct <lead map> + step <G>       the launches of one named step
/conduct <lead map> + check          read-only: the launches, panes and sessions, and what is ready
/conduct <lead map> + sessions <n>   up to n sessions in flight instead of two
/conduct <lead map> + tabs           one tab per repository instead of splitting your own tab
/conduct <lead map> + bypass         the sessions you start skip permission prompts (Claude Code)
/conduct <lead map> + effort <level> the sessions you start run at that effort (Claude Code)
```

`+ watch`, `+ tabs`, `+ bypass`, `+ effort`, `+ step` and `+ sessions` combine.

**The numbers are sized for one laptop**: two sessions in flight, five executors in each, no
background process unless you ask for one. Each executor runs the gate in its own worktree, so the
peak is ten test and build runs at once. **The layout is one tab**: you and up to three slots, in a
2x2 grid with you top-left under the herdr TUI, and in the split the app chooses under herdr-core
(Stage 3, *The slots*).

The lead map is a path, or a tracker reference prefixed by its repository's folder (`portal#12`):
your working directory is no repository, so a bare `#12` resolves nowhere. Without one there is no
run: Stage 0 still holds, and Stages 1 to 5 wait until the user names a lead map or a grill you
started publishes one (*Commands*).

## Stage 0 — Preconditions

1. **The runtime**, by the rule `/orchestrate` Stage 1, *The runtime*, states: the herdr TUI inside
   a TUI pane (`HERDR_ENV` is `1`), whatever else the rule names; otherwise herdr-core where
   `HC_TERMINAL_ID` is set, which means you run inside a herdr-core terminal, a herdr app pane.
   Either one proceeds. Under neither, say that `/conduct` runs only inside herdr, the herdr TUI or
   the herdr app, and stop. Every command below is that runtime's, as [RUNTIMES.md](RUNTIMES.md)
   gives it, and you drive only sessions of that runtime.
2. Read your runtime's guide (RUNTIMES.md, *Read the guide*): the `herdr` skill under the herdr
   TUI, and under herdr-core `hc --skill`, with `herdr-app --skill` for the layout commands, in its
   place. Its CLI and safety rules govern every command of that runtime below.
3. Your working directory is the folder that holds the run's repositories, outside every one of them:
   `git rev-parse --show-toplevel` names none of them (it fails there, or names a parent repository
   that keeps them as untracked clones). Inside one of them you would be a second agent session in
   its working copy: say so and stop.
4. Under `+ bypass` or `+ effort`, you run on Claude Code. On any other host, say that they are
   Claude Code only, and stop.
5. Under herdr-core, you run on Claude Code and start Claude Code sessions only. Where you run on
   Codex, say that `/conduct` starts no Codex session under herdr-core, because a session that
   reports no status reads as `unknown`, and stop. Refuse a request for a Codex session
   (`--kind codex`) with the same reason.

Done when all of them hold.

## Stage 1 — Read the run

1. **The lead map**: its run slug, its *Paired runs* line and its *Run order across repositories*,
   in the format of PAIRED.md, each launch in a cell read with its `· borrows` suffix where it
   carries one. A lead map without the run order is a stop: say what is missing.
2. **Every repository's map**, through that repository's own tracker, from inside that repository
   ([../grill-to-waves/TRACKERS.md](../grill-to-waves/TRACKERS.md)): its execution-progress section,
   any `borrowing <folder> since <time>` line included (Stage 2),
   its in-flight ceiling, and the state of every ticket the run order names: open or closed, its
   labels and whether it waits on an open blocker, as the tracker's frontier read gives them, and
   for each open ticket, the branch its comments name as kept where one does (`/orchestrate`
   *Record, close, tear down*). The ticket states are a
   table with no decision in it: where `clerk-haiku-medium` is installed, give it one brief per
   repository — run the tracker's list command from inside that repository, return each named
   ticket's state as printed, touch nothing in the tree — and read them yourself where it is not.
   For every lender a launch borrows, read what the borrow check needs (PAIRED.md): from its
   map, the cut, the recorded commit, the base and whether the map is open or closed; from its
   working copy, the check's reads, run from your own folder as `git -C <folder>` — PAIRED.md
   writes `../<folder>`, the view from a sibling repository:
   `git --no-optional-locks -C <folder> status --porcelain`, `git -C <folder> worktree list`, its
   claim (below) and its `HEAD`, with `origin/<base>` where its map records no cut. Fetch nothing
   there.

   **Every repository's claim** (`/orchestrate` Stage 1, *The working-copy claim*), at every
   recompute: its claim line, `claimed: …`, from the execution progress just read, and its claim
   file, `working-copy-claim` at the top of the directory that
   `git -C <folder> rev-parse --path-format=absolute --git-common-dir` prints, run from your own
   folder. An absent file is no claim; a file that is there and cannot be read is the table's
   unreadable one. Read every `working-copy-claim.<token>` file beside it too, a **move-aside
   file** (`/orchestrate`'s CLAIMS.md, *A move-aside file*): another session's take-over or release
   passes through that name for an instant, so only one that a second read still finds is
   evidence. One that a second read still finds and that holds a claim of this run is judged as a
   claim, beside the claim file and the claim line (step 4); any other is a leftover.
3. **Panes**: every pane, listed (RUNTIMES.md, *List panes*). A repository's pane is the one whose
   folder is that repository's root; where there are several, ask which. Under herdr-core it is a
   terminal shown in the app, one carrying a `herdr.space` label, and one holding only a shell — its
   read `no-agent`, or a shell at its prompt on its screen — is ignored: you never start a session
   inside an existing herdr-core terminal, so that repository has no pane. A repository without a
   pane gets a slot in
   your own tab when its launch is ready (Stage 3, *The slots*), and this stage creates none. Under
   `+ tabs`, put every repository without a pane into one question instead, and create a tab only
   for those the user agrees to, labelled with its folder (*Create a tab*). Under herdr-core a tab
   comes with its session, so it is created at that repository's launch (Stage 3).
4. **Each repository's session**, the agent in its pane under the name Stage 3 gives it:
   - none, or a shell at its prompt (`no-agent` under herdr-core): no session yet;
   - `working` or `blocked`: in flight;
   - `idle` or `done`: read it (*Reading a session*, Stage 4). The pause line means in flight, and
     `orchestrate: done` free where its launch has landed. `orchestrate: stopped`, or `orchestrate:
     done` with a ticket the launch names still open, means held, or parked instead where the launch
     it ran qualifies (Stage 2), and a parked launch's session is free. A session that never ran
     `/orchestrate` is free; any other ending is held.

   Tell the user about every one that is `blocked` or held. This stage arms no watcher. An agent
   under any other name — under herdr-core, any other terminal of that repository running an agent,
   named or not, which you address by its terminal address — is the
   user's own session in that working copy: name it and ask whether to drive it, which clears its
   conversation before each launch (Stage 3), or wait, because a second session there is the
   collision SESSIONS.md stops on. Under herdr-core, any other terminal in that repository's root that
   reads `unknown` and is not a shell at its prompt, such as an editor or a Codex session started
   by hand, is named to the user and asked about, as the user's own session is. Go-aheads, the
   owner's go-on past a parked launch (Stage 2) and relays from before a context clear are kept
   nowhere: ask for them again.

   Then judge each repository's claim — its file, its line and every move-aside file judged as a
   claim (step 2) — by the table in `/orchestrate`'s CLAIMS.md and the rules under it (*A claim found*), as
   that repository's next launch's guard would, read-only,
   with your own runtime's pane reads: the pane list above, the pane the claim names
   (RUNTIMES.md, *Read a pane*: under herdr-core by CLAIMS.md, *A pane read under herdr-core*), and
   for `idle` or `done` its last outcome line (*Reading a session*, Stage 4). Read the pane a claim
   names only where the claim's server equals your own server fingerprint, computed as
   `/orchestrate` Stage 1, *The server fingerprint*, computes a session's, a core one under
   herdr-core: a claim whose server differs, a claim naming a pane
   without a server, and every claim where you have no fingerprint are judged in the table's *pane
   unreadable* column. Each of the file, the line and every such move-aside file is judged, and the
   strictest verdict holds: a stop over a question, a question over a take-over (*A move-aside
   file*). A move-aside file judged stale stays a leftover for the owner to remove, since the
   launch's guard neither takes it over nor removes it. A claim is *of this run* when its `run:`
   is the run slug and its `map:` is that repository's map, the one its launch line names
   (Stage 2), in the one form a claim writes it (`/orchestrate`'s CLAIMS.md, *A claim found*): the
   map's reference as its tracker writes it (`#54`, or a key such as `ABC-12`), or the local map's
   path relative to that repository's root with no leading `./`, never prefixed by its folder.
   The row for a claim naming the guard's own pane, and the rule for one carrying its own token with
   that claim's renewal (*This conversation's own claim*), are that guard's alone: skip them. Where
   the *gone* rule sets aside the guard's own pane, set aside the panes of your launches in flight
   or held in that repository, and count every other pane whose cwd is that repository's root or
   any path under it, compared whole path component by whole path component as that rule compares
   it: under herdr-core every terminal on the core, by either folder that rule reads. Each verdict
   is a take-over, a stop or a question, and Stage 2 says what it does to the
   launches. You take, release, renew, take over and remove no claim: it is its session's, or the
   owner's.

Done when every repository in the run order has a pane, waits for a slot, or was declined a tab by
the user, or under herdr-core waits for the tab the user agreed to; has a session state and its
claim judged; every ticket the order names has a state read
from its tracker; and every lender has the reads its borrow check needs.

**`+ check`** prints exactly that — every launch with its state (Stage 2) and its borrows, each
parked launch as *A parked launch* (Stage 2) says, each
borrowing launch's borrow check per lender with the condition that failed where one did, each
`borrowing` line as Stage 2 says, each
repository's pane and session, each repository's claim — the claim file's fields, the claim line,
every move-aside file judged as a claim with its fields, the pane each names with its server, and
the table's verdict with the pane read behind it — and any leftover beside the file for the owner
to remove, each repository occupied by a session outside the run order as Stage 2 says, the
repositories without a pane, and what is ready with the reply that launches it in this conversation
(`watch` or `step <G>`, with the `+ tabs`, `+ bypass`, `+ effort` or `+ sessions <n>` the check was
given) — and stops. A reply naming an argument is that invocation, for the same lead map, from Stage 0,
since a new `/conduct` loads this file into the same context again. It creates, starts and sends nothing,
and takes, releases, renews, takes over and removes no claim.

## Stage 2 — Launches and their states

The unit is the **launch**: one repository wave of one step, `<repository> · <wave> · <tickets>`,
followed by `· borrows <folder>[, <folder>]` where its walk borrows another repository's working copy
(PAIRED.md). Its launch line is `/orchestrate map <that repository's map> + wave <k>`, with
the repository's own wave number, and `+ ceiling 5` appended when that map states an in-flight
ceiling above five. A map's lower ceiling stands. A repository that needs more than five at once is
launched by the user with its own `/orchestrate` line, outside this run's schedule. A launch is:

- **landed** when every ticket it names is closed;
- **released** when everything its step's *Released by* names is closed, each ticket read on its own
  tracker, never inferred from a map's prose. A cell that releases a wave in parts releases it once
  every part holds; the owner's go-ahead is a question for the user, asked once; `—` is released
  from the start;
- **in flight** from its prompt until its session's turn ends on anything but the pause line
  `orchestrate: waiting on executors`;
- **held** while its session's turn has ended on `orchestrate: stopped`, on no outcome line, or on
  `orchestrate: done` with a ticket still open, and it is neither parked nor let out of parking
  (*A parked launch*, below). It waits on the user, who answers or resumes that session in its
  pane or through you (Stage 4, *Relay*); from then it is in flight again;
- **parked** when it has not landed, its session's turn has ended on `orchestrate: done` or
  `orchestrate: stopped — …`, and every ticket it names that is still open carries
  `ready-for-human` or waits on an open blocker. A turn that ended on no outcome line stays held.
  Where its repository shows no session, or one whose last launch line is another launch's, a
  launch that is released, and whose own repository's earlier steps are landed or gone on without
  (*ready*, below), is parked on that ticket condition alone: its launch line would dispatch none
  of those tickets;
- **ready** when it is released, not landed, in flight, held or parked, every launch of its own
  repository in an earlier step has landed or is parked with the owner's go-on (*A parked
  launch*), no other launch in flight, held or parked occupies a repository it occupies, no other
  repository's `borrowing` line holds one (below), no session outside the run order occupies one
  (*Occupied by a session outside the run order*, below), and, where it borrows, every lender
  passes the borrow check (PAIRED.md). That order inside one repository is read from the
  steps, so it holds even where a later step's *Released by* names only other repositories'
  tickets, which is all it names.

A launch **occupies** its own repository and every repository it borrows: one session per working
copy. The rule is symmetric — a launch that borrows a repository waits on that repository's launch
in flight or held, and that repository's next launch waits on the borrower — and a held launch keeps
occupying; a parked one keeps its own repository only (below). A launch that borrows nothing
occupies its own repository alone: one session per repository, its waves in order.

**A parked launch** occupies its own repository and none of those it borrows. Its walk is over, so
its lenders are free; its own repository is kept so that the owner re-plans before that repository
builds further, as a solo session stops at the end of a breach's wave (SESSIONS.md §5). A
`borrowing` line its map still carries holds that lender all the same (*A borrow that outlived its
session*, below). Its session is free: nothing is pending in it, so its slot may be reused (Stage 3)
and it is not one of the sessions in flight. `+ check`, every full wake report (Stage 4) and the
stop report (Stage 5) name each parked launch with its stop report where it ended on one, its
`ready-for-human` tickets, the branch each one's comment names as kept, every other open ticket
with the blocker it waits on, and the three ways out, all the owner's:

1. **Re-plan**: the owner re-labels the ticket `ready-for-agent`. The launch is no longer parked,
   is ready by the usual rule and is relaunched; its orchestrator's reconcile deals with the kept
   branch (`/orchestrate` Stage 1).
2. **Close**: the owner closes the ticket. The launch lands once every ticket it names is closed.
3. **Go on without it**: the owner tells you to go on without the launch. It then counts as
   landed for occupying and for wave order, for this conductor session only; after a context clear,
   ask again, as for go-aheads (Stage 1). The ticket stays `ready-for-human` and still blocks
   whatever its edges block.

A way out that leaves the launch neither landed nor parked — a ticket re-labelled, or a closed one
whose closing unblocks another — has **let it out of parking**: the turn that parked it holds it no
more, so it is ready by the usual rule and is relaunched. After a context clear that turn reads like
one that waits on an answer: where a launch reads as held on `orchestrate: done` or `orchestrate:
stopped — …` and a ticket it names has a kept branch in its comments, ask the user whether it was
parked, and read it as let out of parking only on a yes.

**A lender that fails the borrow check** makes its borrower not ready, and the report names the
lender and the condition that failed, and where it is a claim, the claim's time, host, and pane
with its server, and whether the claim file, the claim line or a move-aside file holds it. The
second condition counts every move-aside file that a second read still finds as a claim standing,
a leftover included (PAIRED.md), and no guard removes one: a live holder's next guard or
ownership check restores its own as its claim file (`/orchestrate` Stage 1, *This conversation's
own claim* and *The ownership check*), and any
other stays until the owner removes it: for such a file the report says the borrower waits on the
owner, whatever the lender's launches do.
The lender's own launch goes by its own state: a session that died mid-batch reads as no session
(Stage 1), and the claim it left as one the table takes over, so its launch is ready and is
relaunched before its borrower, its guard taking that claim over, and its orchestrator's Stage 1
brings the lender back to its recorded commit; one whose turn ended awaiting a go-ahead is held on
the user. Where no launch of the lender is ready, in
flight or held, and no `borrowing` line holds it, nothing scheduled will make it pass, and the
report says the borrower waits on the owner, who clears the condition. A lender a line holds is
reported as *A borrow that outlived its session* says, naming the launch that clears it. Under
`+ watch` that is a nothing-ready stop like any other (Stage 5).

**A borrow that outlived its session.** While a map's execution progress carries `borrowing
<folder> since <time>`, read from the map again at every recompute, `<folder>` is still lent
whatever that map's session is doing (PAIRED.md): the line holds it against every launch but
its own repository's — the lender's own, and any third repository's that borrows it. A launch of
the map's own repository is what clears the line, in its orchestrator's Stage 1, so it is ready by
the usual rule with the borrow check's first condition waived on `<folder>`. A map whose read
keeps failing holds every lender its repository's launches borrow as if it carried the line,
waives nothing, and the report says the read failed, is retried at every recompute, and that the
owner restores access to that tracker. `+ check` and every full report name each line read, the
lender it holds and the launch that clears it. Where the map reads and no launch of that
repository is ready, in flight or held, they say the lender waits on the owner, who does that
cleanup, or has a session of that repository do it, and sees the line removed.

**Occupied by a session outside the run order.** A repository is occupied by a session outside the
run order while a claim read there (Stage 1) is one the table would stop or ask on, and is not the
claim of a launch you have in flight or held in that repository; a move-aside file judged as a
claim (Stage 1) is a claim here and below. A claim is such a launch's own where it is of this run
and names the server and pane of the session that runs that launch: your own server fingerprint
(Stage 1), a core one under herdr-core, since every session you start runs on your own server, and
the pane that session runs in, under herdr-core its terminal address. The user's own session
(Stage 1) holding a claim is outside the run order, as is a session
started by hand in another pane or outside herdr, a claim without a pane, a claim of another
server or naming a pane without a server, another run's claim and an unreadable one.
Every launch that occupies that repository — its own repository's next launch and every launch that
borrows it — is not ready, and waits until the claim is gone or the table would take it over. A
claim the table would take over leaves the launch ready by the usual rule, and that launch's own
guard takes it over when it starts, or leaves it for the owner where it is a move-aside file
(Stage 1); a lender's claim still fails its borrow check, stale or not (PAIRED.md), and is
reported as *A lender that fails the borrow check* says. This decides readiness only: a launch
already in flight, held or parked goes by its own state, and what keeps a second session out of a
working copy is each launch's own guard, which runs whatever you decide (`/orchestrate` Stage 1,
*The single-session guard*).

`+ check`, every full wake report (Stage 4) and the stop report (Stage 5) name each such claim — its
time, host, and pane with its server, or that it names none or names a pane without a server,
whether the claim file, the claim line or a move-aside file holds it, and the table's verdict with
the pane read behind it — the launches it holds, and that the owner either ends that session or
removes its claim: its claim file, `working-copy-claim` in that repository's git common directory,
every move-aside file there judged as a claim, and, where its map carries one, the map's
`claimed:` line, since a claim line left alone still reads as a claim. A session ended without its
release leaves its claim behind: under herdr, on your own server, its pane then reads as stale,
and a claim without a pane, or of another server, stays until the owner removes the file and the
line. No watcher covers that session, so a claim gone is seen on the next wake or the next
`/conduct`. Under `+ watch`, a run held only by such claims is a nothing-ready stop like any other
(Stage 5).

Recompute every state on every wake and at every `/conduct`: a ticket can close inside a wave that
later stops, or by hand. In flight at once: two sessions, or the `+ sessions <n>` the user gave —
one to go slower, more than two only on that explicit number. Neither a held session, which waits
on the user, nor a parked launch's, which is free, counts. State the peak in the first report,
sessions in flight times each launch's executor ceiling, because the machine and the rate limit
both see that number.

## Stage 3 — Launch

**The slots.** A repository without a pane runs in a slot: a pane of your own tab labelled
`conduct:<folder>` under the herdr TUI, a terminal labelled `conduct.slot=<folder>` in your own tab
under herdr-core (RUNTIMES.md, *Find your slots*), created only when a ready launch needs it. There
are at most three. Under the herdr TUI they make one grid:
the first beside you at half the width, the second under it so you keep the left column full
height, and the third under you, making a 2x2 with you top-left. Under herdr-core the app chooses
the split. Open every slot with this skill's
script, by its full path; it places the slot (under the herdr TUI it picks the split for that
grid), labels it at once (the label is
how you recognise your slots after a compact or a clear) and starts the session (step 1):

```powershell
powershell -NoProfile -File <this skill's directory>/scripts/open-slot.ps1 <folder> <root> [-Kind codex] [-Replace <pane>] [-AgentArgs '<args>']
```

```bash
bash <this skill's directory>/scripts/open-slot.sh [--kind codex] [--replace <pane>] <folder> <root> [-- <args>]
```

It prints `pane <id>`, `session <name>` and `seq <n>`, the pane a terminal address under
herdr-core. Exit 4 adds `not-ready`, with the reported kind and message under herdr-core: the
session waits on a startup dialog (step 1). Exit 3 is a refusal. Under the herdr TUI the tab already
holds four panes, or is under 120 columns wide, where this run uses tabs and you say so. Under
herdr-core three slots already hold your tab, or `--replace` named a terminal that is no slot:
count your slots again. Under herdr-core, exit 2 also means your terminal has no place in the app
(RUNTIMES.md, *Your own place*), so no slot or tab can be placed: say so.

**Three slots hold any number of repositories.** Every launch starts a fresh conversation (step 2),
so a free session has nothing left to keep. When a ready launch has no slot and all three exist,
replace a slot whose session is free with `--replace <that pane>`: the script ends it (RUNTIMES.md,
*End a slot*), which asks nothing and ends that session at once, and opens the new slot, in the same
place in the grid under the herdr TUI. A slot
is free only when it carries your slot label and its session is free, as a parked launch's is
(Stage 2); a held or blocked session is waiting on the user. With all three slots in flight or held,
the launch waits.

A repository that already has a pane keeps it and takes no slot. Under `+ sessions <n>` above three,
the sessions beyond the three slots each get a tab as `+ tabs` gives every repository.

For each ready launch, in step order, while fewer sessions are in flight than the limit, give its
repository a pane (under herdr-core, a tab's pane comes with its session, step 1) and then:

1. **The session.** Its name is the repository folder lower-cased, every character outside `a-z`,
   `0-9`, `_` and `-` replaced by `-`, prefixed `r-` when it does not start with a letter, cut to 32
   characters, and suffixed `-2` on a clash. A slot's session is the one `open-slot` started; in a
   repository's own pane without one, or a tab's, start it (RUNTIMES.md, *Start a session*), where
   `<host>` is the agent CLI you run on (`claude`, or `codex` under the herdr TUI only, Stage 0).
   Under herdr-core that is always a new tab, labelled into your space, since you never start a
   session inside an existing terminal (Stage 1). Pass no agent
   arguments, so the user's own settings choose the model and the permissions, except two: under
   `+ bypass`, `--dangerously-skip-permissions`, and under `+ effort <level>`, `--effort <level>`,
   after `--` (`-AgentArgs` for `open-slot.ps1`, after the program in a herdr-core start). Claude
   Code takes both only at launch, so a
   session that was already running keeps its own: name each such session in your first report.
   A dialog at start (RUNTIMES.md, *A dialog at start*: `open-slot`'s exit 4 under either) is a
   dialog on that pane. **Folder trust** you answer
   yourself, since the user asked for a session in that repository; under herdr-core it reports
   `blocked` with kind `permission` (RUNTIMES.md, *Folder trust under herdr-core*). Read the screen
   (*Read the screen*), and when it asks whether to trust exactly the root
   you started the session in, choose its yes option with keys (*Send keys*), then read again
   until the session is idle. Any other dialog, such as a sign-in or bypass mode's first-use
   warning, or a trust question for another folder, is the user's: name the pane, with its reported
   kind and message under herdr-core, and go on with the
   other launches. Its launch line goes out once the dialog is answered and the launch is still
   ready (Stage 4).
2. **The clear.** One launch, one conversation: unless you started the session for this launch, send
   it `/clear` first (RUNTIMES.md, *Prompt*), so no earlier wave's context rides into this one.
   Claude Code and Codex both start a fresh conversation in the same process: the session keeps its
   name, its pane and the permission mode it started with. The herdr TUI records no state change;
   herdr-core moves its status from `done` to `idle`, its turn unchanged. Its
   launch is ready, so the session is free and nothing anyone still has to answer is lost. Go on
   once a screen read (*Read the screen*) shows the cleared screen, and under herdr-core once the
   session also reads `idle`.
3. **The prompt**: the launch line (RUNTIMES.md, *Prompt*), in single quotes so no shell expands
   it, with any `'` inside escaped the way your shell does. Read the session (*Reading a session*,
   Stage 4) before you send anything to it: its `seq` is what a watcher starts from.

A launch counts as in flight from the moment its launch line is sent, so recompute readiness
(Stage 2) before the next launch of the same pass: a borrower and the next launch of the repository
it borrows are never both started from one pass.

**There is one watcher.** A single background process covers every target you track: under
`+ watch`, every session in flight or held and every session whose start waits on a dialog; at any
time, every side task's and command's session (*Side tasks*, *Commands*) and every review request or pipeline the user asks
you to watch. Arm it once, after this turn's launches, by this skill's full path, in the background
so its exit wakes you (on Claude Code, `run_in_background`), naming each target:

```powershell
powershell -NoProfile -File <this skill's directory>/scripts/watch.ps1 -Targets <target>,<target>
```

```bash
bash <this skill's directory>/scripts/watch.sh <target> <target>
```

- `<name>:<seq>`, a session in flight or waiting on a dialog, from the `seq` you last read for it,
  its `turn` under herdr-core (RUNTIMES.md, *Watch*).
  It waits through a pause by itself: a session whose last outcome line is `orchestrate: waiting on
  executors` has only handed its turn to its executors.
- `<name>:<seq>:held`, a held session: it settles on any change, which is the user answering or
  resuming it in its pane.
- `<folder>!<n>`, review request `<n>` of that repository, on the forge its `origin` names: it
  settles merged, with `commit <sha>`, the commit it left on its target branch, or closed.
- `<folder>@<sha>`, the pipeline of that full commit, where a merge's deploy jobs run: it settles
  when the pipeline finishes, with `url <url>`.

It polls once a minute and exits when one target settles — at once when one already has, so a
settle between your read and the watcher is never lost (under herdr-core, a change made without a turn in those seconds is not seen: RUNTIMES.md, *Reading under herdr-core*) — printing `settled <target> <state>`. After
an hour with no settle it exits 3, and it exits 1 when a session is gone or a forge stays
unreadable. A parked launch's session is free and gets no watcher. A host without background
commands runs the same check itself at a long interval.

Done when every ready launch is in flight or waits for a slot, and, under `+ watch`, one watcher
covers them and every held session. Without `+ watch`, go to Stage 5.

## Stage 4 — On every wake

The watcher exited. `settled <target> <state>` names what to act on: a session by its state, read
(*Reading a session*, below), a review request or a pipeline by its own bullet. On exit 3, the hour
ran out: read every session in flight or waiting on a dialog the same way, because a session whose turn ended without an
outcome line can still show an old pause line.

- **`working`**, a held target: the user answered or resumed it in its pane. It is in flight again.
- **`blocked`**: a permission prompt or a question on that pane. Tell the user the repository, its
  pane or tab, and what the screen asks, with its reported kind and message under herdr-core. It is
  still in flight.
- **`idle` or `done`, not prompted yet**: the dialog that held its start is answered. Send its launch
  line now (Stage 3, step 3) only while the launch is still ready (Stage 2); otherwise it waits like
  any other launch and goes out on a later wake or `/conduct` once it is ready.
- **`idle` or `done`**: its **outcome line**, the last line of `/orchestrate`'s turn, decides:
  - `orchestrate: waiting on executors`: paused while its executors run in the background. It is
    still in flight.
  - `orchestrate: done`: the launch lands when its tickets are closed. A ticket still open makes it
    parked where it qualifies (Stage 2), and held otherwise.
  - `orchestrate: stopped — …`: when every ticket of the launch is closed it landed anyway, and the
    stop concerns a later step. Otherwise relay its report to the user, whether the launch is parked
    where it qualifies (Stage 2) or held; the user may answer in that tab or through you.
  - No outcome line: the turn ended without saying how, through an API error, a usage limit, an
    interrupt or a context limit. Tell the user, with the screen's last lines. It is held.
- **`unknown`** or **`no-agent`** (herdr-core), or exit 1 (the session is gone): read the pane and
  tell the user. Send a launch line again only after the pane shows it never arrived.
- **`<folder>!<n>` merged**: watch `<folder>@<commit>` in its place. Closed: tell the user.
- **`<folder>@<sha>`**: `success` is a line of the report; any other state goes to the user with its
  `url`.

Then recompute every state (Stage 2), launch what is ready (Stage 3), and arm one new watcher over
what you track, each session from the `seq` you last read for it. A wake with nothing for the user
to decide reports in one status line: what settled, and how many launches are in flight, held and
parked. The full report comes when something changed since the last one that the user acts on — a
question or stop to relay, a launch newly held or parked, a dialog, a session gone, a review request
closed unmerged, a pipeline that did not succeed, a claim or lender newly holding a launch — and
names each parked launch as *A parked launch* (Stage 2) says, and each repository occupied by a
session outside the run order as *Occupied by a session outside the run order* (Stage 2) says.
Without `+ watch`, a wake acts on its target alone and re-arms over the side tasks, commands and forge
targets left. Nothing left to watch means no watcher, and under `+ watch` Stage 5.

**Reading a session**: `bash <this skill's directory>/scripts/read-session.sh <name>` (or
`read-session.ps1 <name>`) prints its `status`, its `seq`, its `outcome` line or `none`,
`user-turn-after` (`yes` when the user typed or answered after its last message) and that message
verbatim, from the transcript herdr names under the herdr TUI, or the one the script finds from the
terminal's folder under herdr-core (its header gives the rule); the screen follows where the session
is blocked, unknown or has no transcript. Under herdr-core a terminal holding no agent reads
`no-agent`, and `error` reads as `done` (RUNTIMES.md, *Reading under herdr-core*). That one call is
the read; a screen read (RUNTIMES.md, *Read the screen*) is for a screen it leaves unclear.

**Relay**: besides `/clear`, `/compact`, `/model`, `/effort` and launch lines, the only input you give a session is what
the user tells you to send, verbatim. Before relaying a session's question or stop, read it again:
one already `working`, or with `user-turn-after yes`, was answered in its pane, and nothing is
relayed. Send text as RUNTIMES.md, *Relay text*, gives it and a dialog choice as keys (*Send
keys*), never with a wait: waiting is the watcher's work, and a second waiter is a second
process. A new instruction from the user to an idle session that is neither its launch nor an
answer to its question goes after `/compact` sent with its wait (*Prompt and wait*), the one wait
you use, since it returns when the compact ends; the instruction then stands on its own.
Approvals, answers and go-aheads you were not given wait for the user.

Under herdr-core, launch lines, command lines, `/clear` and `/compact` go only to a session that
reads `idle`, or `done` once its turn has ended, and are never forced, so none of them can answer a
dialog: `hc` refuses a send to a blocked session (RUNTIMES.md, *Sending under herdr-core*). The
user's verbatim text is forced only into a blocked session whose dialog asks for text, and a
dialog choice goes as keys. Every send of yours arrives untagged, since each is the user's
instruction relayed, never an agent's report (RUNTIMES.md, *Sends arrive untagged*).

## Stage 5 — Stop

Without `+ watch`, stop once this turn's launches are out. Under `+ watch`, stop when every launch
has landed, or when nothing is in flight, held or ready — a run whose only open launches are
parked, waiting on a lender or waiting on a repository occupied by a session outside the run
order, among them. Either way the watcher keeps only the side tasks, commands and forge targets
past the stop: a session of the run that settles afterwards is picked up by the next `/conduct`.

The report names each launch with its state, what every open launch waits on and on whom, each
parked launch as *A parked launch* (Stage 2) says, each repository occupied by a session outside the
run order as *Occupied by a session outside the run order* (Stage 2) says, each
relayed question still unanswered, and the next `/conduct` line — without `+ watch`, the line to run
once a session settles. It names the sessions still running, read from your runtime's list
(RUNTIMES.md, *List sessions*) at the
stop because the user may have closed one meanwhile, by pane label or tab: under herdr-core a
slot's `conduct.slot` label, read with `hc get <terminal> --json` per terminal, since `hc ls`
carries no labels. It marks as safe
to close each one whose repository has no launch left: an idle session still holds memory. The slots
stay open at the stop, and closing them is the user's. A wave that is not in the run order, such as
a follow-up added after planning, is named with its repository's own `/orchestrate` line for the user
to launch. Each repository's closing chain and its promotion stay with its orchestrator and the user.

## Side tasks

A request from the user that belongs to no launch of the run — a promotion, a recording, a review,
notes, a ticket, a tool to set up — is a **side task**, and a session of its own does it. You write
its brief, start its session and track it; the work, every repository edit and every executor are
that session's, so your context keeps the schedule and survives a compact.

1. **The brief**: `conduct-side/<slug>.md` in your scratchpad (on a host without one, in the system
   temp directory), holding the request verbatim, the folder it works in, and its session's name
   and tab once it has them. It is the record a compact keeps: after one, read every brief there.
2. **The session**, in a tab of its own in that folder, labelled `side:<slug>` (RUNTIMES.md,
   *Create a tab*), started there as `side-<slug>` (*Start a session*), with the agent
   arguments and the dialog handling this run's sessions get (Stage 3, step 1), then prompted
   (*Prompt*) with `'Read the brief at <its absolute path> in full and carry it out.'`.
3. **Tracking**: it joins the watcher as `side-<slug>:<seq>`. Relay its questions as any session's
   (*Relay*, Stage 4), and report each settle in one line, its outcome or its question. It ends when
   the user closes its tab.

Done when the brief names a session that holds its prompt and that the watcher covers.

## Commands

A request to run a skill's command line, such as `/grill-to-waves <idea>`, `/orchestrate map <map>`,
`/review-request <request>` or `/ship-it-to stg`, or to run the launch lines a finished
`/grill-to-waves` printed, is a **command**. Its prompt is the command line itself, sent verbatim and
without a brief: the command is the whole instruction.

1. **The repository**: the one the user names, or the one the command's map or request lives in.
   With neither, ask.
2. **The pane**: the one the user names (a slot, a repository's own pane, a side task's tab);
   otherwise that repository's pane or slot; otherwise a new slot (Stage 3, *The slots*), replacing a
   free one when all three exist; and with none free, a tab of its own labelled `side:<slug>`
   (RUNTIMES.md, *Create a tab*). Read
   its session first (*Reading a session*): one in flight, held or blocked is not free, so say so and
   ask where else. A free session gets `/clear` first (Stage 3, step 2) unless the user asked to keep
   its conversation.
3. **The session** starts as a launch's does (Stage 3, step 1). A model or effort the user names for
   the command, in the request or in the workspace's instructions, goes into its agent arguments
   (on Claude Code, `--model <model>` and `--effort <level>`). A session already running gets
   `/model <model>` and `/effort <level>` as prompts instead, and its status line shows both before
   the command goes.
4. **The prompt**: the command line (RUNTIMES.md, *Prompt*), as in Stage 3, step 3.
5. **Tracking**: a grilling session (`/grill-to-waves`, `/grilling`) is the user's conversation in
   its pane and joins no watcher; the user tells you when it is done. Every other command's session
   joins the watcher as `<name>:<seq>`, and each settle is one line of your report, its outcome or its
   question (*Relay*, Stage 4).

**A finished grill's launch lines** are in its session's last message (*Reading a session*;
`/grill-to-waves` Stage 6):
- One repository: send the `/orchestrate` line the user names, in the grill's own pane after its
  `/clear`, so the orchestrator starts on a fresh conversation. With none named, send the
  wave-by-wave line, `/orchestrate map <map>`, and name the other two in your report.
- A paired run: its lead map becomes your run, with the modifiers this `/conduct` was given. Go to
  Stage 1; the grill's pane is now the lead repository's pane.

Done when the command's session holds its prompt and, unless it is a grill, the watcher covers it.
