# Claims found by the guard

The single-session guard of [SKILL.md](SKILL.md) Stage 1 reads this file whenever it finds a claim
file or a claim line other than this conversation's own claim, or a move-aside file beside the claim
file; `+ check` reads it for the same finds. It holds the table that judges such a claim, how a
pane is read under herdr-core, the one question the guard asks about it, what a move-aside file
is, and what the guard cannot see.

**A claim found** — a claim file, a claim line, or both — is judged by this table. A claim is *of
this run* when its `run:` is this run's slug and its `map:` is this map's reference in the one
form a claim writes it and every reader compares it: the map's reference as its tracker writes it
(`#54`, or a key such as `ABC-12`), or the local map's path relative to the repository root with no
leading `./` (`.scratch/<run-slug>/map.md`). Under herdr, under either runtime or inside a TUI
pane ([SKILL.md](SKILL.md) Stage 1, *The runtime*), the pane a claim names is read only where the
claim's server equals this session's server fingerprint ([SKILL.md](SKILL.md) Stage 1, *The
working-copy claim*), since a pane id means something only on its own server: a herdr TUI server
or a herdr-core core. It is read with the commands of the server that fingerprint names. Inside a
TUI pane (`HERDR_ENV=1`), where it names a herdr TUI server, read it read-only, with the herdr
skill's read commands, as `/conduct` reads a session: `herdr pane list` in every workspace says
whether the pane exists and what its cwd is, and `herdr agent get <pane>` gives its agent's state.
Under herdr-core, where it names a core, read it read-only with `hc`: `hc get <pane> --json` gives
the terminal's state, its reported status, its pid and its foreground, read by *A pane read under
herdr-core* below, and `hc ls` lists every live terminal on the core. Under either runtime, for
`idle` or `done` its last outcome line is read as `/conduct` Stage 4, *Reading a session*, reads
it. A claim whose server differs from this session's fingerprint, a claim that names a pane
without a server (one written before claims carried a server), and every claim where this session
has no fingerprint are judged in the table's *pane unreadable* column. **A claim written under the
other runtime** is one of them: its server is not this session's fingerprint, since fingerprints
of the two runtimes never coincide ([SKILL.md](SKILL.md) Stage 1, *The server fingerprint*), so it
is judged in the *pane unreadable* column and asks.

| Found | Under herdr, the pane read on this session's server | Outside herdr, or the pane unreadable: another server, a pane without a server, or no fingerprint here |
|---|---|---|
| No claim file, no claim line | take | take |
| A claim file of another run or another map, or one that cannot be read | stop; report the file; the owner removes it, and its map's `claimed:` line where that map carries one | same |
| A claim of this run naming this session's own pane, by its server and its pane both | stale: take over, name it in the report | — |
| A claim of this run naming a pane that is gone or holds no agent | stale: take over | ask |
| A claim of this run whose agent is `working` or `blocked` | live: stop, name the pane | ask |
| A claim of this run, `idle` or `done`, its last outcome line the pause line | live: stop | ask |
| A claim of this run, `idle` or `done`, any other last line or none | stale, its turn ended without release: take over | ask |
| `unknown`, or a claim without a pane | ask | ask |
| A claim line without a claim file | judged by the rows above by the line's server and pane where it names both; ask otherwise | ask |

**A pane read under herdr-core** maps what `hc get <pane> --json` says onto the readings the table
above takes. The first row that matches decides, so a reported status is read before the
foreground: a session that `hc run` started directly is its terminal's own process. herdr-core
clears a status only where a root interactive shell returns to the foreground, and a program
started directly keeps its status until it exits, so the *holds no agent* row matches only a root
shell back at its prompt after a reporting program.

| herdr-core says | The table reads it as |
|---|---|
| no such terminal (`hc get` exits 3, `not_found`), or the terminal has finished (`state` is `finished`) | gone |
| status (`status.state`) `working` or `blocked` | `working` or `blocked` |
| status `idle` or `done` | `idle` or `done`: the last outcome line decides |
| status `error` | `idle` or `done`: the turn ended, and the last outcome line decides |
| running (`state` is `live`), no status now (`status` is null), it has reported before (`reported` is true), and its foreground is the terminal's own process (`foreground.pid` equals `pid`) | holds no agent |
| running, no status now, and the row above does not match: a silent program that `hc run` started directly, or a root shell that never hosted a reporting program | `unknown`: ask |

Any other status word, and an `hc get` that fails in any other way, is read as `unknown`, which
asks. The last outcome line comes from the session read (`/conduct` Stage 4, *Reading a session*),
as under the herdr TUI.

