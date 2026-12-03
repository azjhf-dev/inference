# 3d-one-shots rubric

Human-graded, 0-10 per prompt, after opening the produced HTML file in a browser:

- **2 pts** - loads with no console errors and no missing-asset fallbacks.
- **3 pts** - the requested subject is clearly recognizable (car reads as a Corvette, beam sweeps
  like a lighthouse, etc.).
- **3 pts** - the required interactions work (camera, toggles, clicks; for the two games: the
  full play loop works and a round can be finished).
- **2 pts** - polish: lighting, motion smoothness, visual coherence.

Record wall seconds and output tokens like the other tasks. If the model spent its whole reply
on reasoning and produced no file, score 0 and note it - that failure mode is exactly what hit
the source benchmark's visual prompts, and a thinking cap (e.g. 32K think tokens) is a
legitimate serving-side mitigation; if you use one, mark the row.
