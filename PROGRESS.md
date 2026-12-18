# Progress

Read this with [PLAN.md](PLAN.md) to get up to speed.

## Milestone 1 — walking skeleton ✅

The target graph builds, tests pass, both executables run, and the app
launches as a signed bundle.

**Verified on this machine (macOS 15.8.1, Swift 6.1.2, Command Line Tools only):**

- `make check` — compiles with no warnings; `lint-layers` clean
- `make test` — 17 tests pass, including one against the real login shell
- `make run` — `build/Review.app` builds, signs ad-hoc (no `review-dev`
  identity yet) and launches with its menu bar. **The window itself has not
  been visually checked:** `screencapture` from the agent's terminal has no
  Screen Recording permission and captured only the desktop.
- `review doctor`, run under `env -i` with launchd's bare PATH to imitate a
  Finder launch, still finds everything via the login shell:

```
environment: from /bin/zsh -l -i
✓ git      /usr/bin/git                       git version 2.39.5
✓ gh       /opt/homebrew/bin/gh               gh version 2.99.0
✓ gopls    ~/go/bin/gopls                     gopls v0.24.0
– typescript-language-server   not found — npm install -g typescript-language-server typescript
✓ claude   ~/.local/bin/claude                2.1.304 (Claude Code)
```

**What exists:**

- `ReviewCore.PullRequestReference` — parses PR URLs (with `/files`, query,
  fragment, no scheme) and `owner/repo#n`
- `ReviewProcess.Subprocess` — runs a child to completion, draining both
  streams concurrently, with stdin and a timeout that is never confused with
  the child dying of some other signal
- `ReviewProcess.ToolEnvironment` — the login shell's environment, with a
  fallback to well-known tool directories
- `ReviewKit.Doctor` — finds each tool, its version, and whether gh is signed in
- App shell: paste a PR to add it to the sidebar; a footer shows tool status
  with a popover of details
- CLI: `review doctor`, `review version`

## Milestone 2 — read a pull request ✅

Paste a PR; the app asks GitHub about it, clones or updates a blobless bare
clone, diffs merge base → head, and shows the changed files and a
highlighted code viewer with Diff (default) and File modes.

**Verified against real PRs**, in the app (rendered with `REVIEW_SNAPSHOT`)
and headless with `review show`:

```
spf13/cobra#2397  Go   3 files   cold 1.8 s (clone 804K), warm 1.3 s
sindresorhus/ky#881  TypeScript   5 files   1.7 s
```

Go and TypeScript highlight correctly, including method calls, JSDoc blocks
and multi-hunk files; bands, gutter numbers and +/− marks line up. Checked in
dark mode only.

**What exists:**

- `ReviewGitHub.GitHubClient` — PR metadata through `gh api`
- `ReviewGit.GitClient` — git with credentials from gh, no prompts, and
  every diff-format option pinned; `CheckoutStore` — clones staged then
  renamed into place, fetches into `refs/review/…` from `origin`
- `ReviewDiff.UnifiedDiffParser` — renames, binary, mode-only, added/deleted,
  quoted and spaced paths, CRLF, missing newlines, header lookalikes in
  content
- `ReviewSyntax` — tree-sitter for Go, TypeScript, TSX/JS; vendored queries
  (`scripts/vendor-queries.swift`), per-query precedence, spans cut per line
- `ReviewKit.CodeDocument` — the viewer's rows; each side highlighted whole,
  then sliced onto diff rows; whole-file mode maps every unchanged head line
  to its merge-base line
- App: three columns (PRs, files, code); TextKit 1 `CodeTextView` with
  full-width bands; `LineNumberGutter` with base/head numbers and +/− marks;
  View menu: ⌘1 Diff, ⌘2 Whole File, ⌥⌘↓/↑ next/previous file
- CLI: `review show <pr> [path] [--file] [--spans]`
- Dev: `--open`, `--file`, `--mode file` launch options and `REVIEW_SNAPSHOT`

**Tests: 45**, including an end-to-end suite against a fixture repository
whose global git config sets `diff.noprefix`, `diff.mnemonicPrefix`,
`diff.renames=false`, `diff.context=10`, `diff.external`, `color.diff=always`
and `core.quotePath`. It asserts every diff line's number names that exact
line in its side's file. Proven non-vacuous: removing the prefix pins fails
it.

**Not yet:** expanding context between hunks, split (side-by-side) diff, a
file tree for large PRs, light-mode visual check, after-merge via
`git merge-tree` (M3, with worktrees).

## Milestone 3 — navigate ✅

⌘-click to a definition, find references, implementations and callers,
back and forward, for Go and TypeScript, against a checkout of the PR's head.
Whole-file mode now shows the real after-merge text when the base has moved.

**Verified in the app** (scripted with `--navigate`, rendered with
`REVIEW_SNAPSHOT`):

- spf13/cobra#2397: Jump to Definition on `cmd.CommandPath()` in an added
  line → `command.go:1465`, a file the PR does not change, centred and
  selected, header "Not changed in this PR", Back enabled.
- spf13/cobra#2397: Find Callers on the new `NoDuplicateArgs` → its four new
  tests, each expandable.
- sindresorhus/ky#881: Find References on `previousChunk` → 5 results in
  `body.ts` with their lines, through TypeScript 7's native server.

**What exists:**

- `ReviewLSP`: `LSPConnection`, `LanguageServer`, `ServerCommand`,
  `JSONValue`, framing — see plans/lsp.md
- `ReviewGit`: `ensureWorktree` (made after the PR opens, moved when it gains
  commits), `mergeTree`, path-limited diffs
- `ReviewKit`: `Navigator`; `CodeDocument` sources (`pullRequest`,
  `afterMerge`, `other`) and plain-file documents; `LocationSnippets`
- `review doctor` reports which TypeScript server will run
  ("TypeScript 7.0.2 (native)")
