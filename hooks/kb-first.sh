#!/usr/bin/env bash
# kb-first.sh — PreToolUse guard: look in the knowledge base before changing homelab infrastructure.
#
# On a homelab host (one whose host.md imports doctrine/homelab.md), a Bash command that stops,
# disables, removes, restarts or reconfigures a service, and an Edit or Write to system config,
# is refused with exit 2 until the session has looked something up in the knowledge base: a
# kb-mcp tool call, or a Read, Grep or Bash command on an okf-knowledge checkout. The agent then
# looks, and its retry goes through. Doctrine: guidelines/central-ops-knowledge.md, rule 1.
#
# Why: on 2026-06-19 an agent stopped a live MCP stack on mini because its notes said the
# project had ended. The knowledge base said otherwise, and nobody had read it. Repeating
# "check the KB first" never stuck, so this makes it a mechanism (Scott's call, 2026-12-20).
#
#   KB_FIRST_HOOK=off   turn it off
#   KB_FIRST_HOOK=on    turn it on whatever host.md says (tests use this)
set -uo pipefail

INPUT="$(cat)"
TOOL="$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null)" || exit 0
[ -n "$TOOL" ] || exit 0

# --- scope: homelab hosts only -------------------------------------------
case "${KB_FIRST_HOOK:-}" in
  off) exit 0 ;;
  on)  ;;
  *)   grep -q 'doctrine/homelab\.md' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/host.md" 2>/dev/null || exit 0 ;;
esac

B='(^|[^[:alnum:]_.-])'   # left edge of a command word
E='([^[:alnum:]_-]|$)'    # right edge

# Heredoc bodies are usually commit messages or scripts for another program, so they are
# skipped. A heredoc fed to ssh or a shell is the script that will run, so it is kept.
strip_heredocs() {
  awk '
    skip { t = $0; if (tabs) sub(/^\t+/, "", t); if (t == delim) skip = 0; next }
    { print
      if (match($0, /<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/) &&
          $0 !~ /(^|[^A-Za-z0-9_])(ssh|bash|sh|zsh)([^A-Za-z0-9_]|$)/) {
        tok = substr($0, RSTART, RLENGTH); tabs = (tok ~ /^<<-/)
        sub(/^<<-?[ \t]*["\047]?/, "", tok); sub(/["\047]$/, "", tok)
        delim = tok; skip = 1
      } }'
}

# Commit and tag messages mention commands without running them.
strip_messages() {
  if command -v perl >/dev/null 2>&1; then
    perl -pe 's/\s(?:-m|--message)(?:=|\s+)(?:"(?:[^"\\]|\\.)*"|'"'"'[^'"'"']*'"'"'|"[^"]*$|'"'"'[^'"'"']*$|\S+)//g'
  else
    cat
  fi
}

# Prints what a line matched, or nothing.
match_line() {
  local l="$1"
  local svc="(stop|disable|mask|restart|try-restart|reload-or-restart|reload|kill)"
  if   [[ $l =~ ${B}systemctl([[:space:]]+-[^[:space:]]+)*[[:space:]]+${svc}${E} ]]; then echo "systemctl ${BASH_REMATCH[3]}"
  elif [[ $l =~ ${B}service[[:space:]]+[^[:space:]]+[[:space:]]+(stop|restart)${E} ]]; then echo "service ${BASH_REMATCH[2]}"
  elif [[ $l =~ ${B}(docker[[:space:]]+compose|docker-compose)([[:space:]]+[^[:space:];|&]+)*[[:space:]]+(down|stop|rm|kill|restart)${E} ]]; then echo "docker compose ${BASH_REMATCH[4]}"
  elif [[ $l =~ ${B}docker([[:space:]]+container)?[[:space:]]+(stop|rm|kill|restart)${E} ]]; then echo "docker ${BASH_REMATCH[3]}"
  elif [[ $l =~ ${B}launchctl[[:space:]]+(unload|bootout|disable|stop|remove|kill)${E} ]]; then echo "launchctl ${BASH_REMATCH[2]}"
  elif [[ $l =~ ${B}openclaw[[:space:]]+gateway[[:space:]]+(stop|restart|uninstall)${E} ]]; then echo "openclaw gateway ${BASH_REMATCH[2]}"
  elif [[ $l =~ ${B}(pkill|killall)${E} ]]; then echo "${BASH_REMATCH[2]}"
  elif [[ $l =~ ${B}tee([[:space:]]+-[^[:space:]]+)*[[:space:]]+[^[:space:]]*(/etc/|compose[^[:space:]]*\.ya?ml) ]]; then echo "a write to config with tee"
  elif [[ $l =~ \>\>?[[:space:]]*(/etc/|[^[:space:]]*compose[^[:space:]]*\.ya?ml) ]]; then echo "a redirect into config"
  elif [[ $l =~ ${B}sed[[:space:]]+(-[[:alpha:]]*i[[:alpha:]]*|--in-place)[^\;\|\&]*(/etc/|compose[^[:space:]]*\.ya?ml) ]]; then echo "sed -i on config"
  elif [[ $l =~ ${B}rm[[:space:]][^\;\|\&]*/etc/ ]]; then echo "rm under /etc"
  elif [[ $l =~ ${B}(cp|mv|install|ln)[[:space:]][^\;\|\&]*[[:space:]]/etc/[^[:space:]\;\|\&]*[[:space:]]*($|[\;\|\&]) ]]; then echo "${BASH_REMATCH[2]} into /etc"
  fi
}

matched=""
case "$TOOL" in
  Bash)
    CMD="$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)"
    [ -n "$CMD" ] || exit 0
    while IFS= read -r line; do
      matched="$(match_line "$line")"
      [ -n "$matched" ] && break
    done < <(printf '%s\n' "$CMD" | strip_heredocs | strip_messages)
    ;;
  Edit|Write|MultiEdit|NotebookEdit)
    P="$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null)"
    base="${P##*/}"
    if [[ $P == /etc/* || $P == */.config/systemd/* || $P == */Library/LaunchAgents/* || $P == */Library/LaunchDaemons/* ]] \
       || [[ $base =~ ^(docker-)?compose([.-][^/]*)?\.ya?ml$ ]]; then
      matched="an edit to $P"
    fi
    ;;
esac
[ -n "$matched" ] || exit 0

# --- proof: a knowledge-base lookup earlier in this session --------------
# Only tool calls count, and those appear only in the assistant's messages. A KB mentioned in
# a user message, a system reminder or this hook's refusal is not a lookup. Without a transcript there is nothing to
# check, and refusing forever would wedge the session, so the command goes through.
TP="$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$TP" ] && [ -r "$TP" ] || exit 0
looked="$(grep -F '"tool_use"' "$TP" 2>/dev/null | grep -E 'mcp__kb|okf-knowledge/' | jq -r '
  .message.content[]? | select(.type == "tool_use")
  | if (.name | startswith("mcp__kb")) then "kb"
    elif (.name == "Read" or .name == "Grep" or .name == "Glob" or .name == "Bash")
         and ((.input | tostring) | test("okf-knowledge/")) then "okf"
    else empty end' 2>/dev/null | head -n 1)"
[ -n "$looked" ] && exit 0

cat >&2 <<MSG
kb-first: this changes homelab infrastructure ($matched), and nothing in this session has looked in the knowledge base yet. Search the knowledge base for the service or host first, with the kb-mcp search tool or in the okf-knowledge checkout, and read what it is and why it runs. Then retry. Doctrine: guidelines/central-ops-knowledge.md, rule 1. KB_FIRST_HOOK=off turns this off.
MSG
exit 2
