# Abandoned camp (room 1) - built from blocks

8 x 4 cells on the area marked in red. Every cell is a normal 96 x 96 block.

    Z T T 2 Z T Z Z
    Z S R F D V K Z
    Z P O O K O P Z
    Z Z Z Z Z Z Z Z

Z = wall (normal wall tiles) | T = tiles/wall_tally_1 / wall_tally_2 (alternate) | 2 = tiles/wall_2006
O = floor only | S = objects/camp_column_standing | R = objects/camp_backpack | F = objects/camp_lantern
D = objects/camp_diary | V = objects/camp_campfire_cold | K = objects/camp_rubble
P = objects/camp_column_fallen (the right one with flip_h = true)

Rules:
- Z, T and 2 are walls. S, R, F, D, V, K, P and O cells get the floor tile with the object drawn on top.
- ALL 32 cells are solid: the player can never enter the camp (the wall ring closes it). Objects never move, fall or roll; boulders treat them like walls.
- See camp_layout_preview.png for the result.