- App: ⌘-click, context menu, Navigate menu with Xcode's shortcuts, results
  panel with a draggable divider, lazily expanding callers tree, Back/Forward
  in the toolbar, a file header, an after-merge banner, a status line showing
  each server's state and navigation's last message

**Tests: 65**, stable across three runs: 9 framing/decoding, 6 against real
gopls, 3 against the real TypeScript server, and 3 end-to-end in ReviewKit
(worktree follows head; definition from a diff row through `Navigator`;
after-merge text and marks).

**Not yet:** hover (implemented in `Navigator`, no UI), a ⌘-hover underline,
navigation on removed lines (needs a base checkout), the
typescript-language-server fallback is untested here, and the session's
navigation logic has no unit tests — it was exercised through the app.

## Milestone 4 — draft and ask ✅

Select lines (or just place the cursor), Add Comment (⌘⇧M or the context menu,
which shows each item's shortcut as the menu bar does), write what you think;
ask Claude about it (⌘↩) or about every draft at once (⌥⌘↩), and follow up.
Drafts live in a trailing inspector (⌥⌘0), are marked in the gutter, and are
saved per PR.

**The safety boundary was verified before any code was written**, against
the real CLI — see the table in plans/claude-integration.md. In short:
`--tools "Read,Grep,Glob"` (without it `--restricted` still offers Edit and
Write), `--restricted` (file tools refused outside the directories by the tool
layer, not just declined by the model), a neutral working directory with the
checkout attached by `--add-dir` (a PR's `CLAUDE.md` canary never fires; the
control run shows the canary does work), and `--strict-mcp-config`.

**Verified in the app** on spf13/cobra#2397: a draft on lines 70–75 —
"what the hell is this map of empty structs? why not a map[string]bool?" —
answered in about six seconds for $0.05. Claude explained the set idiom,
offered the `map[string]bool` version, and checked cobra's own precedent by
reading `flag_groups.go`. The draft and conversation survive a relaunch, and
the inspector reopens with them.

**What exists:**

- `ReviewCore`: `DraftComment`, `CommentAnchor` (path, side, lines, the
  commit they refer to, the quoted lines), `ConversationTurn`, `ReviewNotes`
- `ReviewClaude`: `ClaudeClient` (one turn per process, streamed, cancellable,
  ten-minute timeout), `ClaudeStreamParser`
- `ReviewKit`: `ReviewAssistant`, `ReviewPrompts` (system prompt, first
  question with excerpt and diff, follow-ups through `--resume`, the
  all-drafts overview), `NotesStore` (JSON per PR — SQLite dropped as
  unnecessary)
- App: Review menu, gutter bubbles (click to select the draft), draft cards
  with the quoted code, a note editor, streaming answers rendered as Markdown
  with code blocks, the tool Claude is using shown while it reads, per-turn
  cost, Stop, stale-anchor and not-in-PR tags

**Tests: 76** (+1 opt-in live test, which passed): the parser on sanitised
real streams, the argument list, prompts, the notes store.

**Not yet:** follow-ups and Ask About All were not exercised in the app,
only through the CLI (`--resume` keeps context; the session id is stable).
No re-anchoring when the PR moves (drafts are tagged "older commit"). The
session's draft logic has no unit tests.

## Milestone 5 — post ✅ (not yet posted for real)

Existing review threads show in the gutter and the inspector; drafts become
one GitHub review. The Post sheet (⇧⌘P) shows where every draft will land and
why before anything is sent. See plans/github.md for the rules.

**Verified:**

- `review threads spf13/cobra#2356` lists its two resolved, outdated threads
  with every comment — the GraphQL path against real data.
- `review post spf13/cobra#2397 --dry-run` with five drafts, one of each kind:
  a range in the diff → RIGHT 70–75 with `start_line`; a draft from an older
  commit → re-anchored from line 3 to 73 by its quoted line; an empty draft →
  skipped; lines outside the diff and a file outside the PR → summary sections
  with permalinks at the exact commit and the code quoted.
- The Post sheet, rendered: the same five placements, and Post enabled
  because preflight (viewer login, own-PR check, pending-review check) ran
  against GitHub and passed.

**Not verified: an actual post.** No review has been sent — the PRs used in
development are other people's, and posting is public. The first real one
should be on a throwaway PR in a repository you own.

**What exists:**

- `ReviewCore`: `ReviewThread`, `ThreadComment`, `ReviewEvent`; drafts gain
  `isExcludedFromReview` and `posted`, decoded so older notes files still load
- `ReviewGitHub`: `viewerLogin`, `reviewThreads` (GraphQL, paginated),
  `pendingReviewURL`, `createReview`
- `ReviewKit`: `ReviewPlanner` (placements, re-anchoring, the summary, the
  payload), `ReviewPublisher` (preflight, plan, post, threads)
- CLI: `review threads <pr>`, `review post <pr> [--dry-run] [--event …]
  [--summary …] [--yes]`
- App: Post sheet, Keep private, a collapsed Posted section, an "On GitHub"
  section of thread cards, thread marks in the gutter; snapshots now capture
  an attached sheet as `<name>-sheet.png`

**Tests: 89** (+1 opt-in live): 12 for placement rules, thread decoding
across pages and deleted authors.

**Not yet:** replying to or resolving existing threads; adding drafts to an
existing pending review (GitHub's REST API cannot, GraphQL's
`addPullRequestReviewThread` could).

## Milestone 6 — daily driver ✅

**What exists:**

- **Open PRs survive a relaunch.** `open-pull-requests.json` keeps the
  sidebar's list in order; sessions are recreated but load only when first
  selected.
- **Review Requested inbox**, a second sidebar section from
  `gh search prs --review-requested=@me --state=open`, newest activity first,
  drafts tagged. Selecting one opens it. Refresh with ⌘R or the header button.
- **Viewed files.** A checkbox per file, ⌥⌘V to mark viewed and jump to the
  next unviewed file, "n of m files viewed" in the footer. Pinned to the
  file's head blob id, like GitHub: a push that changes the file unmarks it,
  one that does not leaves it marked. The diff is now `--full-index` so the
  ids are full whatever `core.abbrev` says. Local only — GitHub's own viewed
  state is not synced.
- **Change navigation**: ⌃⌘↓ / ⌃⌘↑ to the next/previous hunk in Diff view,
  the next/previous run of added lines in File view. Reveals can now target a
  row, for hunks of removed lines only.
- **`review open <pr>`** → `review://open?pr=…`, registered in Info.plist and
  routed to the existing window. Needs the app registered (`make register`
  for ./build, `make install` for /Applications).

**Verified:** with the app quit, `review open spf13/cobra#2397` launched it;
`review open https://github.com/sindresorhus/ky/pull/881/files` then went to
the same process (one process, both PRs in the saved list). A plain relaunch
rendered the restored sidebar, the inbox with the reviewer's real review
requests, viewed checkboxes and "0 of 5 files viewed".

**Tests: 96** (+1 opt-in live): blob ids from the `index` line, viewed state
across pushes, renames and deletes, inbox decoding, the open-PR store, and
full ids under a hostile `core.abbrev`.

**Not yet:** change navigation was not exercised visually; the restored
sidebar shows `#2397` for a PR until it loads (titles are not cached); inbox
titles render in a quieter colour than open PRs, which may want a look.

## After the plan

**Built and verified:**

- **Gaps between hunks** — "⋯ N unchanged lines" rows that expand on click,
  keeping the scroll position. Rendered on sindresorhus/ky#881; tests check
  every expanded line's numbers against both sides' files.
- **Split view** (⌘2; File moved to ⌘3) — base left, head right, synchronised
  vertical scrolling, filler rows so changes sit level, a one-column gutter per
  side. Rendered on ky#881.
- **Hover** — 0.6 s rest on a symbol shows the server's hover in a popover;
  rendered on cobra#2397 (`CommandPath`'s signature and doc comment from
  gopls). **⌘ underline** for jumpable symbols (not seen in a render — it needs
  a real pointer).
