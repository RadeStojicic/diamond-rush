"""Makes button_restart.png from button_pause.png: the same stone tile, the two carved pause bars
replaced by a carved circular arrow (restart the room). Run from the project root:
    python assets/ui/hud/make_button_restart.py
"""
import math
import os
import random
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FACE = [(131, 135, 111), (133, 137, 110), (127, 134, 103), (135, 138, 112), (129, 133, 107)]
INSIDE = (71, 75, 61)
RIM = (54, 57, 42)
LIGHT = (185, 190, 173)
BARS = (23, 27, 72, 83)          # the pause bars and their light edge
CENTER = (48.5, 55.0)
R_OUT, R_IN = 18.5, 10.5
GAP = (math.radians(-95), math.radians(-25))   # opening top right (screen y down: negative = up)


def main() -> None:
    im = Image.open(os.path.join(HERE, "button_pause.png")).convert("RGBA")
    px = im.load()
    rnd = random.Random(3)
    # 1. smooth the bars away: each row takes the median colour of the stone left and right of the
    #    bars on that row (the face's light and shade stay, vine pixels are ignored), plus grain
    x0, y0, x1, y1 = BARS
    src = im.copy().load()
    for y in range(y0, y1):
        row = [src[x, y] for x in list(range(12, x0 - 1)) + list(range(x1 + 1, 85))]
        base = [sorted(c[i] for c in row)[len(row) // 2] for i in range(3)]
        for x in range(x0, x1):
            c = [base[i] + rnd.randint(-3, 3) for i in range(3)]
            px[x, y] = tuple(max(0, min(255, k)) for k in c) + (255,)
    # 2. the arrow as a mask: a thick ring with a gap, and a head at the gap's lower end
    mask = set()
    for y in range(im.height):
        for x in range(im.width):
            dx, dy = x + 0.5 - CENTER[0], y + 0.5 - CENTER[1]
            r = math.hypot(dx, dy)
            a = math.atan2(dy, dx)
            if R_IN <= r <= R_OUT and not (GAP[0] < a < GAP[1]):
                mask.add((x, y))
    # head: at the ring's upper end, pointing clockwise into the gap (like a "restart" sign)
    end = GAP[0]
    mid_r = (R_IN + R_OUT) / 2
    fwd = (-math.sin(end), math.cos(end))          # clockwise tangent (screen y points down)
    radial = (math.cos(end), math.sin(end))
    base = (CENTER[0] + radial[0] * mid_r, CENTER[1] + radial[1] * mid_r)
    half = 9.0
    a = (base[0] + radial[0] * half - fwd[0], base[1] + radial[1] * half - fwd[1])
    b = (base[0] - radial[0] * half - fwd[0], base[1] - radial[1] * half - fwd[1])
    tip = (base[0] + fwd[0] * 10, base[1] + fwd[1] * 10)
    def inside_tri(p, p1, p2, p3):
        def s(u, v, w):
            return (u[0] - w[0]) * (v[1] - w[1]) - (v[0] - w[0]) * (u[1] - w[1])
        d1, d2, d3 = s(p, p1, p2), s(p, p2, p3), s(p, p3, p1)
        return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))

    for y in range(im.height):
        for x in range(im.width):
            if inside_tri((x + 0.5, y + 0.5), a, b, tip):
                mask.add((x, y))
    # 3. carve it: dark inside, darker rim on the upper / left edges, light edge below / right
    for (x, y) in mask:
        top_edge = (x, y - 1) not in mask or (x - 1, y) not in mask
        px[x, y] = (RIM if top_edge else INSIDE) + (255,)
    for (x, y) in list(mask):
        for nx, ny in ((x, y + 1), (x + 1, y), (x + 1, y + 1)):
            if (nx, ny) not in mask and 0 <= nx < im.width and 0 <= ny < im.height:
                px[nx, ny] = LIGHT + (255,)
    im.save(os.path.join(HERE, "button_restart.png"))


if __name__ == "__main__":
    main()
