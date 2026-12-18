# GitHub

All GitHub access goes through `gh`, run with the login-shell environment.
`gh` holds the reviewer's credentials, handles SSO for org repositories, and
pages results with `--paginate`. The app never sees a token.

## Reading

| What | Call |
|---|---|
| PR metadata (title, body, author, base/head SHAs, state) | `gh api repos/{o}/{r}/pulls/{n}` |
| Changed files (names and status only — diffs are computed locally, see checkout-and-diff.md) | `gh api --paginate repos/{o}/{r}/pulls/{n}/files` |
| Existing review threads, with resolved/outdated state | `gh api graphql` — `pullRequest.reviewThreads`, since REST has no resolved flag |
| The reviewer's pending review, if one exists | `gh api repos/{o}/{r}/pulls/{n}/reviews`, filtered to `state == PENDING` for the viewer |
| Title, status and author of every open PR, for the sidebar's groups | `gh api graphql` — one `repository(…) { pullRequest(…) { title state isDraft author { login } } }` alias per PR, fifty to a request |
| The inbox: Waiting on You, Your Pull Requests | Four `gh search prs --state=open` runs in parallel — `user-review-requested:@me` (by name), `--review-requested=@me` (by name or through a team), `--assignee=@me`, `--author=@me` — each with one `--repo` per tracked repository (none means all of GitHub), merged by PR with every reason kept |

## Tracked repositories and the inbox

Settings (⌘,) › Repositories lists the repositories the inbox searches, saved
to `tracked-repositories.json` beside `open-pull-requests.json`. Add with
`owner/repo` or any GitHub URL in the repository; remove with − or Delete.
With none tracked, the searches cover every repository — the old behaviour.

`--repo` repeats and GitHub ORs the repositories while ANDing the other
qualifiers, so each reason is one search however many repositories there are.
`--review-requested` includes requests to a team the reviewer is on. A PR that
turns up in two searches (assigned and asked to review) is one item with both
reasons. A team-only request shows in Waiting on You only while Settings ›
Repositories › Include reviews requested from your teams is on (the default);
a PR the reviewer wrote goes to Your Pull Requests whatever else it
matched. PRs already open in the sidebar are left out of both sections — they
are in their status group.

The toolbar's Refresh (⌘R) runs the three searches and the open PRs' status
query together. A refresh asked for while one is running (say, by tracking a
repository) makes the running one go again when it ends.
The sidebar shows those summaries over what an opened PR loaded, which is
fixed at load time; loading a PR refetches its summary so neither is older.
Each summary carries the head commit (`headRefOid`). When Refresh finds the
PR on screen at a different head than it loaded, it reloads that PR (which
shows what changed since the last view); otherwise it refetches only its
threads. Other opened PRs that moved reload when next selected.

## Posting — as built

All drafts go in **one** `POST …/pulls/{n}/reviews`: line comments in
`comments[]`, everything else as sections of `body`. One request means the
review lands whole or not at all — GitHub rejects the entire review (422) if a
single line comment is on a line its diff does not show. `event` is
`COMMENT`, `APPROVE` or `REQUEST_CHANGES`; leaving it out creates a pending
review, finished on GitHub. `commit_id` is the head the plan was made
against.

File-level comments (`subject_type: "file"`) were planned for drafts outside
the hunks, but they exist only on the single-comment endpoint, which posts
immediately as its own review — that would break the one-request rule. Those
drafts go into the summary instead.

### Where each draft goes (`ReviewPlanner`)

| Draft | Goes to |
|---|---|
| Head-side lines in a hunk (added or context) | Line comment, `side: RIGHT` |
| Base-side lines in a hunk (removed or context) | Line comment, `side: LEFT` |
| A range inside one hunk | `start_line`/`start_side` + `line`/`side` |
| A range across two hunks | Its last line only (GitHub refuses a range across hunks), flagged |
| Lines outside the hunks | Summary: path and lines, a permalink at the exact commit, the code quoted, the note |
| A file the PR does not change | Summary, the same way; no link for paths outside the repository |
| Written against an older head | Re-anchored by its quoted lines if they occur **exactly once** in the new head; otherwise the summary, marked "on an earlier commit". Never silently moved. |
| Empty, "Keep private", or already posted | Not sent |

The Post sheet lists every draft with its destination and why, before
anything is sent.

### Preflight

- `gh api user` — who is posting. GitHub refuses approving or requesting
  changes on your own PR, so the sheet offers only Comment there.
- Any `PENDING` review by the viewer — GitHub allows one per PR, and creating
  a second fails. The sheet links to it and disables Post.

### After posting

Posted drafts are kept, marked with the date and the review's URL, and move
to a collapsed "Posted" section. Threads are reloaded.

## Reading threads

`gh api graphql --paginate --slurp` with the cursor variable named
`$endCursor` (gh's convention for GraphQL pagination); `--slurp` cannot be
combined with `--jq`, so the pages are decoded in Swift. A deleted author
comes back as `author: null` and shows as "ghost". Outdated threads keep
`originalLine` and lose `line`; they are listed but not marked in the gutter.

## Replying and resolving

`addPullRequestReviewThreadReply` and `resolveReviewThread` /
`unresolveReviewThread` (GraphQL, by thread id). A reply posts at once, as on
GitHub's own Reply button. In the app, every thread card has a reply field and
Resolve/Unresolve; on the CLI, `review reply <pr> <thread> <body> --yes` and
`review resolve <pr> <thread> [--unresolve]`, with thread ids from
`review threads`. Verified on review#1; see below.

## Verified against GitHub

On KevinMcHugh-soda/review#1, 2026-10-20, with `review post … --yes`: a
single-line comment, a range comment (`start_line` 27 → `line` 37) and a draft
outside the diff quoted in the summary with its permalink, in one review —
https://github.com/KevinMcHugh-soda/review/pull/1#pullrequestreview-5590472535.
All three drafts were marked posted with that URL. Then `review reply` added a
reply to one thread and `review resolve` resolved it; `review threads` read
both back. Posting from the app's sheet goes through the same
`ReviewPublisher.post`, but has not itself been pressed.

Notifications for new requests, assignments, replies and comments are built on
the inbox and one more GraphQL search; see plans/notifications.md.
