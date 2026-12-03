#!/usr/bin/env python3
"""psim-blackbox-mini sealed simulator.

BLACK BOX: do not read this file. Run it only, per prompt.md.
"""
import argparse, base64, zlib, json, math, random, sys

_BLOB = b"eJyrVkpXslIwNNIz0VFQSilKBPEM9AxMzIHcotTiEjDXzAjIK8/MSwEp1bOoBQBVQAzl"

def _c():
    return json.loads(zlib.decompress(base64.b64decode(_BLOB)).decode())

def _simulate(mass, x0, y0, vx0, vy0, t_end, seed):
    c = _c()
    g, cd, e, wx = c["g"], c["drag"], c["rest"], c["wind"]
    dt = 0.001
    x, y, vx, vy = float(x0), float(y0), float(vx0), float(vy0)
    rng = random.Random(seed)
    rows = []
    t = 0.0
    nxt = 0.0
    while t < t_end - 1e-9:
        sp = math.hypot(vx, vy)
        ax = wx - (cd / mass) * sp * vx
        ay = -g - (cd / mass) * sp * vy
        vx += ax * dt
        vy += ay * dt
        x += vx * dt
        y += vy * dt
        if y < 0.0:
            y = -y
            vy = -vy * e
        t += dt
        if t >= nxt - 1e-9:
            rows.append((round(t, 2),
                         x + rng.gauss(0.0, 0.002), y + rng.gauss(0.0, 0.002),
                         vx + rng.gauss(0.0, 0.005), vy + rng.gauss(0.0, 0.005)))
            nxt += 0.05
    return rows

_SCEN = {
    "A": [(1.0, 0.0, 20.0, 0.0, 0.0), (2.0, 5.0, 20.0, 0.0, 0.0), (0.5, 10.0, 20.0, 0.0, 0.0)],
    "B": [(1.0, 0.0, 2.0, 8.0, 15.0), (2.0, 0.0, 2.0, 12.0, 10.0), (0.5, 0.0, 2.0, 4.0, 20.0)],
    "C": [(1.0, 1.0, 5.0, 2.0, -20.0), (1.5, 3.0, 30.0, 0.0, 0.0), (0.5, 8.0, 12.0, -3.0, 6.0)],
    "D": [(1.0, 0.0, 30.0, 3.0, 0.0), (2.0, 4.0, 25.0, 0.0, 5.0), (0.5, 9.0, 15.0, 6.0, -8.0)],
}

def main():
    p = argparse.ArgumentParser(description="sealed particle simulator (black box)")
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("scenario")
    s.add_argument("name", choices=sorted(_SCEN))
    s.add_argument("--ics-only", action="store_true")
    s.add_argument("--t", type=float, default=6.0)
    q = sub.add_parser("probe")
    q.add_argument("--mass", type=float, required=True)
    q.add_argument("--x0", type=float, required=True)
    q.add_argument("--y0", type=float, required=True)
    q.add_argument("--vx0", type=float, required=True)
    q.add_argument("--vy0", type=float, required=True)
    q.add_argument("--t", type=float, default=6.0)
    a = p.parse_args()

    if a.cmd == "probe":
        if a.mass <= 0:
            sys.exit("mass must be positive")
        print("particle,t,x,y,vx,vy")
        for r in _simulate(a.mass, a.x0, a.y0, a.vx0, a.vy0, min(a.t, 30.0), seed=7):
            print("0,%.2f,%.4f,%.4f,%.4f,%.4f" % r)
        return

    parts = _SCEN[a.name]
    for i, (m, x0, y0, vx0, vy0) in enumerate(parts):
        print("# particle %d mass %.3f x0 %.3f y0 %.3f vx0 %.3f vy0 %.3f" % (i, m, x0, y0, vx0, vy0))
    if a.ics_only:
        return
    print("particle,t,x,y,vx,vy")
    for i, (m, x0, y0, vx0, vy0) in enumerate(parts):
        for r in _simulate(m, x0, y0, vx0, vy0, min(a.t, 30.0), seed=hash((a.name, i)) & 0xffff):
            print("%d,%.2f,%.4f,%.4f,%.4f,%.4f" % ((i,) + r))

if __name__ == "__main__":
    main()
