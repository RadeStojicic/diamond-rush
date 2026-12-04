class_name DebugGrid
extends Node2D
## F1 overlay: cell outlines and "x,y" coordinates for the cells on screen.

const FONT_SIZE := 11

## Visible part of the level in pixels; redraws when it changes.
var view_rect := Rect2():
	set(value):
		if value != view_rect:
			view_rect = value
			queue_redraw()
## Level size in cells.
var level_cells := Vector2i.ZERO


func _draw() -> void:
	var t := float(Consts.TILE)
	var font := ThemeDB.fallback_font
	var first := Vector2i((view_rect.position / t).floor()).max(Vector2i.ZERO)
	var last := Vector2i((view_rect.end / t).ceil()).min(level_cells)
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var top_left := Vector2(x, y) * t
			draw_rect(Rect2(top_left, Vector2(t, t)), Color(1, 1, 1, 0.12), false, 1.0)
			draw_string(font, top_left + Vector2(3, 12), "%d,%d" % [x, y],
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(1, 1, 1, 0.75))
