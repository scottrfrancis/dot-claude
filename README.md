# Claude Code Infrastructure

Personal infrastructure for consistent, context-aware development across projects with Claude Code. This directory (`~/.claude/`) provides global commands, guidelines, and session management that apply to every project. Individual projects extend this foundation with domain-specific skills, hooks, and memory.

## Theory of Operation

The system operates on three principles:

**1. Sessions are stateful, not disposable.** Every session builds on previous work through persistent memory files, session logs with cross-links, and handoff prompts. A SessionStart hook automatically injects the most recent handoff context; `/lets-go` adds git sync and project overview on top; `/session-logger` captures outcomes at session end; `/handoff` bridges the gap when context fills up mid-work.

**2. Projects declare their own lifecycle.** Global infrastructure (commands, guidelines) provides universal capabilities. Projects layer on domain-specific skills, hooks, memory, and outcome tracking via their `.claude/` directory. A tiered setup model (see `guidelines/project-setup.md`) scales from a minimal `CLAUDE.md` to a full lifecycle system with validation hooks and pattern learning.

**3. Feedback loops close automatically.** Hooks fire on file writes and session end to enforce data quality and prevent lost context. Session logs feed into `/mine-sessions` for pattern extraction. Memory files capture reusable insights that improve future sessions. The system learns from its own output.

### Session Lifecycle

```text
[SessionStart hook]         ← auto: inject most recent handoff context
   ↓
/lets-go                    ← optional: sync git, load project docs, surface alerts
   ↓
  [work]                    ← middle: hooks validate writes, track changes
   ↓
[Stop hook]                 ← auto: remind about /session-logger and /handoff
   ↓
/session-logger             ← end: capture outcomes, cross-link to previous session
/handoff                    ← or: generate continuation prompt if context is full
```

### Information Flow

```text
Session logs  →  /mine-sessions  →  pattern recommendations
     ↓                                      ↓
Memory files  →  reusable patterns   →  process refinement
     ↓                                      ↓
Hooks         ←  validate quality    ←  data enforcement
```

## Directory Structure

```text
~/.claude/
├── CLAUDE.md                    # Global instructions loaded into every session
├── README.md                    # This file — theory of operation and reference
├── settings.json                # Per-host permissions; enables the hooks plugin
│
├── hooks/                       # Global hooks (fire for every project)
│   ├── session-status.sh        # SessionStart: point at drift, handoffs, timers (bin/session-status.sh)
│   ├── pre-tool-safety.sh       # PreToolUse: block destructive git/rm/config writes
│   └── session-end-reminder.sh  # Stop: remind once per session about /session-logger and /handoff
│
├── rules/                       # Path-scoped rules: load when Claude touches a matching file
│   ├── python.md, typescript.md, golang.md, shell.md, docker.md, terraform.md
│   ├── markdown.md              # Formatting plus the prose checklist
│   └── testing.md, ci.md, diagrams.md, adr.md   # Point at the skill for that work
│
├── guidelines/                  # Reusable development standards
│   ├── shell-scripts.md         # Bash best practices: error handling, portability
│   ├── conventional-commits.md  # Git commit message format and types
│   ├── readme-documentation.md  # README-centric documentation patterns
│   ├── ai-patterns.md           # LLM integration: caching, routing, RAG, guardrails
│   ├── project-setup.md         # Tiered checklist for bootstrapping new projects
│   ├── shell-escaping.md        # Shell quoting, TTY handling, VS Code compatibility
│   ├── C4-diagramming.md        # C4 Model PlantUML organization
│   ├── prose-style.md           # Anti-AI-smell rules: punctuation, sentence variation, word choice
│   ├── prototype-hygiene.md     # Ship clean: config over code, stable docs, PRs over branches
│   └── security-hardening.md    # Defense-in-depth patterns grounded in breach analysis
│
├── commands/                    # Global commands available in every project
│   ├── lets-go.md               # Session initialization with git sync protocol
│   ├── session-logger.md        # Session summary with effectiveness assessment
│   ├── handoff.md               # Continuation prompt for session handoff
│   ├── mine-sessions.md         # Session log analysis and pattern extraction
│   ├── arch-review.md           # Principal Architect review framework
│   ├── doc-review.md            # Documentation audit: accuracy, DRY, clarity
│   ├── editorial-review.md      # Prose audit: AI tells, voice/tone refinement
│   ├── security-audit.md        # Breach-driven security audit for web apps
│   ├── pickup.md                # Resume from the most recent handoff prompt
│   ├── commit-manual            # Conventional commit helper
│   ├── autocommit.md            # AI-powered commit message generator
│   ├── checkpoint-progress      # WIP commit and session state saver
│   └── extract-adr              # Convert logged decisions to ADRs
│
├── marketplace/                 # Local plugin marketplace, served in place
│   ├── plugins/hooks/           # The global hook registrations, enabled by bin/install.sh
│   └── plugins/sdlc/            # Optional Spec-Driven Development commands, enabled per project
│
└── projects/                    # Per-project session data (auto-managed)
    └── <encoded-path>/          # Session logs, memory snapshots per project
```

