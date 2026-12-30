# Runtime Conflict Log

Append-only. Records conflicts between durable instructions and how each was resolved, so a
resolution reached once does not have to be reached again. The procedure, the definition of
a conflict, and the adaptations from the source protocol live in
`guidelines/rule-conflict-protocol.md`. Structure is checked by `bin/check-conflict-log.sh`.

Ids are stable: never reused, never renumbered, never backfilled. Entries are appended in
the order the conflicts occurred. Corrections are new entries citing the earlier id, not
edits to it.

**This file is committed to a public repository.** Record no client names, project
specifics, or pasted user input. Where a conflict cannot be described without them, log it
in the project's own gitignored `session-logs/` and keep only the pointer here.

## Entry format

Fields appear in this order and none is omitted. Verbatim quotes go in blockquotes.

```
**RC<NNN> — <YYYY-MM-DD ~HH:MM TZ> — <name>**

**Kind:** rule | pattern

**Tool:** claude-code | copilot | cursor | droid | opencode

**Trigger:** [what surfaced the conflict — no client or project detail]

**Operation:** [one line: what was about to happen]

**Conflicting rules:**

- From `<file>` § <section>:
  > [verbatim quote]
- From `<file>` § <section>:
  > [verbatim quote]

**Conflict explanation:**
[why both cannot hold for this operation]

**Options presented:**

- (a) [drop or amend one instruction]
- (b) [resolve this request only, rule set unchanged]
- (c) [stop]

**Decision:** [choice and timestamp; left blank while awaiting the user]
```

---

(New entries appended below this separator, in order of occurrence.)

**RC001 — 2026-11-30 ~12:45 PST — knowledge-repo write-up: memory pushes to main, CLAUDE.md forbids it**

**Kind:** rule

**Tool:** claude-code

**Trigger:** A storage clean-up finished and its write-up was due in the shared-clone knowledge repo, which has concurrent writers.

**Operation:** Commit two edited docs through a scratch index on `origin/main` and push the result.

**Conflicting rules:**

- From `projects/<home>/memory/okf-knowledge-concurrent-writers.md` § How to apply:
  > run `write-tree` and then `commit-tree`, with a `--no-ff`-style merge commit on top
  > push that SHA to `refs/heads/main`, writing the refspec as `"${SHA}:refs/heads/main"` because zsh reads `$SHA:r` as a modifier
- From `CLAUDE.md` § Branches:
  > Never commit or push a default branch. When asked to push from one, suggest a branch first.

**Conflict explanation:**
The memory's procedure ends with a push to `main`; CLAUDE.md forbids committing or pushing a default branch. The write-up cannot follow both.

**Options presented:**

- (a) Amend: make the knowledge repo a standing exception, recorded in CLAUDE.md § Branches and the memory
- (b) This request only: push this write-up to `main`, rule set unchanged
- (c) Amend the other way: drop the push-to-main step from the memory, so write-ups go on a branch for Scott to merge
- (d) Stop

**Decision:** (b), 2026-11-30 ~12:45 PST. Scott chose `main` for this write-up. The memory carries a pointer to this entry until (a) or (c) is chosen.

**Recurrence:** 2026-12-11, claude-code. A docs branch in the knowledge repo was merged into `main` with plumbing and `main` pushed, on Scott's yes in chat, as a one-off under (b). The mining report of the same day counts seven earlier pushes that were not logged here. (a) or (c) is still open.

**Recurrence:** 2026-12-11, claude-code, later the same day. A second docs branch in the knowledge repo was merged into `main` with plumbing and `main` pushed, on Scott's yes in chat, as a one-off under (b). (a) or (c) is still open.

**Recurrence:** 2026-12-11, claude-code, a third time that day. Eight infra and tooling branches in the knowledge repo were merged into `main` with plumbing and `main` pushed, on Scott's "push it" in chat, as a one-off under (b). The auto-mode classifier refused the first push attempt until Scott said so directly. (a) or (c) is still open.

**Recurrence:** 2026-12-28 and 2026-12-29, claude-code. Default branches of repos hosted on vault (okf-portal's `master`, the knowledge repo's `main`) were pushed after Scott's yes in chat. The auto-mode classifier refused the okf-portal push twice before he said yes.

**Decision (settled):** (a), widened from the knowledge repo to every repo whose only remote is on vault, and gated on Scott's yes in chat for each change. Recorded in `CLAUDE.md` § Branches and the git-workflow skill's Hard rules. Scott approved it on 2026-12-29 with dot-claude PR #PRNUM.

**RC002 — 2026-12-20 ~10:41 PST — memory lines dated by hand, where git already records age**

**Kind:** rule

**Tool:** claude-code

**Trigger:** Drafting a blog post's note on reviewing agent instructions, Scott said dates do not belong in files or lines.

**Operation:** Remove the dates from the post's review note, and decide whether the memory convention keeps its dated lines.

**Conflicting rules:**

- From Scott, in chat, 2026-12-20:
  > Files and lines don't need to be dated. That is what git is for and agents can pull taht.
- From `memory/MEMORY.md` (header) and `guidelines/memory.md` § Format:
  > Each line ends with the date it was last verified. `bin/conformance.sh` flags lines older than 180 days.
  > `[YYYY-MM-DD]` is required. An undated fact is treated as unverified and flagged.

**Conflict explanation:**
Scott's rule says lines carry no dates because git records when each was written. The memory convention requires a date on every line and flags a line without one, so a memory file cannot follow both.

**Options presented:**

- (a) Amend the convention: drop the dates, have `bin/conformance.sh` read each line's age from git, and record a review that finds facts still true with a commit trailer
- (b) Keep dated memory lines as a standing exception to Scott's rule
- (c) This request only: undated text in the post, the memory convention unchanged
- (d) Stop

**Decision:** (a), 2026-12-20 ~11:37 PST. Scott answered "Yes". Merged as #49 (96356a6): lines and built-in memory files carry no dates, line ages come from `git blame` or a file's mtime, and a `Memory-reviewed: <path>` trailer records a review.

