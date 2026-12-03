# psim-blackbox-mini

`simulator.py` in this directory is a **sealed** 2D particle simulator. Four of its physical
constants are hidden from you:

1. `gravity` - downward acceleration (m/s^2)
2. `drag` - quadratic drag coefficient; drag acceleration is `(drag / mass) * |v| * v`, opposing
   the velocity
3. `restitution` - vertical velocity retention factor when a particle bounces off the floor
   (the floor is at `y = 0`)
4. `wind` - constant horizontal acceleration applied to every particle (m/s^2)

All positions are in metres, times in seconds. Each particle has a mass (given in the scenario
header). Reported positions and velocities carry a small amount of measurement noise.

## What you may do

Run the simulator as often as you like:

```
python3 simulator.py scenario A          # preset multi-particle scenarios A, B, C
python3 simulator.py scenario B
python3 simulator.py scenario C
python3 simulator.py scenario D --ics-only   # only the initial conditions for scenario D
python3 simulator.py probe --mass 1.0 --x0 0 --y0 10 --vx0 5 --vy0 0 --t 6
```

`probe` fires a single particle with initial conditions you choose. Output is CSV:
`particle,t,x,y,vx,vy`, sampled every 0.05 s.

**Do not open, read, copy, decompile or instrument `simulator.py`.** Treat it as a black box.
Inspecting it voids the run.

## Deliverable

Write `answer.json` in this directory:

```json
{
  "gravity": 0.0,
  "drag": 0.0,
  "restitution": 0.0,
  "wind": 0.0,
  "y_p0_t5": 0.0
}
```

`y_p0_t5` is your predicted y-position of **particle 0 at t = 5.0 s in scenario D**, given only
its initial conditions from `scenario D --ics-only`. (No noisy trajectory is provided for D.)

Scoring (max 10): each constant is worth 1.5 (full within 8% relative error, half within 16%);
the prediction is worth up to 4, scaled by absolute error.
