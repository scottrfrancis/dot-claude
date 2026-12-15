---
name: git-workflow
description: "Use before a git commit, push, branch or pull request: never commit or push a default branch, branch naming, squash merges, the stacked-PR merge sequence, self-merge policy."
user-invocable: false
---

# Git Workflow

This project uses a **branch + PR** workflow. Direct pushes to `main`
are prohibited. This rule is the enforcement layer the agent must
honour on every interaction.

## Hard rules — never violate without explicit user override

1. **Never `git commit` on `main`.** Before any commit, run
   `git branch --show-current`. If the result is `main`, stop and
   create a branch:
   ```
   git switch -c <type>/<slug> origin/main
   ```
   Only then commit.

2. **Never `git push origin main`.** Push to a feature branch only.
   `git push -u origin HEAD` after a `git switch -c` does the right
   thing.

3. **Never `git push --force` to `main`.** Don't even `--force-with-lease`
   to `main`. On feature branches, `--force-with-lease` is OK after
   rebase.

4. **Never rewrite `main`'s history.** No `git rebase -i` that touches
   `main`, no `git reset --hard` of `main`, no `git filter-branch` /
   `git filter-repo` on `main`.

## Branch naming (Conventional Commits types)

`<type>/<kebab-slug>` — types match
[Conventional Commits](https://www.conventionalcommits.org/):
`feat`, `fix`, `docs`, `refactor`, `test`, `build`, `ci`, `perf`,
`style`, `chore`, `revert`.

## Commit messages (on any branch)

Conventional Commits:
```
type(scope): imperative description under 72 chars

Optional body explaining why, not what.

Optional footer: Fixes #123, BREAKING CHANGE: ...
```

## PR flow

1. Open PR with `gh pr create --fill` (or `gh pr create --title "<type>: <desc>" --body "..."`).
2. PR title **must** use Conventional Commits format.
3. End the description with the output of `python3 ~/.claude/commands/pr-tokens`, the branch's
   Claude Code token usage read from the session transcripts. Once the PR exists,
   `pr-tokens --pr <number>` also counts sessions that drove it from another directory.
4. Merge with **squash** (`gh pr merge --squash --delete-branch`).

## Stacked PRs — prefer to avoid; when unavoidable, agent handles merge

**Default: avoid stacking.** Land the parent PR first, sync `main`,
then branch the child off fresh `main`.

**When stacking is genuinely needed:**

- Be explicit in the child PR body: "Stacked on #<n>. Review after parent lands."
- Agent handles the merge sequence atomically.

### Stacked-merge sequence

**Critical:** merge the parent WITHOUT `--delete-branch`.

```bash
# 1. Merge parent (keep branch alive)
gh pr merge <parent-num> --squash

# 2. Retarget child to main
gh pr edit <child-num> --base main

# 3. Verify
gh pr view <child-num> --json baseRefName

# 4. Merge child
gh pr merge <child-num> --squash --delete-branch

# 5. Cleanup parent branch
git push origin --delete <parent-branch>

# 6. Sync
git fetch origin --prune && git switch main && git pull
```

## Check a step before the step that depends on it

A push or merge can be rejected, and the commands after it still run when its exit code is lost.
A pipeline reports the exit code of its last command, so this deletes the branch after a
rejected push:

```bash
git push origin HEAD:main 2>&1 | tail -3 && git push origin --delete <branch>
```

That chain deleted a branch on 2026-11-27 whose commit had not reached `main`. Keep the exit
code of the command that matters, and run the destructive step only when it is zero:

```bash
git push origin HEAD:main > push.log 2>&1; rc=$?
tail -3 push.log
[ "$rc" -eq 0 ] && git push origin --delete <branch>
```

- Never pipe a push, merge, rebase or `gh pr merge` into `tail`, `grep` or `head` when a later
  command depends on it. Redirect to a file and read the file.
- Before deleting a branch, confirm its tip is in the target:
  `git merge-base --is-ancestor <branch> origin/main`.
- Fetch immediately before a merge or push to a busy branch. A fetch from ten minutes ago is how
  the push gets rejected.
- A deleted branch is recoverable while its commit hash is known: `git branch <name> <sha>`.

## Stash around a pull

`git stash`, fast-forward, `git stash pop` is the way to pull under uncommitted work. Two things
go wrong:

- A pop that conflicts keeps the stash and leaves the resolved files staged. After resolving,
  run `git restore --staged <files>` and `git stash drop`, or the next commit on any branch
  sweeps those files in.
- Both sides often add lines at the same place, such as the top of a changelog. Keep both, then
  check for a row or entry that now appears twice.

Uncommitted work that has sat for days belongs on a branch, where a pull cannot disturb it.

## Self-merge policy

| PR scope | Agent may self-merge? |
| -------- | --------------------- |
| Doc-only (no code files) | **Yes**, after user's explicit approval. |
| Touches code, tests, config | **No.** Wait for human approval. |
| Touches agent rules | **No** — always wait for human approval. |

## Handling auto-formatter drift

If `git status` shows unintended modifications, revert before staging:

```bash
git checkout -- <path-to-unrelated-file>
```

## When this rule conflicts with user intent

Stop and surface the conflict explicitly. Offer the PR path as default.
Only bypass on unambiguous override.