## Commands Reference

Commands marked user-only run when typed and are left out of the model's listing, which every session pays for. The reviews marked forked run in a subagent with its own context: the reading stays out of the working session, and the report arrives when it finishes. `/babysit-pr` and `/link-sweep` stay model-invocable because they run under `/loop`, and a scheduled fire passes a user-only command to Claude as text without running it.

### Session Management

| Command | Invocation | Purpose |
| ------- | --------- | ------- |
| **lets-go** | `/lets-go [role with task]` | Initialize a session: read project docs, run git sync protocol (fetch, compare ahead/behind, recommend pull/push/branch), check recent session logs |
| **session-logger** | `/session-logger [topic]` | Create structured session summary with: activities, decisions, reusable insights, effectiveness assessment. Cross-links to previous session log automatically |
| **handoff** | `/handoff [topic notes]` | Generate forward-looking continuation prompt for the next session. Use when context window is filling up or when pausing work mid-task. Saves to `session-logs/handoff-*.md` |
| **memorialize** | `/memorialize [topic]` | User-only. Close out a thread at a context shift: sort durable from transient, propose dated MEMORY.md entries, name promotion candidates (guideline / ADR / `okf-knowledge`), then confirm whether it is safe to clear |
| **mine-sessions** | `/mine-sessions [days:N] [save]` | User-only, forked. Analyze session logs for patterns, metrics, and process improvement recommendations. Extracts reusable insights, tracks decision evolution, identifies process friction |
| **pickup** | `/pickup` | Resume from the most recent handoff: load handoff file, quick git sync, archive the handoff so it isn't re-injected next session |

### Git and Code Quality

| Command | Invocation | Purpose |
| ------- | --------- | ------- |
| **commit-manual** | `/commit <type> [scope] <description>` | Create a conventional commit with validated type |
| **autocommit** | `/autocommit [-n] [-t type] [-all]` | User-only. Stage tracked changes and commit with an AI-generated conventional commit message; `-n` prompts for confirmation |
| **arch-review** | `/arch-review` | User-only, forked. Principal Architect review: AWS/SOLID frameworks, security, testing, AI patterns, technical debt |
| **extract-adr** | `/extract-adr` | Convert significant decisions from session logs into Architecture Decision Records |
| **doc-review** | `/doc-review` | User-only, forked. Audit project documentation for accuracy, DRY, and clarity; commit fixes on a `docs/review-*` branch |
| **editorial-review** | `/editorial-review [style]` | Audit prose for AI-generated patterns; refine toward a target voice or style |
| **security-audit** | `/security-audit` | User-only, forked. Breach-driven security audit: OWASP top 10, secrets exposure, injection, auth weaknesses |

### System Operations

| Command | Invocation | Purpose |
| ------- | --------- | ------- |
| **checkpoint-progress** | `/checkpoint-progress <root> <message>` | Create WIP commit and log session state |

### Also Available

Every remaining command in `~/.claude/commands/`.

| Command | Invocation | Purpose |
| ------- | --------- | ------- |
| **babysit-pr** | `/babysit-pr` | Monitor a PR for check results, reviews, and merge readiness; pairs with `/loop` |
| **build-pdf** | `/build-pdf` | User-only. Build a PDF from ordered markdown sections via the `md2pdf` CLI and a `report.yaml` manifest |
| **export-prompts** | `/export-prompts` | Python: export AI agent prompt history (Droid + Claude Code sessions) to markdown, by date or range |
| **link-sweep** | `/link-sweep` | One target per invocation of the federation link audit; designed to run under `/loop` |
| **pr-tokens** | `~/.claude/commands/pr-tokens [--pr N]` | Python: the current branch's Claude Code token usage as a PR-description snippet, by model, read from the session transcripts through `bin/transcripts.py` |
| **punch** | `/punch` | User-only. Drive the local `punch` time tracker (start/stop/status/log); project-aware, syncs to hasami via the time-push agent. Renamed from `/b` on 2026-08-14; `b` remains a symlink |
| **review-pr** | `/review-pr` | User-only, forked. PR code review: bugs, security, missing tests, style; works with PR numbers or branches |

