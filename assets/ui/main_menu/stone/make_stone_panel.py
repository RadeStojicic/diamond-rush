"""Generates stone_panel.png: the dark stone slab behind popups such as the login panel.

The designer's main menu sprites (button_stone*, plaque_stone*, vines, moss, shard, key; see
README.txt) have no popup panel yet, so this one is made in their colours until it arrives.
Run from the project root:  python assets/ui/main_menu/stone/make_stone_panel.py
Pixel art with 2x2 stage pixels per art pixel (3 screen pixels at 1080p). Seeded: the same file every run.
  stone_panel.png   600 x 440   9-slice margins 24
"""
import os
import random
from PIL import Image

OUT = os.path.dirname(os.path.abspath(__file__))
PX = 2  # stage pixels per art pixel

OUTLINE = (0x29, 0x26, 0x1D, 255)
BASE = [(0x73, 0x7D, 0x61), (0x6C, 0x76, 0x5A), (0x7A, 0x83, 0x67), (0x81, 0x89, 0x6D), (0x67, 0x70, 0x56)]
LIGHT = (0x9C, 0xA3, 0x84)
LIGHT2 = (0x8A, 0x92, 0x75)
SHADE = (0x5D, 0x66, 0x51)
LIP = (0x4A, 0x50, 0x3F)
LIP2 = (0x55, 0x5C, 0x48)
CRACK = (0x3C, 0x42, 0x33)
CRACK_HI = (0x9B, 0xA1, 0x84)
PIT = (0x56, 0x5F, 0x49)
MOSS = [(0x5A, 0x76, 0x37), (0x6F, 0x92, 0x40), (0x86, 0xA8, 0x4C)]


def upscale(img: Image.Image) -> Image.Image:
    return img.resize((img.width * PX, img.height * PX), Image.NEAREST)


def slab(w: int, h: int, seed: int, cracks: int, moss_spots: int) -> Image.Image:
    """A w x h (art px) stone slab: chipped outline, noisy sage face, light top, dark lower lip."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    lip = 4  # rows of the slab's darker lower face
    # chipped edge: how far each column's top / bottom and each row's left / right are eaten in
    top = [0] * w
    bottom = [0] * w
    left = [0] * h
    right = [0] * h
    for edge, n in ((top, w), (bottom, w), (left, h), (right, h)):
        i = 3
        while i < n - 3:
            if rnd.random() < 0.10:
                run = rnd.randint(2, 6)
                depth = 1 if rnd.random() < 0.8 else 2
                for j in range(i, min(i + run, n - 3)):
                    edge[j] = depth
                i += run + 3
            else:
                i += 1
    corner = [3, 2, 1]  # rounded, chipped corners
    for k, d in enumerate(corner):
        for e in (top, bottom):
            e[k] = max(e[k], d)
            e[w - 1 - k] = max(e[w - 1 - k], d)
        for e in (left, right):
            e[k] = max(e[k], d)
            e[h - 1 - k] = max(e[h - 1 - k], d)

    def inside(x: int, y: int) -> bool:
        return 0 <= x < w and 0 <= y < h and top[x] <= y < h - bottom[x] and left[y] <= x < w - right[y]

    # face: 2x2 clusters of stone shades
    for y in range(h):
        for x in range(w):
            if not inside(x, y):
                continue
            c = BASE[hash((x // 2 + rnd.randint(0, 1), y // 2, seed)) % len(BASE)] if rnd.random() < 0.55 else BASE[0]
            px[x, y] = c + (255,)
    # lower lip (the slab's thickness), lighter edge on top of it
    for x in range(w):
        y_end = h - bottom[x]
        for y in range(max(top[x], y_end - lip), y_end):
            if inside(x, y):
                px[x, y] = (LIP if y >= y_end - lip + 1 else LIP2) + (255,)
    # light top rows and left column, darker right column above the lip
    for x in range(w):
        for dy, col in ((1, LIGHT), (2, LIGHT2)):
            y = top[x] + dy
            if inside(x, y) and y < h - lip - 1:
                px[x, y] = col + (255,)
    for y in range(h - lip):
        x = left[y] + 1
        if inside(x, y) and y > 2:
            px[x, y] = LIGHT2 + (255,)
        x = w - right[y] - 2
        if inside(x, y) and y > 2:
            px[x, y] = SHADE + (255,)
    # pits
    for _ in range(w * h // 90):
        x, y = rnd.randint(4, w - 5), rnd.randint(4, h - lip - 3)
        if inside(x, y):
            px[x, y] = PIT + (255,)
    # cracks: short random walks from an edge, a light pixel under each dark one
    for _ in range(cracks):
        side = rnd.choice(["top", "bottom", "left", "right", "mid"])
        if side == "top":
            x, y, dx, dy = rnd.randint(8, w - 9), top[0] + 2, 0, 1
        elif side == "bottom":
            x, y, dx, dy = rnd.randint(8, w - 9), h - lip - 2, 0, -1
        elif side == "left":
            x, y, dx, dy = 3, rnd.randint(5, h - lip - 4), 1, 0
        elif side == "right":
            x, y, dx, dy = w - 4, rnd.randint(5, h - lip - 4), -1, 0
        else:
            x, y, dx, dy = rnd.randint(12, w - 13), rnd.randint(6, h - lip - 6), rnd.choice([-1, 1]), 0
        for _ in range(rnd.randint(4, 9)):
            if not inside(x, y) or y >= h - lip - 1:
                break
            px[x, y] = CRACK + (255,)
            if inside(x, y + 1) and y + 1 < h - lip - 1 and px[x, y + 1][:3] != CRACK:
                px[x, y + 1] = CRACK_HI + (255,)
            if dx == 0:
                x += rnd.choice([-1, 0, 0, 1])
                y += dy
            else:
                x += dx
                y += rnd.choice([-1, 0, 0, 1])
    # moss on the top edge
    for _ in range(moss_spots):
        cx = rnd.randint(6, w - 7)
        for _ in range(rnd.randint(6, 12)):
            x = cx + rnd.randint(-4, 4)
            y = top[max(0, min(w - 1, x))] + rnd.randint(0, 2)
            if inside(x, y):
                px[x, y] = rnd.choice(MOSS) + (255,)
    # outline
    out = img.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            if any(not inside(x + ax, y + ay) for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = OUTLINE
    return out


def darker(img: Image.Image, k: float) -> Image.Image:
    """The same picture with its colours times k (the outline stays as dark as it is)."""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b, a) != OUTLINE:
                px[x, y] = (int(r * k), int(g * k), int(b * k), a)
    return out


def main() -> None:
    upscale(darker(slab(300, 220, 37, cracks=10, moss_spots=3), 0.62)).save(os.path.join(OUT, "stone_panel.png"))


if __name__ == "__main__":
    main()
