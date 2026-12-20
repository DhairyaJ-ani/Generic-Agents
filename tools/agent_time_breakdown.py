#!/usr/bin/env python3
"""
Breaks down active generation time (reasoning/text/tool) for a given
project_id and agent, from OpenCode's local sqlite DB.

Usage: python3 agent_time_breakdown.py <project_id> [agent_name]

To find project_id(s) for a directory first:
  SELECT id, time_created, time_active FROM project WHERE worktree = ?
(NOTE: a git repo gets a NEW project_id each time its HEAD commit
changes between sessions — always check for multiple rows per directory,
don't trust just one.)
"""
import sqlite3
import sys

DB_PATH = "/home/astraltrinity/.local/share/opencode/opencode.db"

def main():
    if len(sys.argv) < 2:
        print("Usage: agent_time_breakdown.py <project_id> [agent_name]")
        sys.exit(1)
    project_id = sys.argv[1]
    agent = sys.argv[2] if len(sys.argv) > 2 else "implementer"

    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    cur.execute('''
        SELECT sp.type, COUNT(*), SUM(sp.time_updated - sp.time_created)
        FROM session_part sp
        JOIN session_v2 sv ON sp.session_id = sv.id
        WHERE sv.project_id = ? AND sv.agent = ?
        GROUP BY sp.type
    ''', (project_id, agent))

    print(f"Active time by part type for agent='{agent}' (ms):")
    total_active = 0
    for ptype, count, duration_ms in cur.fetchall():
        duration_ms = duration_ms or 0
        total_active += duration_ms
        print(f"  {ptype}: {count} parts, {duration_ms/60000:.1f}min")
    print(f"  TOTAL ACTIVE: {total_active/60000:.1f}min")
    print()

    cur.execute('''
        SELECT sv.id, MIN(sp.time_created), MAX(sp.time_updated)
        FROM session_part sp
        JOIN session_v2 sv ON sp.session_id = sv.id
        WHERE sv.project_id = ? AND sv.agent = ?
        GROUP BY sv.id
    ''', (project_id, agent))

    print("Per-session span (note: overlapping sessions, e.g. crashed +")
    print("resumed, will double-count real wall-clock time):")
    for sid, start, end in cur.fetchall():
        span_ms = end - start
        print(f"  {sid[:20]}: span={span_ms/60000:.1f}min")

if __name__ == "__main__":
    main()