### SDLC plugin

The seven Spec-Driven Development commands (`discovery-init`, `interview-to-spec`, `gherkin`, `assumptions`, `trace-check`, `constitution`, `design-review`) are the `sdlc` plugin in `marketplace/plugins/sdlc/`, typed as `/sdlc:<name>`. A project that uses them enables `sdlc@dot-claude` in its `.claude/settings.json`, and `bin/install.sh` declares the `dot-claude` marketplace on each host. [marketplace/plugins/sdlc/README.md](marketplace/plugins/sdlc/README.md) has both snippets.

## Guidelines Reference

Topic guidelines are skills or rules. A skill lives in `skills/<name>/SKILL.md`, and Claude Code lists it by its description and loads it when the work matches. A rule lives in `rules/<name>.md` and loads when Claude reads, writes or edits a file its `paths:` match (see Rules below). `guidelines/<name>.md` is a symlink to whichever it became, so every path below still resolves. Skill names are lowercase, so `C4-diagramming.md` is the `c4-diagramming` skill and `2x2-status-report.md` is `status-report-2x2`.

Four stay plain guidelines, read when something points at them: `central-ops-knowledge`, `beaufort-todo-announcements` and `environments-and-llm-spend` (homelab doctrine), and `memory`. NPU/GPU session safety, with `session-cleanup` and `validate-hw-env`, lives in the one project that uses it.

| Guideline | When to Apply |
| --------- | ------------ |
| **2x2-status-report.md** | Quad-chart format for short weekly status reports (Last week / This week / Risks / Asks); SA-org tradition, not the canonical Amazon WBR |
| **C4-diagramming.md** | PlantUML file organization for C4 diagrams (modular includes, C1/C2/C3 layout, boundary conflicts) |
| **adr.md** | Canonical Architecture Decision Record convention: docs/decisions/ADR-NNNN, numbering, status lifecycle, FR-### traceability |
| **ai-cron-tool-delegation.md** | When a cron skill must produce a number, build a deterministic helper and wire it via cron payload — not via SKILL.md or AGENTS.md |
| **ai-patterns.md** | LLM integration patterns: caching, routing, guardrails, RAG |
| **architecture-diagrams.md** | AWS reference-diagram visual conventions (numbered flow, icon/color rules, boundaries, critique rubric, reference assets); GCP/multi-cloud adaptation; companion to C4-diagramming.md |
| **business-transformation.md** | Client advice, strategy, use cases and coaching material: AI as the trigger for business change, framed with Christensen's jobs to be done, S-curves and the innovator's dilemma |
| **central-ops-knowledge.md** | The vision + doctrine for the central, authoritative, dynamic+archival ops-knowledge state (`okf-knowledge` bundle + wiki, served live via the `kb-mcp` filesystem MCP + `kb-static` browse on mini; Hazel/OpenWebUI is one client); consult-before-acting, write-back. Propagated to all AI tools. |
| **ci-local-parity.md** | Run exact CI commands locally before pushing; install all scanners; budget for pre-existing issues |
| **conventional-commits.md** | Standardized commit message format |
| **data-diode-list-control.md** | Black/white/gray list pattern for one-way egress boundaries (scrub/allow/pending-promotable); the gray list discovers unknowns before they leak |
| **docker.md** | Rule. Multi-stage builds, security, layer optimization |
| **docx-conversion.md** | python-docx over pandoc; color palette, typography, hyperlinks |
| **git-workflow.md** | Branch + PR discipline; never commit/push main; stacked-PR handling |
| **glossary.md** | Terms that mean something specific here — seeded from real collisions, anti-meanings, segmented like memory |
| **golang.md** | Rule. JSON response safety (no fmt.Fprintf), gosec patterns, G104 triage |
| **markdown-formatting.md** | Rule (`rules/markdown.md`). Blank lines around lists, headings and fences, plus the prose checklist |
| **project-setup.md** | Tiered checklist for bootstrapping new projects with hooks, memory, and session tooling |
| **memory.md** | Recording durable non-obvious context — one dated fact per line, no personal data, decay and promotion rules |
| **prose-style.md** | Anti-AI-smell rules for narrative writing: punctuation, sentence variation, transitions, word choice |
| **prototype-hygiene.md** | Ship clean from day one: config over code, stable docs over stale state, PRs over branches |
| **python.md** | Rule. Type hints, error handling, imports, pytest |
| **readme-documentation.md** | Organizing project documentation with README as central hub |
| **rule-conflict-protocol.md** | Two instructions or two codebase patterns requiring incompatible things — stop, log to `logs/rule-conflict-log.md`, present at least three options |
| **security-hardening.md** | Defense-in-depth patterns grounded in real-world breach analysis |
| **shell-escaping.md** | Complex shell commands — quoting rules, heredocs, VS Code terminal escaping |
| **shell-scripts.md** | Directory management, error handling, and portability |
| **terraform.md** | Rule. Module structure, state management, security |
| **testing.md** | Test pyramid, mocking, CI integration, framework-specific notes |
| **typescript.md** | Rule. Strict types, functional components, error boundaries |

