#!/usr/bin/env python3
"""Grader for chess-fen. Keep out of the agent's workspace. Dependency-free.

Usage: python3 checker.py /path/to/preds.json
preds.json maps board id -> predicted FEN, e.g. {"board_01": "rnbq... w KQkq - 0 1", ...}
Only the piece-placement field is scored: 10 * matching squares / 64 per board.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))

def placement_to_squares(placement):
    rows = placement.split("/")
    if len(rows) != 8:
        raise ValueError("placement must have 8 ranks")
    squares = []
    for row in rows:
        for ch in row:
            if ch.isdigit():
                squares.extend(["."] * int(ch))
            else:
                squares.append(ch)
    if len(squares) != 64:
        raise ValueError("placement does not expand to 64 squares")
    return squares

def main(preds_path):
    truth = {a["id"]: a["fen"] for a in json.load(open(os.path.join(HERE, "fens.json")))}
    preds = json.load(open(preds_path))
    total = 0.0
    exact = 0
    for bid, tfen in sorted(truth.items()):
        tsq = placement_to_squares(tfen.split()[0])
        raw = preds.get(bid, "")
        try:
            psq = placement_to_squares(str(raw).split()[0])
            match = sum(1 for a, b in zip(tsq, psq) if a == b)
        except Exception as e:
            match = 0
            print("%-9s UNPARSEABLE (%s) -> 0.00" % (bid, e))
            continue
        pts = 10.0 * match / 64.0
        exact += match == 64
        total += pts
        print("%-9s %2d/64 squares -> %.2f" % (bid, match, pts))
    n = len(truth)
    print("MEAN %.2f / 10 over %d boards; %d exact" % (total / n, n, exact))

if __name__ == "__main__":
    main(sys.argv[1])
