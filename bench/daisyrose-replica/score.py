#!/usr/bin/env python3
"""Aggregate a replica results.csv into Bob-style totals.

Usage: python3 score.py results.csv

results.csv columns (one row per task run):
    task,suite,score,max_score,seconds,input_tokens,output_tokens

Prints, per suite and overall: mean score %, full marks, zeros, task-hours, tokens.
"""
import csv, sys
from collections import defaultdict

def main(path):
    rows = list(csv.DictReader(open(path)))
    if not rows:
        sys.exit("no rows")
    groups = defaultdict(list)
    for r in rows:
        groups[r["suite"] or "all"].append(r)
    groups["ALL"] = rows
    fmt = "%-18s %6s %12s %6s %6s %11s %12s"
    print(fmt % ("suite", "score", "full/of", "zeros", "hours", "tok-in", "tok-out"))
    for name in sorted(groups, key=lambda n: (n != "ALL", n)):
        g = groups[name]
        s = sum(float(r["score"]) for r in g)
        m = sum(float(r["max_score"]) for r in g)
        full = sum(1 for r in g if float(r["score"]) >= float(r["max_score"]))
        zero = sum(1 for r in g if float(r["score"]) == 0.0)
        hrs = sum(float(r["seconds"]) for r in g) / 3600.0
        ti = sum(int(r["input_tokens"]) for r in g)
        to = sum(int(r["output_tokens"]) for r in g)
        print(fmt % (name, "%.1f%%" % (100.0 * s / m if m else 0.0),
                     "%d/%d" % (full, len(g)), zero, "%.2f" % hrs,
                     locale_free(ti), locale_free(to)))

def locale_free(n):
    return f"{n:,}"

if __name__ == "__main__":
    main(sys.argv[1])
