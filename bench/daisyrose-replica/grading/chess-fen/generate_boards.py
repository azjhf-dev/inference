#!/usr/bin/env python3
"""Generate the chess-fen task set: 12 board PNGs + answer FENs.

Run from the repo root:
    python3 grading/chess-fen/generate_boards.py

Writes tasks/chess-fen/boards/board_XX.png and grading/chess-fen/fens.json.
Needs: python-chess, Pillow.
"""
import json, os, random

import chess
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BOARDS = os.path.join(ROOT, "tasks", "chess-fen", "boards")
OUT = os.path.join(ROOT, "grading", "chess-fen", "fens.json")

SQ = 60
LIGHT = (240, 217, 181)
DARK = (181, 136, 99)
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

LETTER = {"k": "K", "q": "Q", "r": "R", "b": "B", "n": "N", "p": "P"}

def render(board, path):
    img = Image.new("RGB", (SQ * 8, SQ * 8))
    d = ImageDraw.Draw(img)
    piece_font = ImageFont.truetype(FONT_PATH, 44)
    coord_font = ImageFont.truetype(FONT_PATH, 14)
    for rank in range(8):
        for file in range(8):
            x0, y0 = file * SQ, (7 - rank) * SQ
            d.rectangle([x0, y0, x0 + SQ, y0 + SQ], fill=LIGHT if (rank + file) % 2 else DARK)
            piece = board.piece_at(chess.square(file, rank))
            if piece:
                ch = LETTER[piece.symbol().lower()]
                fill, outline = ((255, 255, 255), (20, 20, 20)) if piece.color else ((20, 20, 20), (255, 255, 255))
                cx, cy = x0 + SQ // 2, y0 + SQ // 2
                for dx in (-2, 0, 2):
                    for dy in (-2, 0, 2):
                        d.text((cx + dx, cy + dy), ch, font=piece_font, fill=outline, anchor="mm")
                d.text((cx, cy), ch, font=piece_font, fill=fill, anchor="mm")
    for i in range(8):
        d.text((i * SQ + 4, SQ * 8 - 18), "abcdefgh"[i], font=coord_font, fill=(60, 60, 60))
        d.text((4, i * SQ + 4), str(8 - i), font=coord_font, fill=(60, 60, 60))
    img.save(path)

def main():
    os.makedirs(BOARDS, exist_ok=True)
    rng = random.Random(27)
    answers = []
    for n in range(1, 13):
        board = chess.Board()
        plies = rng.randint(10, 30)
        for _ in range(plies):
            if board.is_game_over():
                break
            board.push(rng.choice(list(board.legal_moves)))
        name = "board_%02d" % n
        render(board, os.path.join(BOARDS, name + ".png"))
        answers.append({"id": name, "fen": board.fen(), "plies": len(board.move_stack)})
        print(name, board.fen())
    with open(OUT, "w") as f:
        json.dump(answers, f, indent=2)
    print("wrote", OUT)

if __name__ == "__main__":
    main()