A pane counts as **gone** only where no pane whose cwd is this working copy's root or any path
under it, other than this session's own pane, holds an agent that is `working`, `blocked`, or
`idle` or `done` on the pause line. The cwd is compared with the root whole path component by whole path
component, so a sibling folder whose name begins with the root's name never counts. Under
herdr-core every terminal on the core counts, as `hc ls` lists them, those without an app pane
included; its cwd is where it runs now (`foreground.cwd` in `hc get <t> --json`) and where it was
started (`cwd`), and either one at or under the root counts it. Each is read by *A pane read under
herdr-core*, above. Where such a pane exists — one in this working copy, other than this
session's own, holding an agent `working`, `blocked`, or `idle` or `done` on the pause line — the
claim's pane is not gone, and the guard asks instead, under either runtime. Under the herdr TUI the
reason is that a pane moved to another herdr workspace gets a new id, so its old id reads as gone
while its session lives. A herdr-core terminal keeps its address on its core for good, so only that
reason does not arise under herdr-core, never the rule.

**The question is the guard's one question**, widened: it is asked only where the guard asks about
a claim, and then covers the claim and the open tickets' worktrees (SKILL.md Stage 1, *The single-session guard*), and names the claim's
time, host, and pane with its server, or that it names none or names a pane without a server.
Confirmed: take the claim over, and the reconcile handles the worktrees as SKILL.md Stage 1, *Reconcile before dispatching anything*,
says. Not confirmed:
stop. An answer this conversation already holds is not asked again; it covers the worktrees and the
claim's token it named, and a claim with another token is a new question. Where the guard clears —
nothing found, a stale claim, this conversation's own claim, or the user's confirmation — take the
claim, take it over, or renew it, before anything else in this stage writes; where the guard
cleared without a question, the open tickets' worktrees go to the reconcile without one (SKILL.md Stage 1, *The single-session guard*). A
take-over is named in the wave report, or in the turn's report where no wave runs; a renewal of
this conversation's own claim is not. A stop of the guard's own takes nothing and cleans up
nothing; a restore it made before the stop stays, its claim file holding what the move-aside file
held.

**A move-aside file**, `working-copy-claim.<token>` beside the claim file, is the name a take-over
or a release passes the claim file through, never a claim file itself; another session's take-over
or release passes through that name for an instant, so only a file that a second read still finds
is evidence. The guard and `+ check` read every such file, and `+ check` restores none. Where the
guard finds no claim file, one that a second read still finds and that carries this conversation's
own token, and its own pane by that paragraph's rule, is restored and renewed, not judged by the
table (SKILL.md Stage 1, *This conversation's own claim*). Any other one that a second read still finds and
that holds a claim of this run, one kept where the restore's create failed included, is judged by
the table's rows beside the claim file and the claim line, and the strictest verdict holds: a stop over a question, a question over a take-over. One
judged stale stays a leftover: the guard neither takes it over nor removes it, and reports it for
the owner to remove. Any other such file that a second read still finds is a leftover, as a
take-over's or a release's: the guard and `+ check` report it, and the owner removes it.

The guard sees every `/orchestrate` session in this working copy at every moment of its turn,
whichever host runs it: by its registered worktrees while a wave is in flight, and by its claim from
its guard to its outcome line. **Its residual risk** is what it cannot see, or cannot judge without
asking: an agent session that runs no `/orchestrate`, such as the owner working by hand, which
makes no worktree and takes no claim; a claim left by a session that died outside herdr, or written
under another herdr server or on another machine, which it cannot tell stale, so it costs the next
session one question; a terminal nested inside a herdr TUI pane that neither renames the terminal
program nor sets a multiplexer's marker, whose session reads the outer pane as its own pane; a
terminal nested inside a herdr-core terminal that sets none of `TMUX`, `STY` or `ZELLIJ`, which
inherits `HC_TERMINAL_ID`, so its session reads the outer terminal as its own pane; a claim from a
core whose state was wiped, since its core id and so its fingerprint changed, which reads as
another server's and asks; a claim written under the other runtime, which reads as another
server's and asks; under herdr-core, a live session that a terminal's state reads as holding no
agent or gone: an agent backgrounded or suspended (Ctrl+Z) in a root shell, whose status clears; a
silent program started with `exec` from a root shell that has reported, whose pid becomes the
terminal's; and a detached process that outlives its terminal, since an exit does not sweep
detached processes; and, in a PowerShell root or a nested shell, which do not clear a status on the
shell's return, a status left stale by an earlier reporting agent, which the read judges by its
`idle` or `done` row and the last outcome line; and
the window between a take-over's read of the claim file and its move, in which a fresh claim
another session has just written can be moved aside. The guard's restore, which comes before its
judgment, adds a cost in liveness, never a second session: where a conversation whose release died
mid-way is resumed after another session took a fresh claim, and its guard lands between that
holder's move and its create in a renewal, the restore wins the create, the holder's create fails
and it stops, and the restoring guard then stops on the holder's live claim line. Neither proceeds
until the holder's next turn takes the restored claim over as stale, at the cost of one prompt.