## Skills

Global skills live in `skills/<name>/SKILL.md`. The topic guidelines above are skills too, hidden from the `/` menu with `user-invocable: false`.

Claude Code loads skills from the active config dir: `~/.claude`, or `$CLAUDE_CONFIG_DIR`. A profile config dir (`~/.claude-profiles/<p>/.claude`, `~/.claude-ailab`) symlinks parts of this repo but not `skills/`, so no repo skill loads there until it is linked. `bin/install.sh` adds one link per skill, plus `bin/`, `rules/`, `doctrine/`, `memory/` and `host.md`, to every config dir whose `CLAUDE.md` links here. It is a dry run unless given `--apply`, and it never replaces what it did not create. Re-run it after adding or removing a skill. `bin/session-status.sh` reports a config dir with missing links.

| Skill | Purpose |
| ----- | ------- |
| **explain-diff-html** | Rich, interactive HTML explanation of a code change, diff, branch, or PR |
| **explain-diff-md** | The same as a single self-contained Markdown file (fits the wiki / OKF knowledge base) |

## Rules

Each file in `rules/` opens with a `paths:` list of globs, and Claude Code loads it when Claude reads, writes or edits a matching file, including one it is creating. Globs match from the session's working directory, and each starts with `**/` so it matches at any depth. A rule whose frontmatter fails to parse loads in every session instead, so `tests/test-rules.sh` checks the frontmatter strictly, checks that each file type maps to exactly the rules it should, and keeps each rule under 1KB (2KB for Markdown).

| Rule | Loads for | Holds |
| ---- | --------- | ----- |
| `python.md` | `*.py`, `*.pyi` | Type hints, exceptions, imports, pytest |
| `typescript.md` | `*.ts`, `*.tsx`, `*.mts`, `*.cts` | Strict types, `Result` errors, async, React |
| `golang.md` | `*.go`, `go.mod` | JSON responses, gosec, G104 triage |
| `shell.md` | `*.sh`, `*.bash` | Script skeleton and the macOS portability traps |
| `docker.md` | Dockerfiles, compose files, `.dockerignore` | Image and compose standards |
| `terraform.md` | `*.tf`, `*.tfvars` | Layout, state, security, naming |
| `markdown.md` | `*.md`, `*.mdx` | The prose checklist and Markdown spacing |
| `testing.md` | test files and `tests/` | Points at the `testing` skill; red first, the mutation check |
| `ci.md` | `.github/workflows/` | Points at `ci-local-parity` |
| `diagrams.md` | `*.puml`, `*.plantuml` | Points at `c4-diagramming` and `architecture-diagrams` |
| `adr.md` | `docs/decisions/`, `ADR-*.md` | Points at the `adr` skill |

## Onboarding Guides

| Guide | For |
| ----- | --- |
| [copilot-to-claude-code.md](./guides/copilot-to-claude-code.md) | GitHub Copilot users: mental model shift, setup, session lifecycle, permissions, commands |

## Hosts

CLAUDE.md holds the rules that apply everywhere. What a host adds comes from `~/.claude/host.md`, which CLAUDE.md imports and git ignores. On the homelab hosts (Studio, razer, hasami, dev.local) it holds one line:

```text
@~/.claude/doctrine/homelab.md
```

That file carries the homelab names (the local model and the dev host), time tracking, Beaufort announcements, and the central ops knowledge block. The rules that must hold everywhere stay in CLAUDE.md: paid models and prod promotion only on request, and the design-pattern block. `bin/doctrine.sh` copies both doctrine blocks to the downstream dot-repos, each from whichever of the two files carries it. A host outside the homelab leaves `host.md` empty. Claude Code skips a missing import silently, so `bin/session-status.sh` reports a missing `host.md`, and any import in it that does not resolve.

To set up a homelab host:

