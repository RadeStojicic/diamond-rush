"""Room 3 (pyramid tomb) from the designer's guide: converts the map
(levels/tools/room3_guide_map.txt, letters as in assets/_docs/level3/README_LEVEL3.md) into our level
format and prints the counts to check against the guide's table.

Run from the project folder:  python levels/tools/convert_room3_map.py
Doors and their plates, the spiked walls, the old hero, decorations and texts live in
levels/room3.json.

Guide letter -> our letter (the guide reuses letters we already use):
  K cactus -> C       X scorpion -> Y      q r t sun plates -> W      E F stone doors -> M
  C main chest (green diamond) -> B        Z gate to the altar room -> X (exit)
  S hero start -> P   A altar, a Anubis -> # (solid; drawn by the "decor" entries in room3.json)
  # . - O * N stay as they are.
The guide map here is the designer's with three boulders that hung over empty floor, (28, 1),
(25, 17) and (24, 12), moved one cell down to where they land in the first ticks, and without plate r
(8, 15): it was for the mirage, which we dropped (door F opens with a boulder on t and 15 fragments).
"""
import pathlib
SRC = pathlib.Path('levels/tools/room3_guide_map.txt')
DST = pathlib.Path('levels/room3.txt')
MAP = {'K': 'C', 'X': 'Y', 'q': 'W', 'r': 'W', 't': 'W', 'E': 'M', 'F': 'M', 'C': 'B', 'Z': 'X',
       'S': 'P', 'A': '#', 'a': '#'}
EXPECTED = {'O': 34, 'K': 22, '*': 20, 'X': 8, 'q': 1, 'r': 0, 't': 1, 'E': 1, 'F': 1, 'C': 1,
            'Z': 2, 'A': 4, 'a': 4, 'N': 2, 'S': 1}

rows = [r for r in SRC.read_text().split('\n') if r]
assert len({len(r) for r in rows}) == 1, 'every row must have the same length'
DST.write_text('\n'.join(''.join(MAP.get(ch, ch) for ch in row) for row in rows) + '\n', newline='\n')
flat = ''.join(rows)
print('size: %d x %d' % (len(rows[0]), len(rows)))
for ch, want in EXPECTED.items():
    got = flat.count(ch)
    print('%s: %d%s' % (ch, got, '' if got == want else '   <-- guide says %d' % want))
