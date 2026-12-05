"""Makes the HUD's room gems in the rooms' colours from gem_green.png (same cut and shading):
    gem_room_blue.png    room 2, the Ice Hall: clear ice blue
    gem_room_yellow.png  room 3, the tomb: desert gold
Only the gem's coloured pixels change; its dark frame stays. Run from the project root:
    python assets/ui/hud/make_room_gems.py
"""
import colorsys
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
# name: (hue 0-1, saturation factor, brightness factor)
GEMS = {
    "gem_room_blue.png": (0.565, 1.0, 1.05),
    "gem_room_yellow.png": (0.148, 1.15, 1.3),
}


def main() -> None:
    src = Image.open(os.path.join(HERE, "gem_green.png")).convert("RGBA")
    for name, (hue, sat_k, val_k) in GEMS.items():
        out = src.copy()
        px = out.load()
        for y in range(out.height):
            for x in range(out.width):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                if s < 0.18:
                    continue  # the dark frame and grey pixels stay
                s = min(1.0, s * sat_k)
                v = min(1.0, v * val_k)
                nr, ng, nb = colorsys.hsv_to_rgb(hue, s, v)
                px[x, y] = (round(nr * 255), round(ng * 255), round(nb * 255), a)
        out.save(os.path.join(HERE, name))


if __name__ == "__main__":
    main()
