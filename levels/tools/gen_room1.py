"""Jungle level (room1). Builds the map, settles objects like the sim and writes the level text.

Run from the project folder:  python levels/tools/gen_room1.py levels/room1.txt
Chambers and wall messages live in levels/room1.json (edit it by hand when they move).
"""
import sys
W, H = 56, 36
g = [['.' for _ in range(W)] for _ in range(H)]
def put(x, y, ch): g[y][x] = ch
def rect(x, y, w, h, ch):
    for yy in range(y, y + h):
        for xx in range(x, x + w): put(xx, yy, ch)

rect(0, 0, W, 1, '#'); rect(0, H - 1, W, 1, '#'); rect(0, 0, 1, H, '#'); rect(W - 1, 0, 1, H, '#')

# ---- rock bands between the three layers (one-cell vine gaps are the only ways up) ----
rect(1, 24, 54, 1, '#'); put(11, 24, '.'); put(47, 24, '.')
rect(1, 12, 54, 1, '#'); put(30, 12, '.')

# ---- A: starting cave (bottom-left) ----
rect(2, 29, 9, 5, '-')
put(3, 33, 'P')
put(9, 33, '*')                      # first, easy diamond
put(6, 27, 'O')                      # hangs over the cave roof: a warning not to dig up here
put(13, 30, '*')                     # hidden in the vines east of the cave
put(6, 32, '#')                      # message stone: r1_msg_cut
# ---- B: snake corridor (bottom-middle) ----
rect(13, 33, 18, 1, '-')             # corridor x13..30 on row 33
put(22, 33, 'E')
put(26, 33, '*'); put(29, 33, '*'); put(30, 33, '*')
put(19, 31, 'O')                     # drop it into the corridor to cut the snake off
put(12, 31, '#')                     # message stone: r1_msg_snake
put(34, 33, 'O')                     # blocks the tunnel to the right: push it
rect(35, 33, 3, 1, '-')              # open run behind it into the cave
put(35, 32, '#')                     # message stone: r1_msg_push
# ---- F: bottom-right cave with the shaft up ----
rect(38, 27, 10, 7, '-')
put(44, 33, '*')
put(42, 25, 'O'); put(43, 25, 'O')   # hanging over the cave

# ---- C: rolling hall (middle-left) ----
rect(13, 15, 13, 8, '-')             # x13..25, y15..22
for x in (15, 16, 17, 21, 22): put(x, 22, 'O')
put(16, 21, '*'); put(21, 21, '*')   # diamonds resting on boulders
put(16, 20, 'O'); put(21, 20, 'O')   # boulders resting on the diamonds
rect(15, 20, 1, 2, '.'); rect(17, 20, 1, 2, '.')   # vine pillars keep the stacks standing
rect(20, 20, 1, 2, '.'); rect(22, 20, 1, 2, '.')
put(24, 22, '*')                     # third diamond in the corner
# ---- D: snake ledge (middle-right) ----
rect(36, 21, 17, 1, '-')             # corridor x36..52, y21
put(40, 21, 'E')
put(52, 21, '*')
put(44, 19, 'O')                     # resting on the vine roof above the corridor
rect(36, 16, 8, 3, '-')              # side cave above
put(38, 18, '*')

# ---- E: vault (top-left) and the exit (top-right) ----
rect(3, 3, 11, 6, '-')               # x3..13, y3..8
put(5, 8, '*'); put(8, 8, '*'); put(11, 8, '*')
put(5, 1, 'O'); put(8, 1, 'O'); put(11, 1, 'O')   # hanging over the vault on the vine roof
rect(48, 1, 6, 5, '-')               # exit room x48..53, y1..5
put(50, 0, 'X'); put(51, 0, 'X')     # two-cell exit in the top wall, under the temple gate
rect(20, 4, 14, 1, '-')              # long tunnel already dug, top-middle
put(30, 6, 'O')                      # right above the way up from the middle layer: dig around it
put(26, 2, 'O'); put(33, 2, 'O')     # hanging over the tunnel roof

# ---- G: rotation chamber (top-middle) and the sealed niche above it ----
# Chamber x36..42, y5..11 (room1.json). Turning it clockwise moves the left doorway to the top,
# right under the niche: the diamond drops through the chamber onto the hero on the R block.
# A second turn (step off the block and on again) brings the side doorways back.
rect(36, 5, 7, 7, '#')              # chamber ring
rect(37, 6, 5, 5, '-')              # inside
put(36, 8, '-'); put(42, 8, '-')    # doorways left and right
put(39, 8, 'R')                     # rotation block in the centre
put(37, 6, 'O')                     # loose boulder: falls again after every turn
rect(38, 2, 3, 3, '#')              # sealed niche, x38..40 y2..4
put(39, 3, '*')                     # its diamond comes to rest on the chamber roof
put(39, 4, '-')

# ---- settle like the sim: fall, then roll left first, until nothing moves ----
OPEN = '-RL'
def settle_once():
    moved = False
    for y in range(H - 2, 0, -1):
        for x in range(W):
            if g[y][x] not in 'O*':
                continue
            if g[y + 1][x] in OPEN:
                g[y + 1][x], g[y][x] = g[y][x], '-'
                moved = True
            elif g[y + 1][x] in 'O*':
                for side in (-1, 1):
                    if g[y][x + side] in OPEN and g[y + 1][x + side] in OPEN:
                        g[y][x + side], g[y][x] = g[y][x], '-'
                        moved = True
                        break
    return moved
while settle_once():
    pass
for y in range(1, H - 1):
    for x in range(W):
        assert not (g[y][x] in 'O*' and g[y + 1][x] in 'PE'), 'object resting on the hero start or a snake'
rows = [''.join(r) for r in g]
assert all(len(r) == W for r in rows) and len(rows) == H
assert sum(r.count('P') for r in rows) == 1
open(sys.argv[1], 'w', newline='\n').write('\n'.join(rows) + '\n')
print('\n'.join(rows))
print('diamonds:', sum(r.count('*') for r in rows))
