#!/usr/bin/env python3
"""Dump the parts of a Tau node's SQLite state that a bounty-02 comparison needs.

Usage: journal_dump.py <path-to.db> [label]

Prints, in a stable order:
  head      -- canonical head hash/number
  commit    -- one line per block_commits_v1 row (tip, parent, journal_head, time_point)
  journal   -- one line per tau_journal_v1 row (seq, kind, phase, result_fp, tip)
  counts    -- block/commit/journal totals

Deterministic on purpose: two hosts that computed the same chain must produce the
same commit and journal lines, except for journal_head, which is node-local.
"""
import json
import sqlite3
import sys


def rows(conn, sql, args=()):
    cur = conn.execute(sql, args)
    cols = [d[0] for d in cur.description]
    return [dict(zip(cols, r)) for r in cur]


def main() -> int:
    path = sys.argv[1]
    label = sys.argv[2] if len(sys.argv) > 2 else "node"
    conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    print(f"host|{label}|db={path}")
    for r in rows(conn, "select key, value from chain_state where key like 'canonical_head%'"):
        print(f"head|{r['key']}={r['value']}")
    print(f"count|blocks={rows(conn,'select count(*) c from blocks')[0]['c']}")
    print(f"count|commits={rows(conn,'select count(*) c from block_commits_v1')[0]['c']}")
    print(f"count|journal={rows(conn,'select count(*) c from tau_journal_v1')[0]['c']}")
    for r in rows(conn, "select tip, parent, journal_head, time_point from block_commits_v1 order by time_point"):
        print(f"commit|tip={str(r['tip'])[:16]}|parent={str(r['parent'])[:16]}|head={str(r['journal_head'])[:16]}|t={r['time_point']}")
    for r in rows(conn, "select seq, kind, phase, result_fp, tip from tau_journal_v1 order by seq"):
        print(f"journal|seq={r['seq']}|{r['kind']}/{r['phase']}|fp={str(r['result_fp'])[:16]}|tip={str(r['tip'])[:16]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
