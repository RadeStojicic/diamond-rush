"""Makes heart_shield.png: a glowing bubble round the three HUD hearts (a bonus heart found with all
three hearts full: the 4th life, it breaks first). A rounded capsule, light blue: dark outline,
bright rim, soft inner glow, a white glint top left. Same scale as bar.png (it lies over the hearts at
SHIELD_POS in hud.gd). Drawn 4x larger and scaled down for smooth edges. Run from the project root:
    python assets/ui/hud/make_heart_shield.py
"""
import os
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 232, 84          # final size (bar px)
SS = 4                  # supersampling
OUTLINE = (20, 52, 84, 255)
RIM = (128, 214, 255, 255)
RIM_LIGHT = (214, 244, 255, 255)
FILL = (110, 196, 255, 46)
GLOW = (150, 220, 255, 120)


def main() -> None:
    w, h = W * SS, H * SS
    r = h // 2 - 2 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    # soft glow just inside the rim
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle((3 * SS, 3 * SS, w - 3 * SS, h - 3 * SS), r, outline=GLOW, width=9 * SS)
    glow = glow.filter(ImageFilter.GaussianBlur(4 * SS))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), r, fill=FILL)
    img.alpha_composite(glow)

    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, w - 1, h - 1), r + 2 * SS, outline=OUTLINE, width=2 * SS)   # dark outline
    d.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS - 1, h - 2 * SS - 1), r, outline=RIM, width=3 * SS)  # rim
    # glints: a light arc top left, a short one bottom right, two sparkle dots
    d.arc((5 * SS, 5 * SS, 5 * SS + 2 * r, h - 5 * SS), 190, 260, fill=RIM_LIGHT, width=3 * SS)
    d.arc((w - 5 * SS - 2 * r, 5 * SS, w - 5 * SS, h - 5 * SS), 10, 50, fill=RIM_LIGHT, width=2 * SS)
    d.line((r + 6 * SS, 7 * SS, r + 40 * SS, 7 * SS), fill=RIM_LIGHT, width=2 * SS)
    for cx, cy, s in ((r + 50 * SS, 7 * SS, 2), (w - r - 14 * SS, h - 8 * SS, 2)):
        d.ellipse((cx - s * SS, cy - s * SS, cx + s * SS, cy + s * SS), fill=RIM_LIGHT)

    img.resize((W, H), Image.Resampling.LANCZOS).save(os.path.join(HERE, "heart_shield.png"))


if __name__ == "__main__":
    main()
