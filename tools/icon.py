#!/usr/bin/env python3
"""Draws the placeholder app icon: dark card, faint dot grid, and lecture-hall rows seen
from the back, widening toward you. The back row, where you sit, is the accent.

    python3 tools/icon.py
"""
import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "ios", "Backrow", "Assets.xcassets", "AppIcon.appiconset")
S = 1024

BG = (26, 25, 23)
img = Image.new("RGB", (S, S), BG)
d = ImageDraw.Draw(img)
step = 48
for y in range(step // 2, S, step):
    for x in range(step // 2, S, step):
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(44, 43, 40))

# Rows of seats, narrow at the front (top) and wide at the back (bottom).
rows = [(310, 190), (430, 260), (550, 330)]
h = 56
for top, half in rows:
    d.rounded_rectangle([S // 2 - half, top, S // 2 + half, top + h], radius=h // 2, fill=(255, 255, 255))
# The back row in the accent.
top, half = 670, 400
d.rounded_rectangle([S // 2 - half, top, S // 2 + half, top + h], radius=h // 2, fill=(255, 92, 41))

os.makedirs(OUT_DIR, exist_ok=True)
img.save(os.path.join(OUT_DIR, "AppIcon.png"))
json.dump({"images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
           "info": {"author": "xcode", "version": 1}},
          open(os.path.join(OUT_DIR, "Contents.json"), "w"), indent=2)
print("wrote AppIcon.png")
