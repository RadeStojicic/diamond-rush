"""Room 2 (Ice Hall) from the Developer guide: converts the designer's map
(levels/tools/room2_guide_map.txt, letters as in the guide) into our level format and prints the
counts to check against the guide's table.

Run from the project folder:  python levels/tools/convert_room2_map.py
Message, escape path and theme live in levels/room2.json.

Guide letter -> our letter (the guide reuses letters we already use in room 1):
  E escape thin ice -> Z      B ice bat -> A      C main chest (red diamond) -> B
  H frozen old hero -> U      '-' in row 0 (the exit under the gate) -> X
  T thin ice, V icicle, N message block, # . - O * P stay as they are.
"""
import pathlib
SRC = pathlib.Path('levels/tools/room2_guide_map.txt')
DST = pathlib.Path('levels/room2.txt')
MAP = {'E': 'Z', 'B': 'A', 'C': 'B', 'H': 'U'}
EXPECTED = {'T': 72, 'E': 22, 'V': 11, 'B': 3, 'O': 9, '*': 16, 'C': 1, 'H': 1, 'N': 1, 'P': 1}

rows = [r for r in SRC.read_text().split('\n') if r]
assert len({len(r) for r in rows}) == 1, 'every row must have the same length'
out = []
for y, row in enumerate(rows):
    out.append(''.join('X' if y == 0 and ch == '-' else MAP.get(ch, ch) for ch in row))
DST.write_text('\n'.join(out) + '\n', newline='\n')
flat = ''.join(rows)
print('size: %d x %d' % (len(rows[0]), len(rows)))
for ch, want in EXPECTED.items():
    got = flat.count(ch)
    print('%s: %d%s' % (ch, got, '' if got == want else '   <-- guide says %d' % want))
