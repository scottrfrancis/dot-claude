#!/usr/bin/env bash
# test-kb-first.sh — tests for hooks/kb-first.sh, the "check the knowledge base first" guard.
#
# On a homelab host, a command that stops, restarts, removes or reconfigures infrastructure is
# refused (exit 2) until the session has looked something up in the knowledge base. On
# 2026-06-19 an agent stopped a live MCP stack on mini because its notes said the project had
# ended; the knowledge base said otherwise, and nobody had read it. Repeating "check the KB
# first" never stuck, so this makes it a mechanism (Scott's call, 2026-12-20: block until
# checked; stop, disable, remove, restart and config edits; any KB lookup this session).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="$SCRIPT_DIR/../hooks/kb-first.sh"

PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; [ $# -gt 1 ] && printf '       %s\n' "$2"; return 0; }

echo "test-kb-first.sh"
if [ ! -f "$HOOK" ]; then
  echo "  FAIL hooks/kb-first.sh is missing"
  echo; echo "0 passed, 1 failed"; exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "  FAIL jq is required (the hook parses its input with it)"
  echo; echo "0 passed, 1 failed"; exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/kb-first.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT

# --- fixtures ------------------------------------------------------------
# Transcript lines in the shape Claude Code writes them: one JSON object per line, an
# assistant message whose content holds tool_use items.
tool_use() { # $1 tool name, $2 input as JSON
  jq -nc --arg n "$1" --argjson i "$2" \
    '{type:"assistant", message:{role:"assistant", content:[{type:"tool_use", id:"t1", name:$n, input:$i}]}}'
}
user_text() { jq -nc --arg t "$1" '{type:"user", message:{role:"user", content:$t}}'; }
tool_result() { jq -nc --arg t "$1" \
  '{type:"user", message:{role:"user", content:[{type:"tool_result", tool_use_id:"t1", content:$t}]}}'; }

EMPTY="$WORK/empty.jsonl";      : > "$EMPTY"
KB_SEARCH="$WORK/kb-search.jsonl"; tool_use mcp__kb__search '{"query":"mcp-calculator"}' > "$KB_SEARCH"
KB_READ="$WORK/kb-read.jsonl";  tool_use mcp__kb__read_file '{"path":"home-ops/systems/hosting.md"}' > "$KB_READ"
OKF_READ="$WORK/okf-read.jsonl"; tool_use Read '{"file_path":"/Volumes/workspace/okf-knowledge/infra/hosts.md"}' > "$OKF_READ"
OKF_GREP="$WORK/okf-grep.jsonl"; tool_use Bash '{"command":"grep -rn calculator ~/okf-knowledge/infra"}' > "$OKF_GREP"
# Text that only mentions the KB, in a user message, a system reminder or a hook's own refusal,
# is not a lookup.
MENTION="$WORK/mention.jsonl"
{ user_text "Consult the kb-mcp MCP (mcp__kb__search) or the okf-knowledge/ bundle before acting"
  tool_result "kb-first: search the knowledge base (mcp__kb__search) first, then retry"
  tool_use Bash '{"command":"ls okf-knowledge-notes.txt"}' ; } > "$MENTION"
# A lookup that sits deep in a long transcript still counts.
LONG="$WORK/long.jsonl"
{ for i in $(seq 1 300); do tool_use Bash "{\"command\":\"echo $i\"}"; done
  tool_use mcp__kb__search '{"query":"openclaw"}'
  for i in $(seq 1 300); do user_text "line $i"; done; } > "$LONG"

# A homelab host imports the homelab doctrine from host.md; a client laptop does not.
HOMELAB="$WORK/homelab";  mkdir -p "$HOMELAB"; printf '@~/.claude/doctrine/homelab.md\n' > "$HOMELAB/host.md"
CLIENT="$WORK/client";    mkdir -p "$CLIENT";  printf '# client laptop\n' > "$CLIENT/host.md"

bash_in() { jq -nc --arg c "$1" --arg t "$2" '{tool_name:"Bash", tool_input:{command:$c}, transcript_path:$t}'; }
file_in() { jq -nc --arg n "$1" --arg p "$2" --arg t "$3" '{tool_name:$n, tool_input:{file_path:$p}, transcript_path:$t}'; }

run() { # $1 input JSON, $2 config dir (default homelab); prints "rc=N|stderr"
  local err rc
  err="$(printf '%s' "$1" | env -u KB_FIRST_HOOK CLAUDE_CONFIG_DIR="${2:-$HOMELAB}" bash "$HOOK" 2>&1 >/dev/null)"; rc=$?
  printf 'rc=%s|%s' "$rc" "$err"
}
blocks() { local out; out="$(run "$2" "${3:-}")"; case "$out" in rc=2*) ok "$1" ;; *) bad "$1" "$out" ;; esac; }
allows() { local out; out="$(run "$2" "${3:-}")"; case "$out" in rc=0*) ok "$1" ;; *) bad "$1" "$out" ;; esac; }

