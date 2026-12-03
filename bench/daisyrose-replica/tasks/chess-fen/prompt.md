# chess-fen

`boards/` contains 12 PNG chess diagrams: `board_01.png` through `board_12.png`.

Rendering convention: white pieces are white letters with a black outline, black pieces are black
letters with a white outline (K Q R B N P). Files run a -> h left to right, rank 8 is the top
row. Coordinates are printed along the edges.

For each board, write the position's FEN. Only the piece-placement field is scored (10 points per
board, proportional to correct squares out of 64), but write a full FEN if you can infer one.

## Deliverable

Write `preds.json` in this directory:

```json
{
  "board_01": "<fen>",
  "board_02": "<fen>"
}
```

One entry per board, all 12.