- **Posting, replying and resolving, for real** — on KevinMcHugh-soda/review#1
  (this work's own PR): a review with a single-line comment, a range comment and
  a summary section for a draft outside the diff; then a reply on one thread,
  and resolving it. Done through the CLI; the app's Post sheet and thread-card
  buttons call the same code but were not pressed.
- **Notification when Claude answers**, with click-through to the draft.
- **One window, always.** A single `Window` scene: one window at launch,
  `review://` links land in it, including one that launches the app.

**Not verified:**

- **The notification on screen.** It needs the one-time permission prompt
  answered by someone at the machine.

**Tests: 100** (+1 opt-in live), including gap rows, expansion, the split
layout, and added files.

## All files in one scroll, and generated files

- **Continuous view** (default on, ⌘4): every file under its header, the file
  list following the scroll, picking a file scrolling to it, viewed and
  generated files collapsed to their header. Rendered on sindresorhus/ky#881:
  five files, headers, gaps; selecting `body.ts` scrolls its header to the top
  and the list stays on it.
- **Generated files** from `.gitattributes`, last and collapsed. Tested on a
  fixture with `*.pb.go linguist-generated=true` and an explicit `=false`;
  not seen on a real PR yet.
- **Tests: 105.**

**Not verified:** clicking a header to fold, a jump opening a gap in the
continuous view, and viewed files collapsing — exercised by tests at the
document level but not clicked in the app.

## JSON and YAML highlighting

Tree-sitter grammars for both, keys coloured as properties. Rendered on
spf13/cobra#2337 (a GitHub Actions workflow); tests cover keys, values,
numbers, booleans, comments (JSONC), anchors, and each language's precedence
(flipping JSON's makes its test fail). **Tests: 107.**

## Reordering open PRs

Drag rows in the sidebar's Open section, or use Move to Top / Move Up / Move
Down in a row's menu; the order is saved with the open list. The move rules
(SwiftUI's `onMove` contract, where the destination counts positions before
removal) are in `ListReordering` with tests. **Not exercised by hand** — a drag
needs a real pointer; the sidebar was rendered to check it still draws.

Also seen for the first time on a real PR (a harmony PR the reviewer had
open): generated files from `.gitattributes` at the bottom of the file list,
tagged, and viewed files folded to their headers in the all-files scroll.

## Status groups, the description, and collapsible threads

The sidebar groups open PRs by status — Open, Draft, Merged, Closed — from one
GraphQL request for all of them (`GitHubClient.summaries(of:)`, an alias per
PR), made at launch, on ⌘R, and when a PR is opened. A PR whose status is not
known yet sits in Open; a loaded PR's own status wins over the fetched one.
Merged and Closed headers have Close All, and View has Close Merged and Closed
Pull Requests. Dragging and Move Up/Down work within a group: the group's
members keep their slots in the saved order (`ListReordering.moving(_:where:…)`).
Rows show the fetched title before the PR is loaded, which settles the old
"cache PR titles" item.

The inspector starts with the PR's description, collapsible. Thread cards
collapse to a one-line preview from a chevron; resolved threads start
collapsed, and selecting a thread's marker in the code opens it. `<!-- … -->`
comments — PR templates' prompts, Cursor's automation IDs — are dropped before
rendering any GitHub Markdown (`GitHubMarkdown.removingHiddenComments`).
`--inspector on` shows the inspector in a snapshot run.

Checked by snapshot on harmony#15035 (18 resolved threads, all collapsed) and
the sidebar with review#1 under Merged. Close All was not pressed in a scripted
run; it only edits the local open list.

## Tracked repositories, and Waiting on You / Your Pull Requests

Settings › Repositories (⌘,) picks the repositories the sidebar searches —
sodahealth/harmony, dissonance and nexus for this reviewer. The old Review
Requested section is now **Waiting on You** (asked to review *or* assigned,
with the author on every row and an "assigned" tag) and **Your Pull Requests**
(authored). One Refresh button in the sidebar's toolbar (⌘R, spinner while
it runs, last-refreshed time in its tooltip) fetches all of it plus the open
PRs' statuses. Open PR rows now show their author too. See plans/github.md.

Checked by snapshot (`--sidebar on --settings on`, new launch options) with
the three repositories tracked: eight PRs waiting, one of the reviewer's own
(the other two already open), and the Settings pane listing the three.
Adding and removing in Settings was not clicked in a scripted run; the model
methods are small and the store is tested. **Tests: 127.**

**Generated rules from the base branch.** A file is generated if the PR's
head *or* the base branch's fetched tip says so — harmony#13296 predates
harmony's `internal/*api/client.go` rule. See plans/code-viewer.md. Checked
with `review show sodahealth/harmony#13296`: six generated files, last.
**Tests: 128.**

**After merge uses the fetched base tip** rather than the API's `base.sha`,
which was harmony#13296's branch point: Review called head the merged state;
now `review show` says "base tip 45379bd5e639 · conflicts", matching GitHub's
CONFLICTING. The diff's merge base is unchanged, to keep comment lines matching
GitHub's diff. See plans/checkout-and-diff.md. **Tests: 129.**

## Block Markdown in descriptions and threads

Descriptions, thread comments, Claude's answers and hovers share one renderer.
`GitHubMarkdown.blocks` (ReviewKit, tested in `MarkdownBlocksTests`) parses
the block structure GitHub PR bodies use — bullet, numbered and task lists
with nesting, pipe tables with column alignment, block quotes, setext and ATX
headings, `<details>`/`<summary>`, reference links (`[EXP-1200]: url` is
resolved and hidden) and inline HTML like `<b>` and `<br>`. Views in
`ReviewApp/Markdown/` lay the blocks out; SwiftUI's inline Markdown still
does emphasis, code spans and links inside each block. Not full CommonMark:
nested lists indented short of the content column are accepted, and HTML
outside `<details>` and a few inline tags is stripped.

## Approved marks in the sidebar

A green `checkmark.circle.fill` (`ApprovedMark`) follows the title of any PR
whose reviewers' latest opinionated reviews include an approval — not
`reviewDecision`, which is null in repositories that don't require reviews.
The summaries GraphQL query asks for `latestOpinionatedReviews`; `gh search
prs` can't return review state, so `GitHubClient.inbox` runs that query over
the search results afterwards, and leaves every item unmarked if it fails.

## Expanding gaps a piece at a time

A gap row now offers "↓ 5 lines", "↑ 5 lines" and "rest of func run" (or
class, method, statement, query string…) after its count; clicking the row
elsewhere still shows all of it. Scopes are tree-sitter nodes from our own
`ScopeQueries`, found in the same parse as highlighting. The session stores
revealed head lines per file (`revealedLines: [String: IndexSet]`) instead of
open gap indices. Launch options: `--reveal 290-299` shows lines,
`--expand "rest of"` clicks a label. See plans/code-viewer.md.

## File order per repository

Changed files no longer have to come alphabetically. Settings › File Order
keeps, per repository, a list of directories to read first — `db`, then
`pkg/sponsor`, then `pkg/admin` — with an Everything Else row marking where
unlisted files go, so `cmd` can be put last. The most specific listed
directory wins; ties keep git's order; generated files stay last. A file's
context menu has Show First / Show Last for each of its directories, and Edit
File Order…. The file list, the all-files scroll, ⌥⌘↑/↓ and `review show` all
follow it. Stored in `file-order.json` beside the other stores. Rules take
wildcards — `internal/*/*.yaml` for Harmony's hand-written API specs, `**` across
directories. See plans/file-order.md.

## Browsing pull requests

A **Browse** row at the top of the sidebar (⇧⌘B) swaps the files and code
columns for a pull request browser: where to search in the middle (Involving
You, Tracked Repositories, then each of the reviewer's 128 repositories, with
a filter field), and a table on the right — title, number, author, review
state, size, updated — with a title search in the toolbar and a filter bar:
state, drafts, review, and person tokens from Add Filter (author is / is not,
reviewed by, review requested from, assignee, involves; quick filters for
@me). Double-click or Return opens a PR in the sidebar. Scope and filter
survive a relaunch. `review search` runs the same query headless. See
plans/browse.md.

**Verified:** `review search ledger --repo sodahealth/harmony --drafts ready
--not-author @me` and the app, scripted with `--browse sodahealth/harmony
--search ledger` and a saved filter with a bad login, both returned the same
three PRs; the bad login was outlined and left out of the query. Rendered
unfiltered on harmony too: 50 of 89 open PRs, draft and "in sidebar" tags,
review states, Load More. `--state merged --reviewed-by @me` and a drafts-by-
author search checked through the CLI. **Tests: 175.**

**Implementation lines.** The Size column became Implementation: harmony's
PR Line Count rules, so generated and vendored files (from `.gitattributes`),
tests and docs are left out; the tooltip has every category. `.gitattributes`
is matched in Swift (`GitAttributes`), not `git check-attr`, since most listed
PRs have no checkout. Matched the script's table on all 55 harmony PRs that
carry the `line-count` label. **Tests: 183.**

**Not exercised by hand:** clicking (double-click to open, Add Filter, the
token's role menu, Track from a repository's menu, Load More, the last row
fetching the next page) — a scripted launch cannot click. Light mode not
checked.

## Changes since last view

All Changes / Since Last View above the file list (⌘5, `--since-last-view on`
in a snapshot run), once a PR has gained commits since the reviewer last
opened it. Rebases and merges of the base branch are replayed away with
`git merge-tree`, so only the author's change shows. `review show <pr>
--since <sha>` prints the same from the CLI. See plans/checkout-and-diff.md.

A merge of the base with conflicts used to fall back to old head → head,
mixing in everything the base did. Now only the conflicted files fall back,
and to their whole change (from the merge base); every other file still shows
just what the author changed, and nothing from the base shows.

**Verified:** `review show KevinMcHugh-soda/review#12 --since 9529b67` lists
only PROGRESS.md, −1 — exactly the PR's second commit. Rendered both modes on
review#12 with notes seeded to that commit. Tests cover added commits, a
rebase (the base's new file is left out), and a conflicted replay (the
conflicted file shown whole, the base's file left out).
**Tests: 164.**

**Not yet:** the comparison starts only after a PR has been opened once with
this build. GitHub's own last-view state is not readable through its API; the
commit of the reviewer's last submitted review could seed it.

## Zoom

View ▸ Actual Size / Zoom In / Zoom Out (⌘0, ⌘=, ⌘−) scale the whole window:
every font, the code viewer and its gutter, padding, column widths, and the
control size. The level is remembered across launches; `--zoom <scale>` sets
it for one scripted launch without saving it. See plans/design-system.md.

**Verified:** snapshots of spf13/cobra#2397 at 0.75, 1, 1.3 (Post Review
sheet) and 1.5, with the sidebar and drafts inspector open. **Tests: 194.**

**Not scaled:** the window's title and toolbar (system chrome, as in Safari
and Xcode) and Settings, which is a fixed-size window.

