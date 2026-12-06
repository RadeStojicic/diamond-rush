"""Cuts the designer's squash GIFs (443 x 443, 8 frames) into PNG frames the game plays when a
boulder kills the enemy:
    assets/objects/snake-animation.gif        -> assets/objects/snake_squash_1..8.png
    assets/_docs/anims/scorpion-animation.gif -> assets/tiles/tomb/scorpion/scorpion_squash_1..8.png
Each enemy keeps the size, centre and floor line of its live walk picture (96 x 96 art, drawn at
ThemeArt.ART_SCALE), hard pixel edges. The flat scorpion is wider than its tile, so its frames are
128 px wide (still centred on the tile). Run from the project root after a GIF changes:
    python assets/objects/make_squash_frames.py
"""
import os
from PIL import Image, ImageSequence

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TILE = 96

# gif, live walk picture, output pattern, output width, size by the mean of width and height
JOBS = [
    ("assets/objects/snake-animation.gif", "assets/objects/snake_walk_1.png",
     "assets/objects/snake_squash_%d.png", 96, False),
    ("assets/_docs/anims/scorpion-animation.gif", "assets/tiles/tomb/scorpion/scorpion_walk_1.png",
     "assets/tiles/tomb/scorpion/scorpion_squash_%d.png", 128, True),
]


def cut(gif_path: str, live_path: str, out_pattern: str, width: int, by_mean: bool) -> None:
    gif = Image.open(os.path.join(ROOT, gif_path))
    frames = [f.convert("RGBA") for f in ImageSequence.Iterator(gif)]
    live = Image.open(os.path.join(ROOT, live_path)).convert("RGBA").getbbox()
    first = frames[0].getbbox()
    # as wide as the live picture; the GIF scorpion is drawn taller and narrower than the walking
    # one, so it takes the mean of the width and the height ratios
    scale = (live[2] - live[0]) / (first[2] - first[0])
    if by_mean:
        scale = (scale * (live[3] - live[1]) / (first[3] - first[1])) ** 0.5
    size = round(gif.width * scale)
    centre_x = (live[0] + live[2]) / 2 + (width - TILE) / 2
    dx = round(centre_x - (first[0] + first[2]) / 2 * scale)
    dy = round(live[3] - first[3] * scale)
    lowest = max(f.getbbox()[3] for f in frames)
    dy = min(dy, TILE - round(lowest * scale) - 1)  # the flattened body must not be cut off
    for i, frame in enumerate(frames):
        small = frame.resize((size, size), Image.Resampling.BOX)
        # hard pixel-art edges: no half-transparent fringe
        small.putalpha(small.getchannel("A").point(lambda a: 255 if a >= 110 else 0))
        out = Image.new("RGBA", (width, TILE), (0, 0, 0, 0))
        out.alpha_composite(small, (dx, dy))
        out.save(os.path.join(ROOT, out_pattern % (i + 1)))


def main() -> None:
    for job in JOBS:
        cut(*job)


if __name__ == "__main__":
    main()
