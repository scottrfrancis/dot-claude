# Homelab doctrine

Rules that depend on Scott's homelab: Studio, razer, hasami and dev.local. Each of those hosts
imports this file from its gitignored `~/.claude/host.md`. A host outside the homelab, such as a
client laptop, does not import it, and none of this applies there.

## Environments

CLAUDE.md sets the rules for paid models and prod. These are the homelab names they refer to.

- `dev-ai.local` is the local model for all smoke and functional tests. Test functionality, not
  output quality: a local model's weak prose is not a finding. Detail:
  `guidelines/environments-and-llm-spend.md`.
- Work happens on Studio, sometimes razer. `dev.local` is both dev and staging, and testing and
  evaluation happen there. A green `dev.local` run is not a request to promote to prod.

## Time tracking

The local `punch` tool records billable time in `~/.beaufort/data/time.db`, which a push agent
syncs to hasami (`time-push` under launchd on macOS, `beaufort-time-push` as a systemd user timer
on Linux). Remind Scott about timers and never start or stop one yourself, because a timer posts
real billable state. `/punch` drives it, and the session-start status reports an open timer.
Before saying `punch` is absent, check `command -v punch`: inside the Claude Code sandbox it
cannot open its database, which looks like absence and is not.

## Action items

Project agents announce Scott's open action items to Beaufort with `todo_add` on the `beaufort`
MCP, and keep them current with `todo_update` and `todo_close`. Send the headline, a summary and
a link; the project keeps the details. Detail: `guidelines/beaufort-todo-announcements.md`.

<!-- central-ops-knowledge: begin -->
## Central Ops Knowledge: shared doctrine for all my AI tools

I keep one central, authoritative ops-knowledge state for my homelab and home. It is dynamic:
live, current and queryable by every person and AI on the LAN. It is also archival: durable and
portable enough to hand to anyone taking over anything. It lives in the `okf-knowledge` bundle,
whose authoritative bare repo is `vault:/volume1/gitrepos/okf-knowledge.git`, with working clones
on hasami (`~/okf-knowledge`) and Studio (`/Volumes/workspace/okf-knowledge`) and `wiki/`
alongside. Infra content moved there from the older `HomeAssistant/home-ops/` on 2026-07-01.

mini serves the bundle from its own clone, pulled from vault every 15 minutes. Agents read it
through the read-only `kb-mcp` MCP: `mini.local:8094/mcp` for MCP clients such as Claude Code,
and `mini.local:8092` as the REST wrapper Hazel/OpenWebUI uses. Its tools are `list_bundles`,
`search`, `read_file` and `list_dir`. People browse it in `okf-portal` (`mini.local:8090`), which
renders the markdown on each request. Scheduled jobs keep it current: weekly probes
(`.okf/run-scans.sh`) and a daily lint run as OpenClaw jobs on hasami. Ingesting the bundle into
the Librarian RAG is on indefinite hold, because the MCP reads markdown live with no re-index.
Full doctrine: `~/.claude/guidelines/central-ops-knowledge.md`.

Operating rules for every agent (Claude, OpenCode, Codex, Cursor, Droid, Copilot…):
1. **Consult before acting on infrastructure.** Before stopping or changing a service, host or
   config, check the knowledge base for what it is and why. Stale assumptions cause outages. On
   the LAN, query it through `kb-mcp`, or read the bundle markdown directly (on hasami,
   `~/okf-knowledge/`, for example `infra/`). Off the LAN, read a repo checkout.
2. **Write back.** When you learn or change something about the ops state, record or flag it so
   it stays current. Session-only knowledge is lost.
3. **OKF form.** Plain markdown and YAML, with no secrets (pointers only), readable by any tool.
4. **Local-first and WAN-tolerant.** Prefer local models, files and Kiwix; the knowledge must
   work with the internet down.
5. **Respect boundaries.** Household surfaces stay LAN-only. Don't touch tailnet hosts that
   aren't Scott's.
<!-- central-ops-knowledge: end -->