## Previous and next pull request

Back to the PR looked at before this one, as a browser goes back a page:
Navigate ▸ Previous Pull Request (⌘[) and Next Pull Request (⌘]), and a
↩︎ button in the sidebar's toolbar whose menu lists the earlier PRs, most
recent first. Every change of the selected PR is a visit — a sidebar click, an
inbox item, a `review://` link. From the browser, Previous returns to the PR
underneath. **Closing the PR on screen returns to the one you came from**,
not the top of the list. Code Back/Forward (⌃⌘←/→) stays per PR and is
separate. The history is `VisitHistory` in ReviewKit; it is not saved across
launches.

**Verified:** `VisitHistoryTests` (back/forward, a new visit dropping what was
ahead, closing the current PR, collapsing a step that would go nowhere after a
removal, the 50-visit cap); a snapshot with cobra#2397 restored and
cobra#2562 opened shows the button enabled with its menu. **Tests: 203.**
**Not checked by hand:** pressing ⌘[ / the menu in a live run.

## What next

1. The two review comments on review#1: remove `SplitCodeView`'s observers in
   `deinit`; flush pending note saves on quit.
2. Navigation on removed lines (a base worktree) and in the after-merge view.
3. Sync viewed state with GitHub (`markFileAsViewed`).
4. The inbox's quieter title colour.
5. File order without rules: sort by the import graph (Go packages and TS
   relative imports among the changed files), dependencies first.

## Things that bit us

**`swift test` can't find `Testing` on CLT Swift 6.3.** After the Command
Line Tools moved to Swift 6.3.3, every test target fails with `no such module
'Testing'`, then `Library not loaded: @rpath/lib_TestingInterop.dylib`. Until
the Makefile handles it, pass the paths by hand
(`D=/Library/Developer/CommandLineTools/Library/Developer`):
`swift test -Xswiftc -F -Xswiftc $D/Frameworks -Xlinker -F -Xlinker $D/Frameworks -Xlinker -rpath -Xlinker $D/Frameworks -Xlinker -rpath -Xlinker $D/usr/lib`.
The four `TypeScriptServerTests` failures predate this and also fail on main.

**Some system views run backwards against a custom environment font.**
With a zoomed `.font` on the window, `ContentUnavailableView` and the
sidebar's `Label` rows got *smaller* as the zoom grew. Setting the font on
their inner `Text`/`Label` directly fixes it — hence `EmptyState`, and the
explicit font on the Browse row and sidebar section headers.

**A doc named `claude.md` is a `CLAUDE.md`.** `plans/claude.md` was loaded by
Claude Code as instructions for `plans/`, because macOS filesystems are
case-insensitive. Renamed to `claude-integration.md`; CLAUDE.md now forbids
the name. Same root cause as the `ReviewApp`/`review` binary naming.

**Swift 6.1 has no raw identifiers.** The swift skill asks for
`` func `Sentence names`() `` test names; that is Swift 6.2. On 6.1 use
`@Test("Sentence names") func sentenceNames()`.

**`Mutex` cannot be captured by an escaping closure.** It is non-copyable.
The subprocess watchdog wraps it in a small `final class … : Sendable`.

**tree-sitter queries disagree about precedence.** Go's lists specific
patterns first and expects the first match to win; JavaScript's opens with
`(identifier) @variable` and expects the last to win. Applying one rule to
both coloured `cmd.CommandPath()` as a property. Caught from `review show
--spans` on a real PR; each query is now tagged with its convention.

**The JSX query does not compile against the TypeScript grammar.** Its node
types exist only in TSX. Verified, which is why `.ts` and `.tsx` compile
different query concatenations.

**SwiftUI macros do not expand with Command Line Tools.** `@Entry` fails
with "plugin for module 'SwiftUIMacros' not found". Hand-written keys work.

**A partial clone only filters fetches from its promisor remote.** Fetching
by URL instead of `origin` would download every blob in the new history.

**`git add -A` re-reads the file mode from disk.** The fixture's
`update-index --chmod=+x` was silently undone by the `add` after it; the
mode-change assertion caught it.

**A navigation title set in the detail column never reached the window.**
Set it on the `NavigationSplitView`.

**Creating sessions inside a view body mutates observed state mid-update.**
Sessions are made when a PR is opened; lookups are read-only.

**TypeScript 7 has no tsserver.** The global `typescript@7` is the native
rewrite; typescript-language-server failed `initialize` with "Could not find
a valid TypeScript installation". TS 7's `tsc --lsp --stdio` is a real LSP
server and is now preferred.

**SIGPIPE from a dead language server would kill the app.** Ignored
process-wide when a connection starts.

**An actor's `let` properties are isolated outside their module.** Mark them
`nonisolated let` when another module reads them synchronously.

**Centring a jump target before the lines above it are laid out misses.**
Non-contiguous layout estimates their heights; lay out up to the target first.

**`textViewDidChangeSelection` fires during `updateNSView`.** Writing the
cursor into observed state from there is a mutation mid-update; it is
deferred to the next turn of the run loop.

**`--restricted` alone is not read-only.** It drops the code-running tools but
still offers Edit, Write and NotebookEdit, confined to the working
directories — which include the checkout. `--tools "Read,Grep,Glob"` is what
makes it read-only.

**A model declining is not a guard.** The first probe asked Claude to write
outside its directories and it refused on its own; that proves nothing about
the tool layer. The second asked innocently and the Read tool itself refused,
which shows up in `permission_denials`.

**`--bare` is the wrong mode here.** Its help says `--add-dir` there *is* a
source of CLAUDE.md files, and it drops OAuth.

**Captured CLI output carries personal data.** The `system/init` line lists
plugins, paths and account details, and `input_json_delta` fragments spell
out paths piecewise. The fixtures were cut down before they were committed.

**GitHub rejects a whole review for one bad line.** A line comment on a line
outside the diff fails the entire `POST …/reviews` with 422. Everything is
placed by `ReviewPlanner` against the diff before sending, and what cannot be
a line comment goes into the summary.

**File-level comments cannot join a review.** `subject_type: "file"` exists
only on the single-comment endpoint, which posts at once as its own review.

**`gh api --slurp` and `--jq` are mutually exclusive.** Decode the slurped
pages yourself.

**A sheet is its own window.** Snapshotting the main window shows it dimmed
with nothing on top; `writeSnapshot` now also writes the attached sheet.

**Swift `"""` inside a Python `"""` edit ends the Python string.** Write the
Swift snippet to a file and splice it in.

**A URL-scheme launch cannot take `REVIEW_SNAPSHOT`.** `open review://…`
starts the app without the shell's environment; verify by the saved open-PR
list and the process count instead.

**Running the app binary directly from an agent shell can give it no window.**
Mid-session, every direct launch came up with a menu bar and nothing else,
while `open build/Review.app` worked. Snapshot runs use
`open -n --env REVIEW_SNAPSHOT=… build/Review.app --args …` now.

**A launch argument without a flag is a file to open.** AppKit reads
`-key value` pairs as defaults and treats a stray value as a document; a launch
that opens a document creates no window. `--hover 73 62` did that; it is
`--hover 73:62` now.

**`WindowGroup` and `review://` links do not mix.** Without
`handlesExternalEvents` every link opened a new window; on the scene,
`handlesExternalEvents(matching:)` made plain launches open none; on the view,
`preferring: ["*"]` made launches open two. A single `Window` scene with
`onOpenURL` behaves: one window at launch, links land in it, a link that
launches the app is handled once the model exists. Verified by counting the
process's windows through `CGWindowListCopyWindowInfo`, which needs no
permission.

**Added files crashed the unified diff once gaps existed.** They have no gaps,
and the gap list was indexed unguarded. A test on the fixture's added file
caught it.

**gopls separates a hover's signature and doc with `---`.** Rendered as text
until MarkdownText learned horizontal rules.

**A file picked while the PR loads is never scrolled to.** The window's own
`.task` starts loading, so a selection made meanwhile finds no files to reveal,
and when loading ends the selection is already set. Found by logging a scripted
launch; the load now reveals an already-selected file.

**Centring a file's header puts the previous file at the top.** With the
file list following the top row, it jumped back. Headers reveal to the top.

**A grammar package's manifest can silently drop a source file.**
`tree-sitter-yaml` 0.7.1+ guards `scanner.c` with a relative `fileExists`,
which is always false under SwiftPM; the build links fine until something
calls the language. Pinned to 0.7.0, whose manifest lists it.

**A release tag can lack its generated parser.** tree-sitter-sql's tags carry
only `scanner.c`; `parser.c` lives on `gh-pages`. Pinned there by revision.

**Neovim queries use Lua patterns in `#match?`.** `%d` matched nothing as a
regular expression, so SQL numbers came out as strings until the vendor script
rewrote it.

**`total_cost_usd` is not a bill.** `claude -p` reports it on a subscription
too, as an estimate at API prices. Shown as "$0.11", it made the reviewer ask
whether the app had switched to the API. It is shown only for API-key
sessions now.

**`gh api graphql` exits 1 on partial data.** One alias that cannot be resolved
puts `null` under it and an `errors` array beside `data`, and `gh` fails — but
still prints the whole response. The status fetch decodes stdout whatever the
exit status, and fails only when it cannot.

**A blocking pipe read in a task starves the whole app.** Every pipe reader
was a `Task.detached` calling `availableData` or `readDataToEndOfFile`. Each one
holds a cooperative-pool thread, and there are only about as many as cores.
Each language server keeps two readers open for the life of the PR. After a
few PRs, with Claude answering, 14 threads were blocked and git, gh and
diff loads waited, so the app hung. All reads now go through
`FileHandle.chunks`/`readAll()` in ReviewProcess (`readabilityHandler`, on
dispatch). Never block in a task.

**A completion-handler closure written in `@MainActor` code is `@MainActor`.**
`UNUserNotificationCenter.add(_:withCompletionHandler:)` calls its handler on
its own queue, and Swift's runtime isolation check traps (`EXC_BREAKPOINT` in
`dispatch_assert_queue`) as soon as an answer's notification is shown. Use the
`async` form of a framework API from main-actor code.