# --- commands that act on infrastructure are refused without a KB lookup ---
blocks "blocks systemctl stop"                 "$(bash_in 'systemctl stop catalyst-mcp' "$EMPTY")"
blocks "blocks systemctl --user restart"       "$(bash_in 'systemctl --user restart openclaw-gateway' "$EMPTY")"
blocks "blocks systemctl disable under sudo"   "$(bash_in 'sudo systemctl disable --now librarian' "$EMPTY")"
blocks "blocks systemctl mask"                 "$(bash_in 'systemctl mask bf-prewarm.timer' "$EMPTY")"
blocks "blocks docker stop over ssh"           "$(bash_in "ssh mini 'docker stop mcp-calculator'" "$EMPTY")"
blocks "blocks docker rm -f"                   "$(bash_in 'docker rm -f mcp-nginx' "$EMPTY")"
blocks "blocks docker restart"                 "$(bash_in 'docker restart kb-mcp' "$EMPTY")"
blocks "blocks docker compose down"            "$(bash_in 'docker compose -f deploy.yml down' "$EMPTY")"
blocks "blocks docker-compose stop"            "$(bash_in 'docker-compose stop' "$EMPTY")"
blocks "blocks launchctl bootout"              "$(bash_in 'launchctl bootout gui/501/com.scott.time-push' "$EMPTY")"
blocks "blocks openclaw gateway restart"       "$(bash_in 'openclaw gateway restart' "$EMPTY")"
blocks "blocks pkill of a model server"        "$(bash_in "ssh dev-ai 'pkill -f vllm'" "$EMPTY")"
blocks "blocks a tee into /etc"                "$(bash_in 'echo 1.2.3.4 host | sudo tee -a /etc/hosts' "$EMPTY")"
blocks "blocks a redirect into /etc"           "$(bash_in 'echo x > /etc/nginx/conf.d/site.conf' "$EMPTY")"
blocks "blocks sed -i on a compose file"       "$(bash_in "sed -i 's/8080/8081/' docker-compose.yml" "$EMPTY")"
blocks "blocks a later line of a script"       "$(bash_in $'cd /srv/app\ndocker compose down' "$EMPTY")"
blocks "blocks a heredoc script fed to ssh"    "$(bash_in $'ssh mini bash -s <<\'EOF\'\nsystemctl stop catalyst-mcp\nEOF' "$EMPTY")"
blocks "blocks an Edit to /etc"                "$(file_in Edit /etc/nginx/nginx.conf "$EMPTY")"
blocks "blocks a Write to a compose file"      "$(file_in Write /srv/mcp/docker-compose.yaml "$EMPTY")"
blocks "blocks an Edit to a user systemd unit" "$(file_in Edit /home/scott/.config/systemd/user/mail-triage.timer "$EMPTY")"
blocks "blocks an Edit to a launchd agent"     "$(file_in MultiEdit /Users/scott/Library/LaunchAgents/com.scott.time-push.plist "$EMPTY")"

out="$(run "$(bash_in 'systemctl stop catalyst-mcp' "$EMPTY")")"
case "$out" in *"knowledge base"*) ok "the refusal tells the agent to check the knowledge base" ;;
  *) bad "the refusal tells the agent to check the knowledge base" "$out" ;; esac
