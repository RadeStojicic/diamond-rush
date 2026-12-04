"""Jungle level (room1). Builds the map, settles objects like the sim and writes the level text.

Run from the project folder:  python levels/tools/gen_room1.py levels/room1.txt
Chambers and wall messages live in levels/room1.json (edit it by hand when they move).

The temple is carved out of solid rock: caves and tunnels, with bushes only where digging matters
(roofs that hold boulders, short shafts, a patch hiding a diamond). Two secret rooms sit behind
cracked walls ('S'), each with a gold chest; the blue chest with the main diamond waits by the exit.
"""
import sys
W, H = 36, 26
g = [['#' for _ in range(W)] for _ in range(H)]
def put(x, y, ch): g[y][x] = ch
def rect(x, y, w, h, ch):
    for yy in range(y, y + h):
        for xx in range(x, x + w): put(xx, yy, ch)

# ---- bottom layer ----
# A: starting cave
rect(1, 20, 8, 5, '-')               # x1..8, y20..24
put(2, 24, 'P')
put(7, 24, '*')                      # first, easy diamond
#    (9,21) message stone: r1_msg_cut
rect(9, 22, 3, 3, '.')               # bush patch east of the cave, hides a diamond
put(10, 24, '*')
# B: snake corridor with a bush tunnel above it
rect(12, 24, 12, 1, '-')             # corridor x12..23, y24
put(18, 24, 'E')
put(20, 24, '*'); put(21, 24, '*'); put(23, 24, '*')
rect(12, 23, 12, 1, '.')             # the hero's tunnel (roof of the corridor)
put(17, 22, 'O')                     # in a pocket: cut the bush under it to cut the snake off
#    (12,22) message stone: r1_msg_snake
rect(24, 24, 3, 1, '-')              # x24..26: push the boulder into the cave
put(25, 24, 'O')
#    (24,23) message stone: r1_msg_push
# F: right cave and the shaft up
rect(27, 19, 8, 6, '-')              # x27..34, y19..24
put(33, 24, '*')
rect(34, 14, 1, 5, '.')              # bush shaft x34, y14..18

# ---- middle layer ----
# D: snake ledge. Walk the open row above it and drop the boulder once the snake is on the left.
rect(20, 15, 14, 1, '-')             # corridor x20..33, y15
put(24, 15, 'E')
put(31, 15, '*'); put(32, 15, '*')
rect(14, 14, 20, 1, '-')             # walkway x14..33, y14
put(28, 14, '.'); put(28, 13, 'O')   # boulder resting on one bush over the corridor
# C: rolling hall (take the diamonds from under the boulders and step away)
rect(2, 10, 12, 6, '-')              # x2..13, y10..15
for x in (3, 4, 5, 9, 10): put(x, 15, 'O')
put(4, 14, '*'); put(9, 14, '*')     # diamonds resting on boulders
put(4, 13, 'O'); put(9, 13, 'O')     # boulders resting on the diamonds
for x in (3, 5, 8, 10): rect(x, 13, 1, 2, '.')   # bush pillars keep the stacks standing
put(12, 15, '*')
# Secret room 1, under the hall floor: a cracked floor stone at (7,16)
put(7, 16, 'S')
rect(2, 17, 6, 2, '-')               # x2..7, y17..18
put(2, 18, 'G'); put(4, 18, '*'); put(5, 18, '*')
rect(11, 7, 1, 3, '.')               # bush shaft up to the top layer, x11 y7..9

# ---- top layer ----
rect(8, 6, 6, 1, '-')                # tunnel x8..13, y6
# Secret room 2, behind a cracked wall at the west end of the tunnel
put(7, 6, 'S')
rect(2, 3, 5, 4, '-')                # x2..6, y3..6
put(2, 6, 'G'); put(3, 6, '*'); put(4, 6, '*'); put(5, 6, '*')
# G: rotation chamber x14..20, y3..9 (room1.json). Turning it clockwise moves the left doorway to
# the top, right under the sealed niche: the diamond drops through onto the hero on the R block.
# A second turn (step off the block and on again) brings the side doorways back.
rect(15, 4, 5, 5, '-')               # inside x15..19, y4..8
put(14, 6, '-'); put(20, 6, '-')     # doorways left and right
put(17, 6, 'R')
put(15, 4, 'O')                      # loose boulder: falls again after every turn
put(17, 2, '*')                      # sealed niche on the chamber roof
# exit room
rect(21, 6, 7, 1, '-')               # tunnel x21..27, y6
rect(27, 1, 8, 5, '-')               # x27..34, y1..5
put(30, 0, 'X'); put(31, 0, 'X')     # two-cell exit in the top wall, under the temple gate
put(34, 5, 'B')                      # blue chest: the main diamond
put(29, 1, 'O'); put(29, 4, '.')     # a boulder held by one bush: take the left side carefully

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
for x in range(W):
    assert g[0][x] in '#X' and g[H - 1][x] == '#', 'border'
rows = [''.join(r) for r in g]
assert all(len(r) == W for r in rows) and len(rows) == H
assert sum(r.count('P') for r in rows) == 1
open(sys.argv[1], 'w', newline='\n').write('\n'.join(rows) + '\n')
print('\n'.join(rows))
loose = sum(r.count('*') for r in rows)
gold, blue = sum(r.count('G') for r in rows), sum(r.count('B') for r in rows)
print('diamonds: %d loose + %d gold chests x3 + %d blue = %d' % (loose, gold, blue, loose + gold * 3 + blue))
print('bushes:', sum(r.count('.') for r in rows))