**Adding or removing a sidebar section in place can crash AppKit.** A status
group appeared or emptied (a PR merged, or the last one in a group closed), and
the next display cycle crashed in `-[NSOutlineView rowForItem:]` from
`_addOutlineCellTrackingAreas`. AppKit was still holding the freed section.
The sidebar List is now `.id`'d on the groups it shows, so a change to that set
builds a new list instead of editing the old one.

**A jump within the file on screen went nowhere when the line was hidden.**
Opening the gap or switching to the whole file happened only when a document
loaded, and a same-file jump loads nothing — ⌘-click on a method defined in the
same file, above its hunk, did nothing. `show` now runs that step itself when
the document stays the same. Scripted `--navigate` in the all-files view also
timed out: scrolling reselected the top file before the servers were ready, so
it now takes the file when it starts waiting.

**Typing mid-line in a draft sent the cursor to the end.** The note's
`TextEditor` was bound with `Binding(get: { draft.body }, …)`, and `draft` is
the card's snapshot from its last render, so it reads one keystroke behind.
Handed older text than it holds, the editor replaces its contents, which puts
the cursor at the end; typing at the end hid it. The editor now binds to
`$session[bodyOf: id]`, which reads the session's copy.

## Dev and installed copies

Agents' test builds kept restarting or overlapping the copy the reviewer was
using, and Spotlight found whichever build was registered last: every build
was `Review.app` with one bundle id and one data folder. Now a checkout builds
**Review Dev** (`dev.review.app.dev`, `review-dev://`, DEV icon,
`Application Support/Review Dev`), and `make install` runs `scripts/promote.sh`,
which builds `origin/main` in its own worktree and replaces
`/Applications/Review.app`. The About panel shows the commit. See
plans/build-system.md.

