#!/usr/bin/env python3
"""Original detail textures: carbon, leaves, grass, grime, posters, decals."""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "game", "assets")
TEX = os.path.join(ROOT, "textures")
DEC = os.path.join(ROOT, "decals")
os.makedirs(TEX, exist_ok=True)
os.makedirs(DEC, exist_ok=True)


def save(img, path):
    img.save(path)
    print(path, img.size, img.mode)


def carbon(size=512):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            u = (x + y * 0.55) / size
            v = (y - x * 0.15) / size
            a = 0.5 + 0.5 * math.sin(u * math.pi * 2 * 18)
            b = 0.5 + 0.5 * math.sin(v * math.pi * 2 * 18)
            twill = a * 0.65 + b * 0.35
            gap = 1.0 if (int(x / 4) + int(y / 4)) % 7 == 0 else 0.0
            shade = 0.08 + 0.16 * twill - 0.05 * gap
            noise = ((x * 13 + y * 7) % 11) / 110.0
            c = int(max(0, min(255, (shade + noise) * 255)))
            px[x, y] = (c, c, int(c * 1.02))
    save(img, os.path.join(TEX, "carbon.png"))


def leaves(size=256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(7)
    for _ in range(18):
        cx = rng.randint(20, size - 20)
        cy = rng.randint(20, size - 20)
        w = rng.randint(18, 42)
        h = rng.randint(8, 16)
        g = rng.randint(70, 120)
        col = (rng.randint(30, 60), g, rng.randint(28, 50), 230)
        draw.ellipse((cx - w, cy - h, cx + w, cy + h), fill=col)
        draw.line((cx - w + 4, cy, cx + w - 4, cy), fill=(40, 60, 30, 180), width=1)
    save(img, os.path.join(TEX, "leaves.png"))


def grass_card(w=128, h=256):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(3)
    for i in range(9):
        x = 10 + i * 12 + rng.randint(-3, 3)
        lean = rng.randint(-10, 10)
        col = (rng.randint(40, 70), rng.randint(90, 140), rng.randint(30, 55), 230)
        draw.polygon([(x, h), (x + lean, 20 + rng.randint(0, 40)), (x + 5, h)], fill=col)
    save(img, os.path.join(TEX, "grass_card.png"))


def detail(size=512):
    rng = random.Random(11)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            n = rng.random()
            crack = 0.0
            if abs(math.sin(x * 0.17) * math.sin(y * 0.09 + x * 0.02)) > 0.92:
                crack = 0.85
            if abs(math.sin(y * 0.23 + 2.0) * math.sin(x * 0.05)) > 0.95:
                crack = max(crack, 0.7)
            dirt = min(1.0, n * 0.55 + crack)
            puddle = 0.5 + 0.5 * math.sin(x * 0.04) * math.sin(y * 0.05 + 1.7)
            puddle = puddle * puddle
            streak = 0.5 + 0.5 * math.sin(x * 0.31 + math.sin(y * 0.02) * 4.0)
            if rng.random() > 0.97:
                streak = min(1.0, streak + 0.4)
            px[x, y] = (
                int(dirt * 255),
                int(max(0, min(1, puddle)) * 255),
                int(max(0, min(1, streak)) * 255),
            )
    save(img.filter(ImageFilter.GaussianBlur(0.6)), os.path.join(TEX, "detail.png"))


def torn(draw, w, h, rng):
    # A jagged missing corner.
    cut = [(w - 1, int(h * 0.72)), (w - 1, h - 1), (int(w * 0.62), h - 1)]
    extra = []
    x, y = w - 1, int(h * 0.72)
    while x > w * 0.6:
        x -= rng.randint(6, 16)
        y += rng.randint(-8, 10)
        extra.append((x, min(h - 1, max(0, y))))
    draw.polygon([(w - 1, int(h * 0.72))] + extra + [(int(w * 0.62), h - 1), (w - 1, h - 1)], fill=(0, 0, 0, 0))


def poster(name, base, ink, title, lines):
    rng = random.Random(hash(name) & 0xFFFF)
    w, h = 320, 420
    img = Image.new("RGBA", (w, h), base + (255,))
    draw = ImageDraw.Draw(img)
    # faded bands
    for i in range(8):
        y = rng.randint(0, h)
        fade = rng.randint(0, 30)
        draw.rectangle((0, y, w, y + rng.randint(2, 10)), fill=(base[0] + fade, base[1] + fade // 2, base[2], 40))
    draw.rectangle((18, 24, w - 18, 92), fill=ink + (255,))
    draw.text((28, 36), title, fill=(245, 236, 210, 255))
    y = 120
    for line in lines:
        draw.text((28, y), line, fill=(30, 28, 26, 230))
        y += 36
    # dirt specks
    for _ in range(80):
        x = rng.randint(0, w - 1)
        yy = rng.randint(0, h - 1)
        img.putpixel((x, yy), (rng.randint(40, 80), rng.randint(36, 60), rng.randint(28, 46), 180))
    torn(draw, w, h, rng)
    img = img.filter(ImageFilter.GaussianBlur(0.3))
    save(img, os.path.join(DEC, name))


def blob(name, color, n=6, size=256):
    rng = random.Random(5 if "foot" not in name else 9)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for _ in range(n):
        x = rng.randint(20, size - 20)
        y = rng.randint(20, size - 20)
        rw = rng.randint(18, 70)
        rh = rng.randint(10, 36)
        draw.ellipse((x - rw, y - rh, x + rw, y + rh), fill=color)
    save(img.filter(ImageFilter.GaussianBlur(1.4)), os.path.join(DEC, name))


def cobweb(size=256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    c = (210, 210, 205, 150)
    cx, cy = 20, 18
    for i in range(7):
        ang = i * 0.9
        x = cx + math.cos(ang) * 230
        y = cy + math.sin(ang) * 220
        draw.line((cx, cy, x, y), fill=c, width=1)
    for r in (40, 80, 120, 170, 210):
        pts = []
        for i in range(8):
            ang = i * 0.85
            pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r * 0.8))
        draw.line(pts, fill=(220, 220, 214, 110), width=1)
    save(img, os.path.join(DEC, "cobweb.png"))


def footprints(size=256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    col = (40, 34, 26, 140)
    for i, x in enumerate((70, 150)):
        y = 40 + i * 8
        for step in range(4):
            yy = y + step * 48
            draw.ellipse((x, yy, x + 28, yy + 46), fill=col)
            draw.ellipse((x + 6, yy - 10, x + 14, yy + 4), fill=col)
            draw.ellipse((x + 16, yy - 8, x + 24, yy + 2), fill=col)
    save(img.filter(ImageFilter.GaussianBlur(0.8)), os.path.join(DEC, "footprints.png"))


if __name__ == "__main__":
    carbon()
    leaves()
    grass_card()
    detail()
    poster("poster_keep.png", (92, 78, 52), (64, 28, 18), "KEEP OUT", ["yard closed", "no entry", "since march"])
    poster("poster_lost.png", (196, 188, 166), (24, 36, 48), "LOST KEYS", ["blue tag", "call the gate", "reward"])
    poster("poster_rent.png", (168, 86, 62), (48, 22, 18), "FOR RENT", ["hall 2", "ask inside", "faded"])
    poster("poster_shift.png", (210, 204, 186), (20, 48, 36), "NIGHT SHIFT", ["crane down", "lamps on", "lock up"])
    blob("stain.png", (70, 58, 42, 110), 5)
    blob("puddle.png", (30, 36, 40, 90), 3, 256)
    cobweb()
    footprints()
