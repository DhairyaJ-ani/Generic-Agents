#!/usr/bin/env bash
# session_timeline.sh — reconstructs where a dispatch's time actually went,
# by cross-referencing git commit timestamps, Ollama's journal (real
# generation vs idle), and opencode's own tool-reliability stats.
#
# Usage: session_timeline.sh [project-dir] [since-time]
#   project-dir   defaults to current directory (must be a git repo)
#   since-time    journalctl --since value, e.g. "14:00" or "2026-12-19 20:00"
#                 defaults to "today"

set -u

PROJECT_DIR="${1:-.}"
SINCE="${2:-today}"
# NOTE: journalctl does NOT reliably parse loose phrases like "yesterday 12:00".
# Use one of: "today", "yesterday", or an explicit "YYYY-MM-DD HH:MM:SS".

if [ ! -d "$PROJECT_DIR/.git" ]; then
  echo "ERROR: $PROJECT_DIR is not a git repo (no .git found)." >&2
  exit 1
fi

cd "$PROJECT_DIR" || exit 1

echo "=========================================="
echo " SESSION TIMELINE — $(basename "$(pwd)")"
echo " since: $SINCE"
echo "=========================================="
echo

echo "---- 1. COMMIT TIMELINE (ground truth: when real work landed) ----"
echo
git log --pretty=format:'%h  %ad  %s' --date=format:'%Y-%m-%d %H:%M:%S' --reverse | \
  awk '
    {
      line = $0
      # extract date+time (fields 2,3 after hash) for gap calc
      cmd = "date -d \"" $2 " " $3 "\" +%s"
      cmd | getline ts
      close(cmd)
      if (prev_ts != "") {
        gap = ts - prev_ts
        mins = int(gap/60)
        secs = gap%60
        printf "  [gap: %dm%02ds]\n", mins, secs
      }
      print "  " line
      prev_ts = ts
    }
  '
echo

echo "---- 2. OLLAMA ACTIVITY (real generation vs idle, from journal) ----"
echo "(only meaningful if Ollama runs as a systemd service on this machine)"
echo
if command -v journalctl >/dev/null 2>&1; then
  journalctl -u ollama --since "$SINCE" --no-pager 2>/dev/null | \
    grep -E "slot.*release|slot.*launch|srv.*load_model|srv.*update_slots" | \
    tail -100 | \
    awk '{print "  " $0}'
  echo
  echo "  Tip: large time gaps between 'release' and the next 'launch' lines"
  echo "  are periods the model was NOT generating — likely waiting on a"
  echo "  permission prompt, a stuck shell command, or your next instruction."
else
  echo "  journalctl not available — skipping."
fi
echo

echo "---- 3. TOOL RELIABILITY (opencode's own stats) ----"
echo
if command -v opencode >/dev/null 2>&1; then
  opencode stats --project . --tools 2>/dev/null
  echo
  echo "  High error rates here (especially on 'shell') mean real time was"
  echo "  lost to failed permission/tool calls, not model 'thinking' time."
else
  echo "  opencode CLI not found on PATH — skipping."
fi
echo

echo "---- 4. MODEL TOKEN/STEP BREAKDOWN ----"
echo
if command -v opencode >/dev/null 2>&1; then
  opencode stats --project . --models 2>/dev/null
fi
echo

echo "=========================================="
echo " HOW TO READ THIS:"
echo " - Big gaps in section 1 with NO matching Ollama activity in section 2"
echo "   = genuinely idle time (waiting on you, a stuck permission prompt,"
echo "     a stuck shell command, or an interrupted/queued session)."
echo " - Big gaps in section 1 WITH matching Ollama activity in section 2"
echo "   = the model was actually generating/reasoning the whole time —"
echo "     that's real compute cost, not a bug to fix."
echo " - High failure counts in section 3 are a concrete, fixable lever —"
echo "   check what's failing and whether a permission rule needs fixing."
echo "=========================================="
