#!/usr/bin/env bash
# test-conformance.sh — tests for bin/conformance.sh
#
# The probe answers "is anything overdue?" deterministically and cheaply, so that deciding
# whether to run /mine-sessions never costs an LLM pass. It reports; it does not gate.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROBE="$SCRIPT_DIR/../bin/conformance.sh"

PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; [ $# -gt 1 ] && printf '       %s\n' "$2"; return 0; }
check_rc()  { [ "$2" = "$3" ] && ok "$1" || bad "$1" "expected exit $3, got $2"; }
has()    { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1" "expected to mention '$3' in: $2" ;; esac; }
hasnt()  { case "$2" in *"$3"*) bad "$1" "should not mention '$3': $2" ;; *) ok "$1" ;; esac; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/test-conformance.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT

reset() { rm -rf "$WORK"/p; mkdir -p "$WORK"/p/session-logs "$WORK"/p/logs "$WORK"/p/memory; log_header > "$WORK"/p/logs/rule-conflict-log.md; }
log_header() { printf '# Runtime Conflict Log\n\n---\n\n(New entries appended below this separator.)\n'; }

session() { printf -- '---\ntool: claude-code\n---\n# Session Log: %s\n' "$1" > "$WORK/p/session-logs/session-$1.md"; }
mined()   { printf '# Mine report\n' > "$WORK/p/session-logs/mine-report-$1.md"; }
conflict() { # $1 id, $2 decision (blank = pending)
  printf '\n**%s — 2026-08-19 ~10:00 EDT — Scott**\n\n**Kind:** rule\n\n**Decision:** %s\n' "$1" "$2" \
    >> "$WORK/p/logs/rule-conflict-log.md"; }

run() { "$PROBE" --project "$WORK/p" --home "$WORK/p" 2>&1; }
rc()  { "$PROBE" --project "$WORK/p" --home "$WORK/p" >/dev/null 2>&1; echo $?; }

echo "test-conformance.sh"
if [ ! -x "$PROBE" ]; then
  echo "  FAIL bin/conformance.sh is missing or not executable — assertions would pass vacuously"
  echo; echo "0 passed, 1 failed"; exit 1
fi

# --- it reports, it never gates ------------------------------------------
reset; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do session "$i"; done; conflict RC001 ''
check_rc "always exits 0 — advisory, never a gate" "$(rc)" 0

# --- mining staleness ----------------------------------------------------
reset
hasnt "quiet when there is nothing to mine" "$(run)" "mine-sessions"

reset; for i in 1 2 3; do session "$i"; done
has "flags sessions that have never been mined" "$(run)" "never"

reset; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do session "$i"; done; sleep 0.01; mined 2026-08-19
hasnt "quiet right after a mine report" "$(run)" "/mine-sessions now"

reset; mined 2026-07-01; sleep 0.01; for i in $(seq 1 12); do session "$i"; done
out="$(run)"
has "flags when many sessions have accrued since the last mine" "$out" "12"
has "names the command to run" "$out" "/mine-sessions"

# handoff and mine-report files are not sessions
reset; mined 2026-07-01; sleep 0.01
printf 'x\n' > "$WORK/p/session-logs/handoff-2026-08-19.md"; mined 2026-08-19
hasnt "handoff and mine-report files are not counted as sessions" "$(run)" "1 session"

# --- unresolved conflicts ------------------------------------------------
reset; conflict RC001 '2026-08-19 — chose (a).'
hasnt "quiet when every conflict is decided" "$(run)" "awaiting"

reset; conflict RC001 '2026-08-19 — chose (a).'; conflict RC002 ''
out="$(run)"
has "flags a conflict still awaiting a decision" "$out" "awaiting"
has "names the pending id" "$out" "RC002"
hasnt "does not name a decided conflict" "$out" "RC001 "

# --- memory decay ---------------------------------------------------------
# Memory that only accretes becomes memory that lies. A fact's age is when its line was last
# written, read from git blame, so lines carry no dates. A review that finds a fact still true
# is recorded by a commit trailer, `Memory-reviewed: <path>`, which needs no change to the file.
# A file outside git (the gitignored segments under memory/local/) falls back to its mtime.
mem() { printf '# Memory\n\n%s\n' "$1" > "$WORK/p/memory/MEMORY.md"; }
today="$(date +%Y-%m-%d)"
old="$(date -d '400 days ago' +%Y-%m-%d 2>/dev/null || date -v-400d +%Y-%m-%d)"
# Git in the fixture only: no global hooks, no signing, a fixed identity.
G() { git -C "$WORK/p" -c core.hooksPath=/dev/null -c commit.gpgsign=false \
        -c user.name=test -c user.email=test@example.invalid "$@" >/dev/null 2>&1; }
commit_at() { # $1 date (YYYY-MM-DD), $2 message
  GIT_AUTHOR_DATE="$1T12:00:00" GIT_COMMITTER_DATE="$1T12:00:00" G commit -q --allow-empty -m "$2"; }
track() { G init -q; G add -A; commit_at "$1" "memory as of $1"; }  # $1 date

reset
hasnt "quiet when there is no memory file" "$(run)" "memory"

reset; mem "- A fresh fact"; track "$today"
hasnt "quiet when every line was written recently" "$(run)" "memory fact"

reset; mem "- A stale fact"; track "$old"
out="$(run)"
has "flags a line unchanged past the staleness window" "$out" "1 memory fact(s) unchanged since $old"
has "names the trailer that records a review" "$out" "Memory-reviewed: memory/MEMORY.md"

reset; mem "- A stale fact
- Another stale one"; track "$old"
printf -- '- A new fact\n' >> "$WORK/p/memory/MEMORY.md"; G add -A; commit_at "$today" "add a fact"
has "counts only the lines not changed recently" "$(run)" "2 memory fact(s)"

reset; mem "- A stale fact"; track "$old"; mem "- A stale fact, reworded and not yet committed"
hasnt "an uncommitted edit counts as fresh" "$(run)" "memory fact"

reset; mem "- A stale fact"; track "$old"
commit_at "$today" "chore(memory): review

Memory-reviewed: memory/MEMORY.md"
hasnt "a recent review trailer clears the file" "$(run)" "memory fact"

reset; mem "- A stale fact"; track "$old"
commit_at "$today" "chore(memory): review

Memory-reviewed: memory/local/MEMORY.md"
has "a review of another file does not clear this one" "$(run)" "memory fact"

# Dates are not part of the format. One left in a line is text.
reset; mem "- A fact carrying an old date [2020-01-01]"; track "$today"
hasnt "a date written into a line is ignored" "$(run)" "memory fact"
reset; mem "- A fact with no date"; track "$today"
hasnt "an undated line is not a finding" "$(run)" "undated"

# Outside git, every line takes the file's mtime.
reset; mem "- A fact in a file outside git"; touch -t 202001010000 "$WORK/p/memory/MEMORY.md"
has "outside git, an old file's facts are flagged by mtime" "$(run)" "1 memory fact(s) unchanged since 2020-01-01"
reset; mem "- A fact in a file outside git"
hasnt "outside git, a file written recently is quiet" "$(run)" "memory fact"
reset; mem "- A fresh fact"; printf 'memory/local/\n' > "$WORK/p/.gitignore"; track "$today"
mkdir -p "$WORK/p/memory/local"; printf '# Memory\n\n- A private fact\n' > "$WORK/p/memory/local/MEMORY.md"
touch -t 202001010000 "$WORK/p/memory/local/MEMORY.md"
has "a gitignored segment falls back to its mtime" "$(run)" "unchanged since 2020-01-01 in \`memory/local/MEMORY.md\`"

# Retired facts are struck through on purpose and must not be re-flagged forever.
reset; mem "## Retired

- ~~A retired fact~~: no longer true"; track "$old"
hasnt "does not flag facts under Retired" "$(run)" "memory fact"

# --- portability: BSD find and stat (macOS) ------------------------------
# macOS find has no -printf and macOS stat has no -c. Until 2026-11-15 the probe used both, so
# on a Mac it exited 1 with no output whenever a mine report existed. These shims refuse the
# GNU-only flags on any platform, so CI on Linux catches a regression too.
BSDBIN="$WORK/bsdbin"; mkdir -p "$BSDBIN"
REALFIND="$(command -v find)"; REALSTAT="$(command -v stat)"
cat > "$BSDBIN/find" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do [ "\$a" = "-printf" ] && { echo "find: -printf: unknown primary or operator" >&2; exit 1; }; done
exec "$REALFIND" "\$@"
EOF
cat > "$BSDBIN/stat" <<EOF
#!/usr/bin/env bash
[ "\$1" = "-c" ] && { echo "stat: illegal option -- c" >&2; exit 1; }
if [ "\$1" = "-f" ] && [ "\$2" = "%m" ]; then
  "$REALSTAT" -c %Y "\$3" 2>/dev/null || "$REALSTAT" -f %m "\$3"; exit
fi
exec "$REALSTAT" "\$@"
EOF
chmod +x "$BSDBIN/find" "$BSDBIN/stat"
bsd_run() { PATH="$BSDBIN:$PATH" "$PROBE" --project "$WORK/p" --home "$WORK/p" 2>&1; }
bsd_rc()  { PATH="$BSDBIN:$PATH" "$PROBE" --project "$WORK/p" --home "$WORK/p" >/dev/null 2>&1; echo $?; }

reset; mined 2026-07-01; sleep 0.01; for i in $(seq 1 12); do session "$i"; done
check_rc "with BSD find and stat, still exits 0" "$(bsd_rc)" 0
has "with BSD find and stat, still counts sessions since the last mine" "$(bsd_run)" "12"

reset; for i in 1 2 3; do session "$i"; done; sleep 0.01; mined 2026-11-15
hasnt "with BSD find and stat, quiet right after a mine report" "$(bsd_run)" "/mine-sessions now"

# --- built-in memory decay -----------------------------------------------
# Claude Code's own memory lives in <root>/<key>/memory/, where the key is the project path
# with every non-alphanumeric replaced by "-". The store is not in git, so a file's mtime is
# its age; nothing rewrites mtime wholesale the way a checkout does. Files carry no dates.
reset
# Derive the key from the normalised path, as the probe and Claude Code do: macOS $TMPDIR ends
# in "/", so "$WORK/p" can hold "//", which would give a different key.
KEY="$(cd "$WORK/p" && pwd | sed 's/[^A-Za-z0-9]/-/g')"
MEM="$WORK/auto/$KEY/memory"; mkdir -p "$MEM"
mem() { # $1 file, $2 type (default project; "none" omits it), $3 extra frontmatter line
  { printf -- '---\nname: %s\ndescription: x\nmetadata:\n' "$1"
    [ "${2:-project}" = none ] || printf '  type: %s\n' "${2:-project}"
    [ -n "${3:-}" ] && printf '  %s\n' "$3"
    printf -- '---\n\nA fact.\n'; } > "$MEM/$1.md"
}
aged() { touch -t 202001010000 "$MEM/$1.md"; }
arun() { CLAUDE_MEMORY_ROOT="$WORK/auto" "$PROBE" --project "$WORK/p" --home "$WORK/p" 2>&1; }

mem fresh
hasnt "built-in memory written today is not flagged" "$(arun)" "built-in memory"
mem old; aged old
has "a built-in memory file unchanged for long is flagged" "$(arun)" "1 built-in memory file(s) unchanged since 2020-01-01"
hasnt "the finding asks for no date" "$(arun)" "verified"
touch "$MEM/old.md"
hasnt "touching a file after re-checking it clears it" "$(arun)" "built-in memory"
rm -f "$MEM/old.md"

# A verified: date left in the frontmatter is text. The mtime decides, in both directions.
mem claims-old project "verified: 2020-01-02"
hasnt "an old verified: date on a recent file is ignored" "$(arun)" "built-in memory"
rm -f "$MEM/claims-old.md"
mem claims-new project "verified: $(date +%Y-%m-%d)"; aged claims-new
has "a recent verified: date on an old file is ignored" "$(arun)" "1 built-in memory file(s)"
rm -f "$MEM/claims-new.md"

printf -- '- [x](x.md) — index\n' > "$MEM/MEMORY.md"; touch -t 202001010000 "$MEM/MEMORY.md"
hasnt "the MEMORY.md index is not a fact" "$(arun)" "built-in memory"

# Feedback and user memories hold Scott's corrections and preferences. Age does not make them
# false, and a model told to verify-or-delete what it cannot verify deletes it. On Studio, 13 of
# the 18 Contoso files this check first flagged were feedback.
mem corr feedback; aged corr
hasnt "an old feedback memory is not flagged" "$(arun)" "built-in memory"
mem pref user; aged pref
hasnt "an old user memory is not flagged" "$(arun)" "built-in memory"
mem ref reference; aged ref
has "an old reference memory is flagged" "$(arun)" "1 built-in memory file(s)"
mem untyped none; aged untyped
has "an old memory with no type is flagged" "$(arun)" "2 built-in memory file(s)"
hasnt "the finding never suggests deleting a memory" "$(arun)" "delete"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
