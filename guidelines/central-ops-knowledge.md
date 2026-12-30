# Central Ops Knowledge — doctrine (canonical)

The vision, stated by Scott: **build up a central, authoritative ops-knowledge state that is
usable dynamically by all the humans and AIs on the LAN, as well as anyone taking over
anything. Dynamic, but archival.**

This is the single source of truth for that doctrine. Every AI tool's global instructions
(`~/.claude/CLAUDE.md`, the `dot-*` repos' `CLAUDE.md`/`AGENTS.md`) carry a short pointer
block to it.

## What it is

| Property | Meaning |
|----------|---------|
| **Central** | One knowledge base, not scattered across heads, configs, and chat logs. |
| **Authoritative** | The place you trust for "what is this and *why*." |
| **Dynamic** | Live and current — queryable in real time by any human or AI on the LAN, and kept fresh by self-tracking probes. |
| **Archival** | Durable, portable, hand-off-able to anyone taking over any subsystem (succession is one mode). |

## Where it lives

- **Knowledge base:** the **`okf-knowledge` bundle** — the durable authoritative home (OKF v0.1;
  infra content promoted from the older `HomeAssistant/home-ops/` on 2026-07-01, authoritative going
  forward). Vault-authoritative bare repo `vault:/volume1/gitrepos/okf-knowledge.git`; working clones
  on **hasami → `~/okf-knowledge`** and **Studio → `/Volumes/workspace/okf-knowledge`**; the Karpathy
  **`wiki/`** rides alongside. On the LAN, agents read the bundle from the nearest clone (on hasami:
  `~/okf-knowledge/` — e.g. `infra/hosts.md`, `infra/beaufort.md`, `infra/ai-stack.md`).
- **Dynamic access:** served live off an `okf-knowledge` git clone on `mini` (15-min `git pull`) as two
  LAN-only services — the **`kb-mcp` filesystem MCP** (`mini:8092`; read-only
  `search`/`read_file`/`list_dir`; a standard MCP any agent registers — **Hazel**/OpenWebUI is
  one client, reusable by Claude Desktop, Cursor, OpenClaw too) and **`kb-static`** HTML browse
  (`mini:8090`) for humans. The MCP reads markdown **live** — no re-index. See
  `home-ops/software/kb-serving.md` and
  `wiki/decisions/2026-07-09-kb-access-via-filesystem-mcp.md`.
  - *RAG on hold:* ingesting the bundle into the **Librarian RAG** (pgvector @ vault:5433,
    Ollama @ dev-ai) is on **indefinite hold**; the Librarian still serves its estate/wisdom
    corpus. Revisit only if semantic retrieval outgrows the MCP's substring search.
- **Stays current via:** the `tools/*-scan.sh` self-tracking probes (network, resilience,
  equipment, automations) — run weekly on `mini`.

## Operating rules for every agent (Claude, OpenCode, Codex, Cursor, Droid, Copilot…)

1. **Consult before you act on infrastructure.** Before stopping, changing, or "cleaning up"
   a service, host, container, or config, check the knowledge base for **what it is and
   *why*.** Stale assumptions cause outages.
   - *Cautionary tale (2026-06-19):* an agent disabled the "Gonkulator" MCP stack on `mini`
     on stale "client project concluded" intent — while it was live for a hasami project.
     The knowledge to prevent that belongs here, consulted first.
   - *Enforced by a hook (Scott's call, 2026-12-20):* on homelab hosts, `hooks/kb-first.sh`
     refuses a command that stops, disables, removes, restarts or reconfigures a service, and
     an edit to system config, until the session has looked something up in the knowledge
     base. `KB_FIRST_HOOK=off` turns it off.
2. **Write back.** When you learn or change something about the ops state, **record it (or
   flag it)** in the knowledge base so it stays current. Session-only knowledge is lost.
3. **OKF form.** Plain markdown + YAML frontmatter, **secrets-never** (pointers only),
   conformant so any tool/agent or human can read it.
4. **Local-first / WAN-tolerant.** Prefer local LLM/files/Kiwix; the knowledge and the
   assistant must work with the internet down and subscriptions lapsed.
5. **Respect boundaries.** Household/help surfaces stay **LAN-only**; don't touch non-Scott
   tailnet hosts (e.g. Alice's Mac) without asking.
6. **The LAN is a trusted surface (decided 2026-07-10); Scott's personal cloud is inside the
   trust perimeter (decided 2026-07-13).** Raw bundles across **all** visibility tiers — including
   `sensitive` (health, finance, estate) — **may be served to humans and agents on the LAN**
   (kb-static / kb-mcp / Hazel / the mini portal). **Scott's personal OneDrive and Google Drive
   are trusted** — he already keeps PHI/PII/PCI there — so **plaintext sensitive content may leave
   the LAN to those personal-cloud accounts** (e.g. the readable OneDrive shadow). git-crypt is
   **retained on the git repository** so the bare repo + its S3/GitHub off-site copies stay
   ciphertext (defense-in-depth), but it is **not required** for the personal-cloud shadow.
   Still unchanged: **secret credential *values* never enter a bundle** (pointers only), and the
   **non-Scott tailnet-host boundary** in rule 5 stands. *(Supersedes the earlier "no plaintext
   sensitive leaves the LAN / off-LAN copies stay git-crypt-encrypted" rule, and the older
   "a `family` card is the only household-visible surface / raw sensitive never touches mini.")*
7. **One writable home per repo (Scott's call, 2026-12-29).** A repo whose users all run on the
   home network lives on vault (`/volume1/gitrepos`). A repo needed off the LAN, shared outside
   the household, or public lives on GitHub. Nobody commits to a second copy: a copy elsewhere is
   a one-way export or a read-only pull, and says so. Vault repos have no pull requests, so
   Scott's yes in chat is the approval before a default branch moves. Before creating a repo,
   adding a remote or deploying from a clone, read the infra bundle's `git-hosting-policy.md`,
   which holds the reasons, the change flow and the inventory.