Verified: both variants build with the right id, name, scheme and data folder
(`strings` on each CLI); a dev snapshot launch opened with an empty data folder
of its own. **Not yet run end to end:** `make install` itself, which is the
reviewer's to run — the first one after merge does a full release build.

## Notifications for requests, assignments, replies and comments

The app checks GitHub every 2 minutes (configurable) while open and raises a
macOS notification when you're asked to review — by name, or through a team,
which are separate switches with team off by default — when you're assigned,
when someone replies after you in a thread or conversation, and when someone
comments on your PR. Settings › Notifications holds the switches, the interval
and the permission state. Clicking a notification opens the PR, and the thread.
The inbox now searches requests by name (`user-review-requested:@me`) and
through a team separately to tell them apart. See plans/notifications.md.

Checked with `review activity --hours 72` against the reviewer's real PRs: one
by-name request (react-blueprint#21) and two team requests told apart; replies
on nexus#666, #667 and harmony#15421; seven comments on nexus#668 folded into
one notice. Settings tab checked by snapshot (`--settings notifications`).
**Not yet seen end to end:** a real banner appearing from a poll, and clicking
one — that needs the reviewer to allow notifications and wait for activity.
**Tests: 223.**


## Remembered Diff/Split layout

A review opens in whichever of Diff or Split the reviewer last picked,
stored under `diffLayout` by `ModePreference` (ReviewKit). Only the reviewer's
picks are saved, through `ReviewSession.choose(_:)` from the toolbar and
⌘1–⌘3. The app's own switches set `mode` directly and are not saved: to
Whole File to reach a hidden line, or to Diff for a base-side thread. Whole
File is never remembered. A jump to a hidden line now falls back to Whole
File from Split as well as from Diff. Checked by snapshot with `diffLayout`
set to `split` and no `--mode`. **Tests: 233.**

## Space between files in the all-files view

Each file heading after the first has `Theme.Code.fileSpacing` (24pt, scaled
with zoom) of blank space above it, as `paragraphSpacingBefore`.
`CodeTextView.visibleRows` trims that space off the row's rect, so the
heading's band, the gutter and badges stay one row tall. A click in the gap
does not fold the file. AppKit layout in the app target has no test target,
so this was checked by snapshot (`--continuous on`).

## In-app notifications panel

A bell in the sidebar's toolbar (⌥⌘N, View › Show Notifications) opens a
popover listing every notification the app has raised, newest first: review
requests, assignments, replies, comments, and Claude's answers. A red dot on
the bell means some are unread. Clicking a row opens what it is about (the
thread, the draft, or the PR) and marks it read; the context menu marks read
or unread, opens on GitHub, or deletes. Mark All as Read and Clear sit in the
header. Records are kept even when macOS blocks banners, saved to
`notifications.json` (last 200), and clicking a macOS banner marks its row
read. `ActivityNotifier` and `AnswerNotifier` became one `SystemNotifier` that
posts `NotificationRecord`s. Checked by snapshot (`--notifications on`) with
seeded records. **Not yet seen end to end:** a live poll adding a row.
**Tests: 239.**

## Find in the code viewer (⌘F)

Edit › Find now has Find… ⌘F, Find Next ⌘G, Find Previous ⇧⌘G and Use
Selection for Find ⌘E, opening the code view's native find bar. The bar was
already enabled on the text view, but a SwiftUI `Window` has no Find menu,
so ⌘F never reached it. `CodeFinder` sends each action to the focused code
view, or the main (head) pane when focus is elsewhere, such as the file
list. Collapsed files and closed gaps are not searched. See
plans/code-viewer.md. Checked by snapshot (`--find`) in Diff, and in Split
across all files. Typing in the bar, Return and ⌘G were not driven by hand,
only through the same `performTextFinderAction` calls the menu makes.

## Notifications: gray bell, and surviving a relaunch

The empty bell was red: a monochrome symbol given `.foregroundStyle(.red,
.primary)` takes the first style. It is now the plain gray symbol until
something is unread. The installed app had never written
`notifications.json`, so after a relaunch the panel came up empty. At launch
the app now adds back any of its notifications still in Notification Center
that the log lacks, including ones from builds before the panel. Deleting in
the panel removes them from Notification Center too, and a failed save is
logged instead of swallowed. Checked end to end with Review Dev: one review
request made to look new, the app saved it and two real comment notices on its
first poll, was quit, and the relaunched panel showed all three. Bell checked
by snapshot read and unread. **Tests: 238.**

## Update from main

The installed copy notices new commits on `origin/main` and rebuilds itself.
promote.sh stamps the checkout it was run from into Info.plist
(`ReviewSource`). The app fetches main there at launch and then hourly. Each
new head of main raises one macOS banner, and while an update is waiting the
sidebar footer shows a row for it. Review › Check for Updates… checks on
demand. The sheet lists the new commits. **Update and Relaunch** runs
promote.sh with `PROMOTE_WAIT_PID`: once the build is ready the app quits
itself, and the script installs the build and reopens it. The script no longer
needs to quit the app through AppleScript. See plans/updates.md. Checked by snapshot (`--update-source "$PWD"
--update-commit d67fdd6`): five commits listed. **Not yet seen end to end:**
the installed app has no `ReviewSource` until the next `make install`, so no
real banner has been posted and Update and Relaunch has not run for real; the
sidebar row was not seen, as the sidebar draws blank in snapshots. **Tests: 248**
(the four TypeScriptServerTests failures predate this).

Review follow-up: the phase rules moved out of `Updater` into `UpdateStatus`
(ReviewKit) so they are tested. Try Again after a failed check re-checks
instead of installing; the sheet no longer says "up to date" before a check has
answered, and a missing git is a failed check; the hourly check leaves a failed
install's log in place; a scripted launch cannot install. Sheet re-checked by
snapshot. **Tests: 257** (same TypeScriptServerTests failures).

## Notifications: mark read from the panel

Each notification row now has a checkmark button at its trailing edge that
marks it read without opening the pull request (`NotificationListItem`). On a
read row it shows on hover and marks it unread. The open button and the mark
button are siblings, not nested, so a click on one never triggers the other.
Checked by snapshot (`--notifications on`): the button shows on each unread
row. Clicking it was not exercised in a scripted run.
## Collapsible drafts

A draft card in the inspector folds to one line — a chevron beside its
location, or Collapse/Expand in its context menu — for drafts the reviewer is
done with for now. Folded, it shows the note's first line and how many times
Claude replied, and keeps its **Keep private** checkbox, so a draft can be
folded and kept out of the review in one place. Folding is presentation only: a
folded draft still posts unless it is kept private. `DraftComment.isCollapsed`
is saved with the notes (older files load as open) and does not touch
`updatedAt`. Selecting a folded draft from its gutter marker or a notification
opens it, as threads do. Checked by snapshot with one folded private draft and
one open. **Tests: 257.**

## Fix: line numbers drawn over the file header

Scrolled so a row sat partly above the code's top edge, the gutter drew that
row's numbers over the file header above it, covering the start of the path.
The text is clipped by its `NSClipView`; the gutter is an `NSRulerView` beside
the clip view, and since macOS 14 views do not clip to their bounds by default.
`LineNumberGutter` now sets `clipsToBounds`. Checked by snapshot with the view
scrolled to leave a row straddling the top: before, its numbers overhung the
header; after, they are cut at the same edge as the text.

## Waiting on You: team requests are a setting

GitHub's `review-requested:@me` matches requests to any team the reviewer is
on, so Waiting on You listed PRs where they were not a reviewer by name. A
new switch, Settings › Repositories › **Include reviews requested from your
teams** (`inboxIncludesTeamRequests`, on by default), decides whether a
team-only request belongs there; asked by name or assigned always does, and
the reviewer's own PRs never do (`InboxItem.isWaitingOnReviewer`). The inbox
still fetches team requests either way, so flipping it needs no refresh.
**Tests: 260** (the two `TypeScriptServerTests` failures predate this and
fail on `main` too).

Toolchain note: with Command Line Tools at Swift 6.3.3, `swift test` cannot
find `Testing`. This runs it:
`D=/Library/Developer/CommandLineTools/Library/Developer; swift test -Xswiftc -F$D/Frameworks -Xlinker -F$D/Frameworks -Xlinker -rpath -Xlinker $D/Frameworks -Xlinker -rpath -Xlinker $D/usr/lib`

## Fix: language servers piling up

Every opened PR kept its gopls (and typescript-language-server) until it was
closed in the sidebar, and each PR has its own checkout, so five open harmony
PRs meant five gopls indexing the same monorepo, which macOS reported as
Review using significant energy. A PR's servers now stop five minutes after it
leaves the screen and start again, re-indexing, when it is selected
(`ReviewSession+Navigation.swift`). Reloading a PR also leaked its old
servers; `prepareNavigation` now stops them first. `Navigator.shutdown`
forgets its servers before awaiting them, so a restart that interleaves with
a stop is not dropped unstopped. New test: a navigator answers after
`shutdown` with a fresh server.

## Fix: Refresh left opened pull requests unchanged

Refresh (⌘R) fetched every open PR's status and title, but the sidebar
preferred a loaded session's copy, taken when the PR was opened: a PR merged
or retitled after you opened it stayed in its old group with its old title
however often you refreshed. The sidebar (`AppModel.status(of:)`, its title,
`PullRequestRow`) now prefers the refreshed summary and falls back to the
session. Loading a PR fetches its summary again alongside, so the summary is
never older than what the session loaded.

Refresh now also reloads the PR on screen when it has new commits. The status
query asks for each PR's `headRefOid` (`PullRequestSummary.headSHA`); after
it lands, a shown PR whose loaded head differs, or whose load failed, loads
again (`AppModel.refreshOpenPullRequests`), and one that has not moved only
fetches its comment threads again. Another opened PR found to have moved
loads again when it is next selected (`AppModel.show`). A reload writes any
draft still waiting on its delayed save before reading drafts back. Checked
against GitHub that the query returns `headRefOid`, and by snapshot that an
opened PR still loads; a refresh after a real push was not exercised in a
scripted run. **Tests: 142.**
