"""Puts icons on one sheet, each at 360, 150 and 64 pixels, to judge them where they are seen.

    ~/kaiju-ci/py/bin/python icon/icon_sheet.py <sheet.png> <picture>=<label> [<picture>=<label> ...]

The small sizes are the ones that matter: 150 is the Roblox home page, 64 a search row.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

out, cells = sys.argv[1], [a.split("=", 1) for a in sys.argv[2:]]
BIG, MID, SMALL, GAP, LABEL = 360, 150, 64, 14, 34
COLS = 2 if len(cells) <= 4 else 3
cell_w, cell_h = BIG + GAP + MID + GAP, LABEL + BIG + GAP
rows = (len(cells) + COLS - 1) // COLS
sheet = Image.new("RGB", (GAP + COLS * cell_w, GAP + rows * cell_h), (35, 37, 39))
draw = ImageDraw.Draw(sheet)
try:
    font = ImageFont.load_default(size=20)
except TypeError:
    font = ImageFont.load_default()
for i, (path, label) in enumerate(cells):
    im = Image.open(path).convert("RGB")
    x, y = GAP + (i % COLS) * cell_w, GAP + (i // COLS) * cell_h
    draw.text((x, y + 4), label, fill=(255, 241, 214), font=font)
    y += LABEL
    sheet.paste(im.resize((BIG, BIG), Image.LANCZOS), (x, y))
    sheet.paste(im.resize((MID, MID), Image.LANCZOS), (x + BIG + GAP, y))
    sheet.paste(im.resize((SMALL, SMALL), Image.LANCZOS), (x + BIG + GAP, y + MID + GAP))
    draw.text((x + BIG + GAP + SMALL + 8, y + MID + GAP + 4), "64", fill=(176, 163, 150), font=font)
sheet.save(out)
print("SHEET", out, sheet.size)