1. Clone this repo to `~/.claude`, or link it there.
2. Run `<checkout>/bin/install.sh --doctrine homelab` to see what it would do, then again with `--apply`. Use the full path: a profile has no `~/.claude/bin` until the installer has run. It creates `host.md` in the checkout, links it with `doctrine/`, `memory/`, `bin/`, `rules/` and every skill into each profile, and enables the hooks plugin in each `settings.json`, after a backup, removing the hand-written registrations the plugin replaces. A host outside the homelab passes `--doctrine none`. An existing `host.md` is never overwritten.
3. Set `"cleanupPeriodDays": 90` in `settings.json` so transcripts last long enough for `/mine-sessions` and usage reviews.
4. Plugins synced from the claude.ai account load in every Claude Code session, with their skills in the listing and their MCP servers at startup. Turn off the ones Claude Code does not use with `claude plugin disable <name>@synced --scope user` (`claude plugin list` names them); they stay on in claude.ai. To offer the `sdlc` plugin to projects, declare the `dot-claude` marketplace as [its README](marketplace/plugins/sdlc/README.md) shows.
5. Start a session. The status block should be silent, and `/memory` should list `host.md` and `doctrine/homelab.md`. `<checkout>/bin/install.sh --check` runs the same checks for every config dir on the host and exits 1 when one needs fixing.

## Hooks System

Hooks are shell scripts that fire on specific Claude Code events. They operate at two levels:

- **Global** (the hooks plugin, which `~/.claude/settings.json` enables): Fire for every project. Handle session lifecycle automation.
- **Project** (`.claude/settings.local.json`): Add domain-specific checks. Layer on top of global hooks.

### Global Hooks

| Event | Hook | What It Does |
| ----- | ---- | ------------ |
| **SessionStart** | `session-status.sh` | Runs `bin/session-status.sh --hook` on `startup` and `clear`. Points at what needs attention and is silent otherwise: drift on dot-claude, the downstream dot-repos, the project and its nested repos (no fetch); handoffs from the last 7 days, without reading or moving them; an open `punch` timer; what `bin/install.sh --check` finds in the session's config dir (missing links, `host.md`, the hooks plugin); overdue conformance items; stale `ACTION_ITEMS.md` entries; and the output of an executable `.claude/session-start.sh` in the project. `load-handoff-context.sh` is a deprecated alias for it. |
| **PreToolUse** | `pre-tool-safety.sh` | Blocks (exit 2) destructive operations: `git reset --hard`, an unguarded `git push --force`, `git worktree remove --force`, `rm -rf`, redirects to sensitive config files, killing processes that match `claude`, and `session-cleanup` without its flag. Asks the user (a permission prompt) before a commit or push on a repo's default branch (`origin/HEAD`, else `main` or `master`), and before `session-cleanup --kill-all-claude`. |
| **PreToolUse** | `kb-first.sh` | On homelab hosts (those whose `host.md` imports `doctrine/homelab.md`), refuses (exit 2) a command that stops, disables, removes, restarts or reconfigures a service (`systemctl`, `docker`, `docker compose`, `launchctl`, `openclaw gateway`, `pkill`, writes to `/etc` or compose files) and an Edit or Write to system config, until the session has looked something up in the knowledge base: a kb-mcp call, or a read or search of an `okf-knowledge` checkout. Rule 1 of `guidelines/central-ops-knowledge.md`. Without a transcript it lets the command through. `KB_FIRST_HOOK=off` turns it off. |
| **PreCompact** | `pre-compact-memorialize.sh` | Snapshots branch, outstanding conformance items and uncommitted files before context is compacted, and steers what the summary preserves. Advisory. |
| **SessionStart** | `account-mismatch-warn.sh` | Warns when the cwd's expected Claude account (`.account-context` marker, else git remote) does not match the logged-in oauth account. Clients come from the host's gitignored `accounts.local` (format in `accounts.local.example`), so no client name is in this repo. Advisory only; silent on match; needs `jq`. |
| **PostToolUse** | `prose-check.py` | After a Markdown write, checks the mechanical prose rules: the dash budget `max(2, lines/40)`, the corrective frame on added lines, and bold density. Judges only what the write added, and returns findings to the model (exit 2). A file containing `prose-check: off` is skipped. |
| **Stop** | `session-end-reminder.sh` | Stop fires after every reply, so this speaks once per session: it reminds about `/session-logger` (3+ files changed) and `/handoff` (5+ files changed) when neither has been run today. Also reminds about `/lint-action-items` when an outline-format `ACTION_ITEMS.md` has items past the 7-day prune window. |

`settings.json` is gitignored because it holds per-host and account state, so the registrations live in the hooks plugin and `bin/install.sh` enables it on each host. **Until the installer runs, a fresh clone has the hook scripts and no hook fires.**

