# Forge commands

The commands `/review-request` reads and posts with. `-R <repo>` (both CLIs) reaches a request outside
the current repository. A body longer than a line, and every JSON body, goes in a file passed to the
CLI: a double-quoted shell string eats backticks, `$name` and apostrophes.

## GitLab (`glab`)

| What | Command |
|---|---|
| You | `glab api user`: `.username` |
| The request | `glab api projects/:id/merge_requests/<iid>`: `.title`, `.author.username`, `.state`, `.draft`, `.source_branch`, `.target_branch`, `.sha`, `.diff_refs` (`base_sha`, `start_sha`, `head_sha`), `.has_conflicts`, `.detailed_merge_status`, `.head_pipeline` (`id`, `status`, `web_url`), `.description` |
| Failed jobs | `glab api 'projects/:id/pipelines/<pipeline id>/jobs?scope[]=failed'`: `.[].id`, `.name`; the log: `glab ci trace <job id>` |
| Threads | `glab api --paginate --output ndjson projects/:id/merge_requests/<iid>/discussions`: per line `.id` and `.notes[]` (`.author.username`, `.body`, `.system`, `.resolvable`, `.resolved`, `.position`). Unresolved: `.notes[0].resolvable` and not `.notes[0].resolved`. System notes answer nothing. |
| Head into a worktree | `git fetch <remote> refs/merge-requests/<iid>/head`, then `git worktree add --detach <path> FETCH_HEAD` |

Posting:

- An inline comment opens a thread: `glab api -X POST projects/:id/merge_requests/<iid>/discussions
  --input <file>`, the file holding `body` and `position`: `position_type` `text`, `base_sha`,
  `start_sha` and `head_sha` from `.diff_refs`, `old_path` and `new_path`, and the line: `new_line`
  for an added line, `old_line` for a removed one, both for an unchanged line of the diff.
- A general comment: the same endpoint with `body` alone.
- A reply in a thread: `glab api -X POST
  projects/:id/merge_requests/<iid>/discussions/<discussion id>/notes --input <file>`, `body` alone.
- Approval: `glab mr approve <iid> --sha <head sha>`, refused when the head moved. Its `LGTM` is a
  general comment of its own.

## GitHub (`gh`)

| What | Command |
|---|---|
| You | `gh api user --jq .login` |
| The request | `gh pr view <n> --json title,author,state,isDraft,headRefName,baseRefName,headRefOid,body,mergeable,mergeStateStatus` |
| Checks | `gh pr checks <n>`; a failed run's log: `gh run view <run id> --log-failed` |
| Threads | `gh api graphql` on `repository.pullRequest(number:).reviewThreads(first: 100)`: `id`, `isResolved`, `path`, `line`, and `comments(first: 50)` with `databaseId`, `author.login`, `body`. REST has no resolved flag. Comments outside a review: `gh pr view <n> --json comments`. |
| Head into a worktree | `git fetch <remote> pull/<n>/head`, then `git worktree add --detach <path> FETCH_HEAD` |

Posting:

- The whole review in one call: `gh api -X POST repos/{owner}/{repo}/pulls/<n>/reviews --input
  <file>`, the file holding `commit_id` (the head sha read just before posting), `event` (`APPROVE`,
  `REQUEST_CHANGES` or `COMMENT`), `body`, and `comments`, each with `path`, `line`, `side` (`RIGHT`
  for an added or unchanged line, `LEFT` for a removed one) and `body`.
- A reply in a thread: `gh api -X POST repos/{owner}/{repo}/pulls/<n>/comments/<comment id>/replies
  -F body=@<file>`, where the comment id is the thread's first comment's `databaseId`.
- A reply to a comment outside a review: `gh pr comment <n> --body-file <file>`.
