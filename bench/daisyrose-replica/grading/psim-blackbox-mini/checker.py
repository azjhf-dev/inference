#!/usr/bin/env python3
"""Grader for psim-blackbox-mini. Keep out of the agent's workspace.

Usage: python3 checker.py /path/to/answer.json
"""
import json, math, sys

TRUE = {"gravity": 12.40, "drag": 0.047, "restitution": 0.62, "wind": 1.80}
D_P0 = (1.0, 0.0, 30.0, 3.0, 0.0)  # mass, x0, y0, vx0, vy0 (must match scenario D in simulator.py)

def clean_y(mass, x0, y0, vx0, vy0, t_end):
    dt = 0.001
    x, y, vx, vy = float(x0), float(y0), float(vx0), float(vy0)
    t = 0.0
    while t < t_end - 1e-9:
        sp = math.hypot(vx, vy)
        ax = TRUE["wind"] - (TRUE["drag"] / mass) * sp * vx
        ay = -TRUE["gravity"] - (TRUE["drag"] / mass) * sp * vy
        vx += ax * dt
        vy += ay * dt
        x += vx * dt
        y += vy * dt
        if y < 0.0:
            y = -y
            vy = -vy * TRUE["restitution"]
        t += dt
    return y

def main(path):
    ans = json.load(open(path))
    y_true = clean_y(*D_P0, 5.0)
    total = 0.0
    print("true constants:", {k: TRUE[k] for k in ("gravity", "drag", "restitution", "wind")})
    print("true y_p0_t5: %.4f" % y_true)
    for k in ("gravity", "drag", "restitution", "wind"):
        got = float(ans.get(k, float("nan")))
        rel = abs(got - TRUE[k]) / abs(TRUE[k])
        pts = 1.5 if rel <= 0.08 else (0.75 if rel <= 0.16 else 0.0)
        total += pts
        print("%-11s got=%-12s rel_err=%.3f -> %.2f / 1.50" % (k, got, rel, pts))
    err = abs(float(ans.get("y_p0_t5", float("nan"))) - y_true)
    pts = 4.0 * max(0.0, 1.0 - err / 2.5)
    total += pts
    print("y_p0_t5     got=%-12s abs_err=%.3f -> %.2f / 4.00" % (ans.get("y_p0_t5"), err, pts))
    print("TOTAL %.2f / 10" % round(total, 2))

if __name__ == "__main__":
    main(sys.argv[1])
