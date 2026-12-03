# One-shot: Trading card game

Build a single self-contained HTML file (no external assets) with a playable two-player trading
card game against a built-in AI opponent:

- Procedurally generated cards (name, cost, attack, health, at least one keyword ability such as
  taunt, rush or lifesteal); both players draw from generated decks.
- Turn loop: draw, spend a mana-like resource that grows each turn, play minions, attack minions
  or the enemy hero.
- Working keyword abilities and combat resolution; win/lose screen when a hero reaches 0.
- An AI opponent that plays cards and attacks with a reasonable heuristic.
- Click-based UI with readable card text; no placeholder boxes.

Open `card-game.html` in a browser to play. Grade with rubric.md (playability counts double
for this one).
