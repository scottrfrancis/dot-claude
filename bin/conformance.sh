#!/usr/bin/env bash
# conformance.sh — is anything overdue?
#
# Running /mine-sessions costs an LLM pass over every session log. Knowing whether it is
# worth running costs a few stat calls. This is the second thing: a deterministic probe
# whose output is surfaced at session start, when there is attention and intent to act on
# it, rather than at session end when the goal is to leave.
#
# Per guidelines/ai-cron-tool-delegation.md: when a decision turns on a number, compute the
# number here rather than asking a model to estimate it.
#
# Advisory. Always exits 0 — "you have not mined in a while" is not an error. The real
# gates are bin/doctrine.sh check and bin/check-conflict-log.sh.
#
#   conformance.sh [--project DIR] [--quiet]
#
#   MINE_STALE_SESSIONS   sessions since last mine before flagging   (default 10)
#   MINE_STALE_DAYS       days since last mine before flagging       (default 30)
#   MEMORY_STALE_DAYS     days a memory line or file may go unchanged (default 180)
set -euo pipefail

PROJECT="$PWD"
HOME_DIR=""
QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    --project) PROJECT="$2"; shift 2 ;;
    --home)    HOME_DIR="$2"; shift 2 ;;
    --quiet)   QUIET=1; shift ;;
    -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf 'conformance.sh: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

STALE_SESSIONS="${MINE_STALE_SESSIONS:-10}"
STALE_DAYS="${MINE_STALE_DAYS:-30}"
MEMORY_DAYS="${MEMORY_STALE_DAYS:-180}"

# YYYY-MM-DD for an epoch. BSD date takes -r, GNU date takes -d @; try both.
epoch_date() {
  date -r "$1" +%Y-%m-%d 2>/dev/null || date -d "@$1" +%Y-%m-%d 2>/dev/null || echo unknown
}

# A file's modification time in epoch seconds. GNU stat takes -c %Y, BSD stat takes -f %m.
mtime() {
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0
}

# Session records live in the shared cross-tool location first, then legacy paths.
LOGDIR=""
for d in "$PROJECT/session-logs" "$PROJECT/.claude/session-logs" "$PROJECT/.factory/logs"; do
  [ -d "$d" ] && { LOGDIR="$d"; break; }
done

findings=()

# --- mining staleness ----------------------------------------------------
if [ -n "$LOGDIR" ]; then
  # A session log is neither a handoff nor a previous mine report.
  mapfile -t sessions < <(find "$LOGDIR" -maxdepth 1 -type f -name '*.md' \
    ! -name 'handoff-*' ! -name 'mine-report-*' 2>/dev/null | sort)

  # Newest mine report by modification time. Plain bash: `find -printf` is GNU-only, and on
  # macOS it made this whole probe exit 1 with no output (fixed 2026-11-15).
  latest_mine=""
  for f in "$LOGDIR"/mine-report-*.md; do
    [ -f "$f" ] || continue
    if [ -z "$latest_mine" ] || [ "$f" -nt "$latest_mine" ]; then latest_mine="$f"; fi
  done

  if [ "${#sessions[@]}" -gt 0 ]; then
    if [ -z "$latest_mine" ]; then
      findings+=("${#sessions[@]} session log(s) and no mine report — never mined. Run \`/mine-sessions save\`.")
    else
      unmined=0
      for s in "${sessions[@]}"; do [ "$s" -nt "$latest_mine" ] && unmined=$((unmined+1)); done
      age_days=$(( ( $(date +%s) - $(mtime "$latest_mine") ) / 86400 ))
      if [ "$unmined" -ge "$STALE_SESSIONS" ]; then
        findings+=("$unmined session(s) since the last mine report — run \`/mine-sessions now\`.")
      elif [ "$age_days" -ge "$STALE_DAYS" ]; then
        findings+=("last mine report is ${age_days}d old — run \`/mine-sessions now\`.")
      fi
    fi
  fi
fi

