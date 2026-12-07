---
name: review-request
description: Review someone else's pull or merge request, or answer the review on your own: check out its head, check every claim against the code, fix what a reviewer rightly asks, and draft each comment or reply for you to post.
argument-hint: "<request> | respond [<request>]"
disable-model-invocation: true
---

# Review request

```
/review-request <request>              review someone else's request
/review-request respond [<request>]    answer the review on your own; with none named, the current branch's
```

A **request** is a GitHub pull request or a GitLab merge request: its URL, `#<n>` or `!<iid>` in the
current repository, or `<owner/repo>#<n>` / `<group/project>!<iid>`. Both modes hold to three rules:

- **A draft until the user's word.** Every comment, reply and approval is a draft: shown to the user,
  kept in the drafts file (*Drafts*), and posted only once the user says to, as written or as they
  edit it. Code is the exception in respond mode: fixes are committed and pushed to the user's own
  branch without asking.
- **A comment is a claim.** Your own finding, a reviewer's comment, a failed job's message: each is
  checked against the code at the request's head before it becomes a comment, a fix or a reply.
- **The request's state is the user's.** Nothing here merges, changes the draft or ready flag, or
  resolves a thread: resolving is the reviewer's act. An approval goes out only on the user's word.

[FORGE.md](FORGE.md) holds the commands for each forge: read it at Step 1, and again when posting.

## Step 1 — Read the request

1. Resolve the forge from the remote's host (GitHub: `gh`, GitLab: `glab`), the request from the
   argument, and your own login on that forge.
2. Read in one pass: title, author, state, draft flag, source and target branch, head sha and diff
   refs, description, the head pipeline and its failed jobs, whether it conflicts with the target,
   and every discussion with its anchor and resolved flag.
3. Read the rules for public text: the repository's agent files (`AGENTS.md`, `CLAUDE.md`,
   `CONTRIBUTING.md`) and those of the workspace above it, for the request template, the language,
   what a comment may cite, and any check a request's description must pass, such as a diagram
   renderer. With no rule on language, write in the language the request's discussion uses.

Stop and report when the request is merged or closed: it gets no comment. Review mode on a request you
authored: say so and offer `respond`. Respond mode on someone else's: say so and offer the review.

Done when: forge, request, author, state, branches, head sha, pipeline, and the number of unresolved
threads are each named in one line.

## Review mode

### Step 2 — Check out the head

Fetch the request's head into a new detached worktree outside the user's working copy (FORGE.md), and
pin the **base**: `git merge-base origin/<target> <head sha>`. Every finding is read at the head sha.

### Step 3 — Review

- Run `code-review` with the base as its fixed point: its Spec axis reads the description and the
  issues it links, its Standards axis the repository's documented standards.
- Where those standards ban new comments or cap a file's length, run the sibling `orchestrate`
  skill's `scripts/diff-guard.sh <base> --no-comments --max-lines <n>` (`diff-guard.ps1` on Windows)
  in the worktree. Each hit is a finding to judge, not a verdict.
- Run every description check Step 1 found.
- A failed pipeline job is a finding: the job, and the log lines that say why.
- Read the discussions already there: a point someone raised is not raised again; agreeing with it is
  a reply in its thread.

Then check each finding against the code at the head: its line is in the diff (an inline comment
anchors only on a diff line), the claim holds once the code around it is read, and the rule it cites
says what the finding says it does. A finding that fails any of the three is dropped.

Done when: every finding left has an **anchor** (path, line, side) or is marked general, a severity
(**blocking**: must change before merge; **suggestion**; **question**), and the rule or evidence it
rests on.

### Step 4 — Draft the review

One comment per finding: what is wrong, why (the rule, the spec line, the failing case), and the
change that fixes it. Cite only what the author can open: files at the head commit, commits,
requests, issue keys. This session, local notes and trackers on this machine stay out.

The verdict: **request changes** when a finding is blocking, **comment** when the findings are only
suggestions and questions, **approve** when there are none. An approval's body is one line: `LGTM`.

Write the drafts file and show the user the verdict and each comment with its anchor. Wait for the
word.

### Step 5 — Post

On the user's word, read the head sha again. When it moved, say so, re-anchor each comment on the new
diff, drop the ones the new commits settled, and show the user what changed before posting. Post as
FORGE.md says, then report each comment's link.

## Respond mode

### Step 2 — Collect what needs an answer

One numbered list, each item with its link:
- every unresolved thread whose last note is not yours (one you answered last waits on its reviewer);
- each failed job of the head pipeline;
- a conflict with the target branch;
- each description check from Step 1 that fails.

Done when: the list holds every such thread, job, conflict and check, or says there are none.

### Step 3 — Triage

Check each item's claim against the code at the head, then give it one verdict:

| Verdict | When | Then |
|---|---|---|
| **fix** | The claim holds, and the change stays inside what the comment names. | A commit, and a reply naming it. |
| **answer** | A question, or a point already handled. | A reply with the evidence: file and line, commit, test. |
| **dispute** | The claim does not hold. | A reply with the evidence that it does not: the code, the spec line, a test. |
| **ask** | What the reviewer wants is unclear. | A reply asking the one thing that settles it. |
| **owner's call** | The right change reaches past the comment: behaviour it did not name, a contract, a spec, a migration, another repository. | A proposal to the user; nothing changes until they decide. |

A failed job is a **fix** when the change broke it and an **answer** when it did not (a flaky test,
the runner, an outage), with the log lines that show which. A conflict is a **fix**. With an owner's
call in the list, show the user the triage before Step 4 and fix only what they clear.

### Step 4 — Fix

Work on the request's source branch in a worktree outside the user's working copy, after pulling the
remote head, since a reviewer may have pushed to it.

- One commit per fix, in the repository's commit convention, saying what it answers.
- A conflict: merge the target into the branch unless the repository's rules say rebase, with
  `resolving-merge-conflicts` when it is more than trivial. A rebase needs a force push, and that goes
  to the user first; every other push is plain.
- Before pushing: the repository's gate green on the new head, and Step 3's diff checks of review
  mode over the new commits. A gate nobody ran is not green.

Done when: every **fix** has a commit on the pushed head, and the gate's command and result are noted.

### Step 5 — Draft and post the replies

One reply per item, in its own thread: for a fix, what changed and the commit; for the rest, the
evidence or the question. Write them to the drafts file, then show the user the triage (item,
verdict, commit or reply), the gate, the pushed head and the drafts. Wait for the word.

On the user's word, post each reply in its thread (FORGE.md). Report the links and what still waits:
the owner's calls, the threads waiting on their reviewers, the pipeline of the pushed head.

## Drafts

One file per pass: `.scratch/reviews/<repository>-<request number>-<review|respond>-<head sha, 8>.md`
when the repository has a `.scratch/`, otherwise in the system temp directory. Each comment or reply
carries its anchor or thread id, so posting needs no second read. A posted file stays as it is; the
next pass writes its own.

## Red flags

- *"The reviewer says so"*: a claim. Read the code first.
- *"While I am in there"*: a change no comment asked for is the owner's call.
- *"It is fixed, resolve it"*: resolving is the reviewer's.
- *"It is only a comment"*: it is public text under the user's name. Draft it, then wait for the word.
- A comment anchored on a line outside the diff, or on a head that has since moved.
- A reply that says fixed with no commit, or a gate reported that never ran.