### Project Hook Types

| Event | When It Fires | Use Case |
| ----- | ------------ | -------- |
| **PostToolUse** | After Write/Edit/MultiEdit | Validate file structure, enforce data quality rules |
| **Stop** | Session ending | Domain-specific reminders (stale data, unprocessed inbox) |

### Hook Design Rules

- **Advisory by default** — most hooks warn on stderr and exit 0; PreToolUse hooks may exit 2 to block an operation and prompt the user to confirm
- **Fast** — no network calls, no heavy computation. `timeout` is in seconds: 10 is plenty for a local check (a registered `5000` is 83 minutes)
- **Defensive** — `set -euo pipefail`, drain stdin with `cat > /dev/null` or `jq`, guard all greps with `|| true`
- **Context injection** — SessionStart hooks can output JSON with `additionalContext` to inject text into Claude's context

### Hook Registration Pattern

The global set lives in the hooks plugin, `marketplace/plugins/hooks/hooks/hooks.json`, where `tests/test-hooks-plugin.sh` holds it in place:

| Event | Matcher | Script | Timeout (s) |
| ----- | ------- | ------ | ----------- |
| SessionStart | `^(startup\|clear)$` | `session-status.sh` | 30 |
| SessionStart | every start | `account-mismatch-warn.sh` | 10 |
| PreToolUse | `Bash` | `pre-tool-safety.sh` | 10 |
| PostToolUse | `Write\|Edit\|MultiEdit` | `prose-check.py` | 10 |
| Stop | every reply | `session-end-reminder.sh` | 10 |

Claude Code serves the plugin in place from the checkout, so a pull updates it with no reinstall. Each command reaches its script as `${CLAUDE_PLUGIN_ROOT}/../../../hooks/<script>`, which resolves the same way under any HOME. `bin/install.sh --apply` writes the two settings that turn it on:

```json
{
  "extraKnownMarketplaces": {
    "dot-claude": { "source": { "source": "directory", "path": "/Users/you/.claude/marketplace" } }
  },
  "enabledPlugins": { "hooks@dot-claude": true }
}
```

A hook the plugin does not carry is registered in `settings.json` by hand: the host-specific ones (herdr, iTerm status) and `pre-compact-memorialize.sh`. A hand-written registration of a script the plugin carries would run it twice, so the installer removes those and `--check` reports any that come back. A project adds its own hooks in `.claude/settings.local.json`, with paths relative to the project.

## Contributing to Guidelines

1. Update guidelines when you discover new patterns or best practices
2. Include both positive examples (do this) and negative examples (avoid this)
3. Explain the reasoning behind each guideline
4. Keep guidelines concise but comprehensive

Durable behavioral rules belong in `CLAUDE.md`, which is loaded on every turn. Reference
detail, indexes, and anything addressed to a human belong here.

## Setting Up a New Project

Follow `guidelines/project-setup.md` for the full checklist. The short version:

**Tier 1 (all projects):** Create `CLAUDE.md` at project root, `.claude/memory/MEMORY.md` for persistent context, and `session-logs/` for session logs and handoffs. Global commands (`/lets-go`, `/session-logger`, `/handoff`, `/pickup`) and global hooks (the session-start status, Stop reminders) work immediately with no per-project setup.

**Tier 2 (tracked projects):** Add `.claude/settings.local.json` for permissions and hook registration. Add a Stop hook for session-end reminders. Create `.claude/session-logs/` directory.

**Tier 3 (domain lifecycle):** Add custom skills in `.claude/skills/`, outcome tracking files, pattern memory, and validation hooks. Build these incrementally as workflows emerge — not all at once.

### Extending Base Commands (The `super()` Pattern)

Project commands shadow global commands of the same name — there's no automatic composition. But the global file still exists on disk. A project can delegate to the base and add domain logic:

```markdown
# Project .claude/commands/lets-go.md
---
description: Session init with domain-specific dashboard
---

## Base Protocol
Read and follow the session initialization protocol defined in ~/.claude/commands/lets-go.md.

## Domain Extensions
After the base protocol completes, additionally:
- Check domain-specific tracking files...
- Surface project-specific alerts...
```

This gives each project a single `/lets-go` entry point while keeping the base class clean. Projects that don't need extensions inherit the global version unchanged.

## Permissions Model

Permissions operate at two levels:

- **Global** (`~/.claude/settings.json`): Whitelists commonly used tools across all projects — git operations, package managers, AWS CLI, Docker, language runtimes
- **Project** (`.claude/settings.local.json`): Adds project-specific permissions (WebFetch domains, tool access, additional directories) and hook configuration

