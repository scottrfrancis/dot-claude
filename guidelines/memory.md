# Memory Convention

Durable, non-obvious context that the repository itself does not already capture. This is
the tier between a session log, which evaporates, and a guideline or ADR, which is
permanent.

`dot-opencode`, `dot-cursor`, `dot-droid` and `dot-copilot` all defer to this convention
rather than restating it. It is authored here.

## Segments

Work spans several clients and personal projects. They share some facts and not most, and a
fact learned for one client MUST NOT be loaded while working for another. Memory is
therefore segmented, narrowest last:

| File | Scope | Committed? |
|---|---|---|
| `memory/MEMORY.md` | universal: true on every host, whoever the work is for. CLAUDE.md imports it into every session | **yes, and public** |
| `memory/local/MEMORY.md` | personal, across all of Scott's work | no — gitignored |
| `memory/local/<segment>/MEMORY.md` | one client or account | no — gitignored |
| `<project>/.claude/memory/MEMORY.md` | one project | in that project's repo |
| `~/.claude/projects/<key>/memory/*.md` | one project, this host only | no: Claude Code's built-in store, loaded and written automatically |

Built-in memory is where most project facts land, because Claude Code writes it as it works.
It is one file per fact, with `type` under `metadata` and no date. The key is the
project path with every non-alphanumeric replaced by `-`. It is not synced between hosts: a
fact learned on Studio is invisible on hasami. Anything another host needs is promoted, to
`memory/MEMORY.md` if it is universal or to `okf-knowledge` if it is about the ops estate.

The segment is resolved by `bin/memory-scope.sh`, which uses the same rule as
`scripts/account-context.sh`: a `.account-context` marker found by walking up from the
working directory, falling back to the git remote. One resolver, so the segment a fact is
filed under always matches the account the work is billed to.

- A client segment loads **only** when the working context resolves to that client. An
  unknown context loads no client memory at all rather than guessing.
- Default to the narrowest segment that fits. Promote upward only when a fact is genuinely
  true regardless of client — and remember that promoting to `memory/MEMORY.md` publishes it.
- Detail too long for one line goes in a sibling file that MEMORY.md links to.

Run `bin/memory-scope.sh --project .` to see what the current context loads, and
`--segment` to see which segment resolved.

## What belongs

Record a fact when it is durable, non-obvious, and costly to rediscover: a convention and
the reason for it, a decision's practical consequence, a platform gotcha, a pointer to
where something authoritative lives.

Do **not** record what the repo already captures — code structure, file listings, git
history, anything an `ls` or a `grep` answers. Duplicating those creates a second copy that
drifts, and the drifted copy is what gets believed.

## Format

One fact per line, as a list item. Lines carry no dates. Git records when each line was last
written, and `git blame` reads it back, so a date in the text would only be a second copy.

```
- Session logs go in `session-logs/` at the project root, the shared cross-tool location
- `git add -u` not `git add .` in autocommit, to avoid staging untracked artifacts · ADR-0004
```

- Provenance after `·` is optional: an `ADR-NNNN`, an `RC###`, a file, a session.
- Group facts under `##` headings by subject.

## Secrets and personal data

MUST NOT record credentials, addresses, personal contact details, or client-identifying
information. Record a pointer to where the detail authoritatively lives — the `kb-mcp`
knowledge base, or a gitignored location — and read it from there.

This applies whether or not the repository is currently public. `dot-claude` is public, and
history is not erased by a later edit.

`bin/check-public-memory.sh` enforces this on the committed files and runs in CI. It is a
gate, not a nudge: a leak is an error. It rejects email addresses, private IPv4 ranges, LAN
hostnames, key and token shapes, and home paths carrying a username. A deliberate, reviewed
exception carries an inline `<!-- public-ok: reason -->` marker on the same line, so the
decision leaves a visible trace rather than a silent one.

Private segments under `memory/local/` are gitignored and are not scanned — that is where
this content is supposed to live.

## Decay

A memory that only accretes becomes a memory that lies, and a confidently wrong fact is
worse than a missing one because it gets acted on.

- `bin/conformance.sh` reports facts whose lines have gone unchanged for `MEMORY_STALE_DAYS`
  (default 180), reading each line's age from `git blame`. A file git does not track, such as
  a segment under `memory/local/`, ages by its mtime. The report surfaces at session start.
- It also checks the current project's built-in memory, by each file's mtime. That store is
  not in git, so mtime is a real last-write time there.
- Re-verify a flagged fact, then edit or retire it if it has changed. When the facts still
  hold, record the review with a commit carrying the trailer `Memory-reviewed: <path>`, the
  path taken from the repository root. `git commit --allow-empty` does it when nothing
  changed. For built-in memory, touch the file.
- Retiring moves the line to a `## Retired` section, struck through, with one clause on why. Deleting it outright is also fine; the section exists so that a stale copy
  encountered elsewhere can be recognised as stale rather than believed.

## Promotion

Memory is a staging tier, not a destination. When a fact hardens, move it up and leave a
pointer:

| The fact is… | Promote to |
|---|---|
| a rule that should govern future work | `guidelines/` |
| an architectural decision with alternatives considered | `docs/decisions/ADR-NNNN` |
| the resolution of two rules contradicting | `logs/rule-conflict-log.md` |
| operational truth about a host, service, or the household | the `okf-knowledge` bundle, via `kb-mcp` |

The last row is the one most often skipped. The central-ops doctrine requires writing back
what you learn about the ops state; a fact that stays in MEMORY.md is not written back.