# --- conflicts awaiting a decision ---------------------------------------
# A blank Decision means work stopped for an answer that never came. That is the sharpest
# signal here: something is not merely stale, it is blocked.
CONFLICT_LOG="$PROJECT/logs/rule-conflict-log.md"
[ -f "$CONFLICT_LOG" ] || CONFLICT_LOG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/logs/rule-conflict-log.md"
if [ -f "$CONFLICT_LOG" ]; then
  pending="$(awk '
    /^```/ { fenced = !fenced; next }
    fenced { next }
    /^\*\*RC[0-9]{3} —/ { id = substr($0, 3, 5) }
    /^\*\*Decision:\*\*/ {
      rest = $0; sub(/^\*\*Decision:\*\*[[:space:]]*/, "", rest)
      if (id != "" && rest == "") print id
      id = ""
    }' "$CONFLICT_LOG" | paste -sd' ' -)"
  if [ -n "$pending" ]; then
    findings+=("conflict(s) awaiting a decision: $pending — see \`logs/rule-conflict-log.md\`.")
  fi
fi

# --- memory decay --------------------------------------------------------
# A fact that only accretes becomes a fact that lies, and a confidently wrong one is worse
# than a missing one because it gets acted on. A fact's age is when its line was last
# written, which git blame already knows, so lines carry no dates. A review that finds the
# facts still true is a commit carrying the trailer `Memory-reviewed: <path>`, which needs no
# edit to the file. A file git does not track, such as a gitignored segment, ages by mtime.

# "line-number epoch" for each line: git blame's author-time when the file is tracked (an
# uncommitted edit counts as written now), otherwise the file's mtime for every line.
line_ages() {
  local dir base
  dir="$(dirname "$1")"; base="$(basename "$1")"
  if git -C "$dir" ls-files --error-unmatch -- "$base" >/dev/null 2>&1; then
    git -C "$dir" blame --line-porcelain -- "$base" 2>/dev/null | awk '
      /^[0-9a-f]+ [0-9]+ [0-9]+/ && length($1) >= 40 { n = $3 }
      /^author-time / { print n, $2 }'
  else
    awk -v t="$(mtime "$1")" '{ print NR, t }' "$1"
  fi
}

# Epoch of the newest commit whose Memory-reviewed trailer names this path, or 0. Reads the
# whole log rather than stopping at the first match: an early exit would SIGPIPE git, and
# pipefail would turn that into a failed probe.
reviewed_at() { # $1 a directory in the repo, $2 the file's path from the repo root
  { git -C "$1" log --format='%at%x09%(trailers:key=Memory-reviewed,valueonly,separator=%x09)' \
      2>/dev/null || true; } |
    awk -F'\t' -v p="$2" '
      !found { for (i = 2; i <= NF; i++) if ($i == p) { print $1; found = 1; break } }
      END { if (!found) print 0 }'
}

SCOPE_BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/memory-scope.sh"
scope_args=(--project "$PROJECT")
[ -n "$HOME_DIR" ] && scope_args+=(--home "$HOME_DIR")
mapfile -t MEMORIES < <([ -x "$SCOPE_BIN" ] && "$SCOPE_BIN" "${scope_args[@]}" 2>/dev/null || true)

for MEMORY in "${MEMORIES[@]}"; do
  dir="$(dirname "$MEMORY")"
  if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    rel="$(git -C "$dir" rev-parse --show-prefix)$(basename "$MEMORY")"
    reviewed="$(reviewed_at "$dir" "$rel")"
  else
    rel="$(basename "$dir")/$(basename "$MEMORY")"; reviewed=0
  fi
  # A fact is a list item outside code fences and outside a Retired section.
  read -r stale oldest < <(line_ages "$MEMORY" | awk -v now="$(date +%s)" \
      -v days="$MEMORY_DAYS" -v rev="$reviewed" -v mem="$MEMORY" '
    FILENAME == mem {
      if ($0 ~ /^```/) { fenced = !fenced; next }
      if (fenced) next
      if ($0 ~ /^## /) retired = ($0 ~ /[Rr]etired/)
      if (!retired && $0 ~ /^- /) fact[FNR] = 1
      next
    }
    ($1 in fact) {
      t = ($2 > rev) ? $2 : rev
      if (int((now - t) / 86400) >= days) { stale++; if (oldest == "" || t < oldest) oldest = t }
    }
    END { print stale + 0, (oldest == "" ? 0 : oldest) }' "$MEMORY" -)

  if [ "$stale" -gt 0 ]; then
    findings+=("$stale memory fact(s) unchanged since $(epoch_date "$oldest") in \`$rel\`: re-verify each and retire what is false. A commit with the trailer \`Memory-reviewed: $rel\` records the review.")
  fi
done

# --- built-in memory decay -------------------------------------------------
# Claude Code's own per-project memory: <root>/<key>/memory/*.md, one fact per file, where the
# key is the project path with every non-alphanumeric replaced by "-". Only project, reference
# and untyped memories are checked; feedback and user memories do not decay. The store is not
# in git, so a file's mtime is its age: nothing rewrites mtime wholesale the way a checkout
# does. Files carry no dates, and a `verified:` field left in one is ignored.
AUTO_ROOT="${CLAUDE_MEMORY_ROOT:-$HOME/.claude/projects}"
AUTO_KEY="$(cd "$PROJECT" 2>/dev/null && pwd || printf '%s' "$PROJECT")"
AUTO_DIR="$AUTO_ROOT/$(printf '%s' "$AUTO_KEY" | sed 's/[^A-Za-z0-9]/-/g')/memory"
if [ -d "$AUTO_DIR" ]; then
  now="$(date +%s)"; stale=0; oldest=""
  for f in "$AUTO_DIR"/*.md; do
    [ -f "$f" ] || continue
    [ "$(basename "$f")" = MEMORY.md ] && continue
    # Feedback and user memories are Scott's corrections and preferences. Age does not make
    # them false, and nothing in the code can re-verify them, so only facts about the world
    # (project, reference, or untyped) decay.
    t="$(awk 'NR==1 && $0!="---" {exit} NR>1 && $0=="---" {exit}
              /^[[:space:]]*type:/ {sub(/^[[:space:]]*type:[[:space:]]*/, ""); gsub(/["'\'']/, ""); print; exit}' "$f")"
    case "$t" in feedback|user) continue ;; esac
    e="$(mtime "$f")"
    if [ $(( (now - e) / 86400 )) -ge "$MEMORY_DAYS" ]; then
      stale=$((stale + 1))
      if [ -z "$oldest" ] || [ "$e" -lt "$oldest" ]; then oldest="$e"; fi
    fi
  done
  if [ "$stale" -gt 0 ]; then
    findings+=("$stale built-in memory file(s) unchanged since $(epoch_date "$oldest") in \`$AUTO_DIR\`: re-check each against the code or the knowledge base, and touch the ones that still hold.")
  fi
fi

# --- output --------------------------------------------------------------
if [ "${#findings[@]}" -eq 0 ]; then
  [ "$QUIET" -eq 1 ] || printf 'conformance: nothing overdue\n'
  exit 0
fi

printf 'conformance — %d item(s) overdue:\n' "${#findings[@]}"
for f in "${findings[@]}"; do printf '  · %s\n' "$f"; done
exit 0