Project settings supplement global settings. Both use the same format:

```json
{
  "permissions": {
    "allow": ["Bash(git:*)", "WebFetch(domain:example.com)"],
    "deny": []
  }
}
```

## Cross-Tool Session Protocol

Session logs are written to `session-logs/` at the project root — a shared location accessible by Claude Code, Cursor, Copilot, and Droid. Legacy locations (`.claude/session-logs/`, `.factory/logs/`) are searched as fallbacks.

All session logs and handoff files include YAML frontmatter with a `tool:` field (e.g., `tool: claude-code`) so any receiving tool knows the source. This enables cross-tool session continuity — a handoff written in Cursor can be picked up by Claude Code, and vice versa.

## Conformance Tooling

Deterministic shell checks under `bin/`, no model tokens. Each has a suite in `tests/`, and
`.github/workflows/validate.yml` runs them on every push.

- `bin/conformance.sh --project . --quiet` - the entry point: reports conflicts awaiting a
  decision, memory facts unchanged for 180 days, and whether `/mine-sessions` is overdue. `/lets-go` runs it as a session-start probe.
- `bin/doctrine.sh check|sync` - propagate marker-delimited doctrine blocks from this repo to the
  downstream `dot-*` repos listed in `doctrine/targets.conf`. dot-claude is primary; downstream
  copies are replaced from it and are never a source.
- `bin/install.sh --check` - for every config dir on the host: the links into this checkout,
  `host.md` and its imports, and whether `settings.json` enables the hooks plugin. Each problem
  comes with the command that fixes it. `bin/session-status.sh` runs it for the session's own
  config dir.
- `bin/transcripts.py tokens|usage` - reads Claude Code's session transcripts in every config dir
  on the host: token usage for one branch (behind `pr-tokens`), and per-session commands, skills
  and tokens for a window (behind `/mine-sessions`). No model tokens.
- `bin/check-glossary.sh`, `bin/check-conflict-log.sh`, `bin/check-public-memory.sh`,
  `bin/memory-scope.sh` - the individual tiers.

## Changelog

- 2026-12-18: A `business-transformation` guideline records how Scott frames client work: most of it
  is business transformation that AI set off, read through Christensen's jobs to be done,
  S-curves, and resources, processes and values.

- 2026-11-27: Client names left the repo. The account check, the statusline and
  `bin/memory-scope.sh` read clients from a gitignored `accounts.local` at the checkout root,
  through `bin/accounts-lookup.sh`; the built-in cases cover only personal accounts. The
  history of this repo and its siblings was rewritten to remove client names.
- 2026-11-26: One installer sets a host up. `bin/install.sh`, grown from `link-config.sh` (kept
  as its old name), links each config dir, creates `host.md` from `--doctrine`, and enables the
  hooks plugin in each `settings.json`, removing the hand-written registrations it replaces.
  The global hook registrations moved from each host's `settings.json` into
  `marketplace/plugins/hooks/`, so they are versioned and tested. `install.sh --check` holds
  the config checks `bin/session-status.sh` used to carry.

- 2026-11-26: Token and usage numbers come from Claude Code's own transcripts.
  `bin/transcripts.py` sums a branch's tokens by model across every config dir on the host and
  reports per-session commands, skills and tokens for a window. `pr-tokens` and `/mine-sessions`
  read it. The `log-session-tokens` hook, which read Droid's session files into a ledger that
  never existed on Studio, and the `pr-token-tracking` skill are retired; the PR rule is one
  step in `git-workflow`.

- 2026-11-26: The safety hook asks before a commit or push on a default branch, so a repo that
  commits to main by design is one approval away and every other repo gets a branch. It blocks
  killing processes that match `claude` and an unflagged `session-cleanup`, and asks before a
  flagged one. The hardware session-safety guideline, `session-cleanup` and `validate-hw-env`
  moved to the one project that uses them.

- 2026-11-26: The skill listing gets smaller. Nine commands only Scott starts are user-only,
  five reviews run forked, every skill description is at most 200 characters and leads with
  when to use it, and the seven SDLC commands moved to an optional `sdlc` plugin in
  `marketplace/`. `tests/test-listing.sh` holds each of these in place.