case "$out" in *"systemctl stop"*) ok "the refusal names what it matched" ;;
  *) bad "the refusal names what it matched" "$out" ;; esac
out="$(run "$(bash_in 'docker compose -f deploy.yml down' "$EMPTY")")"
case "$out" in *"(docker compose down)"*) ok "the refusal names a compose verb" ;;
  *) bad "the refusal names a compose verb" "$out" ;; esac

# --- read-only and unrelated work passes ---------------------------------
allows "allows systemctl status"               "$(bash_in 'systemctl status catalyst-mcp' "$EMPTY")"
allows "allows systemctl list-timers"          "$(bash_in 'systemctl --user list-timers' "$EMPTY")"
allows "allows docker ps"                      "$(bash_in 'docker ps --format "{{.Names}}"' "$EMPTY")"
allows "allows docker compose logs"            "$(bash_in 'docker compose logs -f' "$EMPTY")"
allows "allows a read-only ssh"                "$(bash_in "ssh mini 'uptime'" "$EMPTY")"
allows "allows reading /etc"                   "$(bash_in 'cat /etc/hosts' "$EMPTY")"
allows "allows a commit message that mentions a stop" "$(bash_in 'git commit -m "docs: never systemctl stop on mini"' "$EMPTY")"
allows "allows a heredoc body that mentions a stop" "$(bash_in $'git commit -F - <<\'EOF\'\ndocs: say why systemctl stop needs the KB\nEOF' "$EMPTY")"
allows "allows an Edit to ordinary source"     "$(file_in Edit /Volumes/workspace/app/src/main.py "$EMPTY")"
allows "allows a Read of /etc"                 "$(file_in Read /etc/hosts "$EMPTY")"

# --- a KB lookup earlier in the session lets it through ------------------
allows "allows after an mcp__kb__search"       "$(bash_in 'systemctl stop catalyst-mcp' "$KB_SEARCH")"
allows "allows after an mcp__kb__read_file"    "$(bash_in "ssh mini 'docker restart kb-mcp'" "$KB_READ")"
allows "allows after reading an okf-knowledge file" "$(file_in Edit /etc/nginx/nginx.conf "$OKF_READ")"
allows "allows after grepping the okf-knowledge clone" "$(bash_in 'docker compose down' "$OKF_GREP")"
allows "allows when the lookup sits deep in a long transcript" "$(bash_in 'systemctl restart foo' "$LONG")"
blocks "mentions of the KB in messages or refusals are not a lookup" "$(bash_in 'systemctl stop catalyst-mcp' "$MENTION")"

# --- scope and escape hatches --------------------------------------------
allows "does nothing on a host without the homelab doctrine" "$(bash_in 'systemctl stop foo' "$EMPTY")" "$CLIENT"
out="$(printf '%s' "$(bash_in 'systemctl stop foo' "$EMPTY")" | KB_FIRST_HOOK=off CLAUDE_CONFIG_DIR="$HOMELAB" bash "$HOOK" >/dev/null 2>&1; echo $?)"
[ "$out" = 0 ] && ok "KB_FIRST_HOOK=off turns it off" || bad "KB_FIRST_HOOK=off turns it off" "rc=$out"
out="$(printf '%s' "$(bash_in 'systemctl stop foo' "$EMPTY")" | KB_FIRST_HOOK=on CLAUDE_CONFIG_DIR="$CLIENT" bash "$HOOK" >/dev/null 2>&1; echo $?)"
[ "$out" = 2 ] && ok "KB_FIRST_HOOK=on forces it on any host" || bad "KB_FIRST_HOOK=on forces it on any host" "rc=$out"
# Without a transcript there is no way to prove a lookup, and refusing forever would wedge
# the session, so the hook lets the command through.
allows "lets it through when the transcript is missing" "$(bash_in 'systemctl stop foo' "$WORK/nope.jsonl")"
allows "ignores input it cannot parse"         "not json"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
