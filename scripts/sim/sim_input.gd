class_name SimInput
extends RefCounted
## Player input for one simulation tick (built by InputReader, or by hand in tests).

## Direction held right now (the last pressed of the held keys wins); ZERO = none.
var dir: Vector2i = Vector2i.ZERO
## Last direction pressed since the previous tick, even if already released (a quick tap); ZERO = none.
var pressed: Vector2i = Vector2i.ZERO


func _init(p_dir: Vector2i = Vector2i.ZERO, p_pressed: Vector2i = Vector2i.ZERO) -> void:
	dir = p_dir
	pressed = p_pressed
