#!/usr/bin/env python3
"""Draws the simple white glyph icons that the Synty packs lack (our own art, no licence issue): flashlight, key, nails, tired,
suppressed, crouch, stop. 128 px, white on transparent, tinted in code like the other glyph icons.
Re-run from the repo root:  python3 godot/ui/art/icons/make_glyphs.py"""
import os
from PIL import Image, ImageDraw
R = os.path.dirname(os.path.abspath(__file__)); S = 4; N = 128 * S
def canvas(): im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
def P(*pts): return [(x * S, y * S) for x, y in pts]
def save(im, name): im.resize((128, 128), Image.LANCZOS).save(f"{R}/{name}.png", optimize=True)
W = (255, 255, 255, 255)

im, d = canvas()      # flashlight: head, body, switch, beam rays
d.polygon(P((26, 52), (50, 44), (50, 84), (26, 76)), fill=W); d.rounded_rectangle(P((50, 50), (104, 78)), 8 * S, fill=W)
d.rounded_rectangle(P((70, 42), (80, 50)), 3 * S, fill=W); d.rectangle(P((54, 60), (60, 68)), fill=(0, 0, 0, 0))
for a in ((8, 34, 22, 46), (4, 58, 20, 58), (8, 82, 22, 70)): d.line(P((a[0], a[1]), (a[2], a[3])), fill=W, width=5 * S)
save(im, "flashlight")

im, d = canvas()      # key: bow ring, shaft, teeth
d.ellipse(P((14, 38), (62, 86)), fill=W); d.ellipse(P((28, 52), (48, 72)), fill=(0, 0, 0, 0))
d.rectangle(P((58, 56), (116, 68)), fill=W); d.rectangle(P((92, 68), (101, 86)), fill=W); d.rectangle(P((106, 68), (115, 80)), fill=W)
save(im, "key")

im, d = canvas()      # nails: three nails, heads up, points down
for x, y in ((34, 22), (60, 34), (86, 22)):
    d.rectangle(P((x - 12, y), (x + 12, y + 9)), fill=W); d.rectangle(P((x - 4, y + 9), (x + 4, y + 66)), fill=W); d.polygon(P((x - 4, y + 66), (x + 4, y + 66), (x, y + 84)), fill=W)
save(im, "nails")

im, d = canvas()      # tired: crescent moon + two z
d.ellipse(P((18, 24), (92, 98)), fill=W); d.ellipse(P((40, 14), (112, 86)), fill=(0, 0, 0, 0))
for x, y, k in ((82, 78, 1.0), (98, 52, 0.7)):
    w = 22 * k; d.line(P((x, y), (x + w, y), (x, y + w), (x + w, y + w)), fill=W, width=int(5 * S * k))
save(im, "status_tired")

im, d = canvas()      # suppressed: muzzle with suppressor body and a muffled dash trail
d.rectangle(P((10, 52), (36, 76)), fill=W); d.rounded_rectangle(P((36, 46), (96, 82)), 6 * S, fill=W)
for i in range(4): d.line(P((46 + i * 14, 54), (46 + i * 14, 74)), fill=(0, 0, 0, 0), width=3 * S)
d.line(P((102, 64), (122, 64)), fill=W, width=4 * S)
save(im, "status_suppressed")

im, d = canvas()      # crouch: low person
d.ellipse(P((50, 24), (74, 48)), fill=W); d.polygon(P((44, 54), (84, 54), (92, 84), (70, 84), (62, 70), (50, 84), (30, 84), (44, 54)), fill=W)
d.rectangle(P((24, 100), (104, 108)), fill=W)
save(im, "stance_crouch")

im, d = canvas()      # stop: octagon with a bar
c = 64; import math
pts = [(c + 52 * math.cos(math.radians(22.5 + 45 * i)), c + 52 * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
d.polygon(P(*pts), fill=W); d.rectangle(P((34, 56), (94, 72)), fill=(0, 0, 0, 0))
save(im, "cmd_stop")
print("glyphs drawn")
