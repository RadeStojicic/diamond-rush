extends Node
## Grid helpers (contract 7.6).

const DIRS := { "up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0) }


## Rotates a cell when an n×n room turns 90°. In Godot (y down) positive rotation = clockwise.
func rotate_cell(c: Vector2i, clockwise: bool, n: int = Consts.N) -> Vector2i:
	return Vector2i(n - 1 - c.y, c.x) if clockwise else Vector2i(c.y, n - 1 - c.x)


## Rotates a cell inside a square chamber of `size` cells whose top-left cell is `origin`.
## Added for rotation chambers in a large level; rotate_cell() above is unchanged.
func rotate_cell_in(c: Vector2i, clockwise: bool, origin: Vector2i, size: int) -> Vector2i:
	return rotate_cell(c - origin, clockwise, size) + origin
