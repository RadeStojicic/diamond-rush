"""Room 1 from the Developer guide: converts the designer's map (levels/tools/room1_guide_map.txt,
letters as in the guide) into our level format (contract 7.5 + additions) and prints a summary.

Run from the project folder:  python levels/tools/convert_guide_map.py
Chambers, plate, water, friend snake script and wall messages live in levels/room1.json.

Guide letter -> our letter:
  S hostile snake -> E      G stone door -> Q      c snake crack -> K
  C main chest    -> B      N message wall -> #  (positions in room1.json "messages")
  '-' in row 0 (the exit under the gate) -> X
  H hidden chest, F friend snake, R plate, # . - O * P stay as they are.
"""
import pathlib
SRC = pathlib.Path('levels/tools/room1_guide_map.txt')
DST = pathlib.Path('levels/room1.txt')
MAP = {'S': 'E', 'G': 'Q', 'c': 'K', 'C': 'B', 'N': '#'}

rows = SRC.read_text().split('\n')
rows = [r for r in rows if r]
assert len({len(r) for r in rows}) == 1, 'every row must have the same length'
out, notes = [], []
for y, row in enumerate(rows):
    line = ''
    for x, ch in enumerate(row):
        if ch == 'N':
            notes.append((x, y))
        if y == 0 and ch == '-':
            line += 'X'
        else:
            line += MAP.get(ch, ch)
    out.append(line)
DST.write_text('\n'.join(out) + '\n', newline='\n')
flat = ''.join(rows)
print('size: %d x %d' % (len(rows[0]), len(rows)))
print('fragments: %d, boulders: %d, snakes: %d' % (flat.count('*'), flat.count('O'), flat.count('S')))
print('message walls (check room1.json):', notes)