- 2026-11-26: Path-scoped rules replace the skill gate. Eleven files in `rules/` load when
  Claude touches a matching file: the Python, TypeScript, Go, Docker, Terraform and Markdown
  skills became rules, a shell rule took the portability facts from `memory/MEMORY.md`, and four
  short rules point test, workflow, diagram and ADR files at their skills. `hooks/skill-gate.py`
  and the `karpathy-principles` skill are retired, and the commit format is two lines in
  CLAUDE.md. `bin/session-status.sh` names a profile without `rules/` and any registered hook
  script that does not exist.

- 2026-11-25: Port the findings of a laptop fork's audit. CLAUDE.md drops from 27KB to about 4KB of
  rules: homelab rules and the central ops block move to `doctrine/homelab.md`, imported through a
  gitignored per-host `host.md`, while the paid-model and prod rules and the design-pattern block
  stay in CLAUDE.md so no host can lose them. The command index, hooks, tooling and this
  changelog live here. `memory/MEMORY.md` is pruned to facts recorded nowhere else and imported, so it loads.
  Absolute wording (REQUIRED, CRITICAL, "you do not have another exception") becomes rules with
  reasons. Earlier in the same port: `bin/session-status.sh` replaced the duplicated session
  probes, handoffs became pointers, `session-cleanup` stopped killing every session, and 31
  topic guidelines became skills with a skill gate and a prose check.

- 2026-09-19: Take the additive half of the agent-spec work (PR #12, open since 2026-08-18): the
  conformance tooling under `bin/` with seven test suites and a CI workflow, the rule-conflict /
  memory-scope / glossary guidelines, `/memorialize`, and two hooks. Its 245-line CLAUDE.md
  restructure was dropped: it predated the always-on prose style and the ingest-hygiene
  guideline, and replaying it would have fought newer work. Closed PR #11 (`/b` -> `/punch`) as
  superseded -- that rename reached main another way


- 2026-09-10: Prose style adds three sections from a reader's feedback on the eval-spend series: the corrective frame and its disguises, plain register (no epigram kickers, staged reveals or fragment runs), and concrete nouns (an abstract-noun watch list, with "edge" first). Adds the principle that a rule names a move, so rewording the move keeps the tell, plus a candidate-finder grep and a noun counter. `/editorial-review` audits for all three. Propagated to dot-cursor, dot-droid, dot-copilot and dot-opencode, which were still on the text from before 2026-09-02

- 2026-09-02: Prose style becomes **always on, all written output**, and the "does not apply to technical documentation" exemption is removed. That exemption let one knowledge bundle reach 2,190 em-dashes across 56 files before it was noticed. Adds a testable em-dash threshold, a **state-what-is** rule (documents do not narrate their own edit history), and bold discipline

- 2026-08-31: House style for environments + the LLM spend gate — Studio works, dev.local is dev AND staging, prod only on explicit promotion; dev-ai.local for all smoke/functional tests, cloud LLMs gated on an explicit ask

- 2025-01-31: Initial setup with shell script guidelines
- 2026-02-17: Establish as pure base class — remove project-specific content, document extension pattern
- 2026-03-10: Add PreToolUse safety hook; create MEMORY.md; clean up settings.json; document checkpoint-progress and extract-adr
- 2026-03-10: Add guides/ directory; copilot-to-claude-code.md onboarding guide
- 2026-03-11: Add /review-pr and /babysit-pr commands; add testing guideline
- 2026-03-27: Cross-tool session sync — session-logs/ as shared primary location, YAML frontmatter with tool: field, multi-location search in all commands/hooks, project docs integration (docs/guidelines/, docs/adr/, AGENTS.md) in review commands
- 2026-05-11: Add surface-conflicts global rule; karpathy-principles "read before you write" delta; testing.md "tests must be able to fail" section; prototype-hygiene.md "fail loud" rule
- 2026-05-21: Add 2x2-status-report guideline (quad-chart weekly status; disambiguates from canonical Amazon WBR)
- 2026-08-13: Completeness audit — index 8 previously undocumented guidelines/commands, add a Skills section, document the `account-mismatch-warn` hook and the unregistered `log-session-tokens`, note that gitignored `settings.json` means a fresh clone has no hook registration
- 2026-06-30: Add `/b` command + time-tracking touchpoints in `/lets-go`, `/session-logger`, `/handoff` (remind-don't-auto policy); local `b` time-tool on studio-3 → `time-push` → hasami ingest (`bronze.time_entry`, `task_raw`)
- 2026-08-14: Rename `b` → `punch` (`b` kept as a symlink); fix the tracker-detection snippet in all three commands — the macOS-only `dscl` lookup returned empty under a sandbox and reported "not installed" on a host that had it. Now tries `getent` then `dscl`, and treats an empty home as not-found rather than building `/bin/punch`. Installed on dev.local
