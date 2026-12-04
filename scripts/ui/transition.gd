extends ColorRect
## Full-screen fade used between screens and rooms. Owner: Developer B.
## Usage: `await transition.fade_out()`, change the scene/room, `await transition.fade_in()`.

const DEFAULT_TIME := 0.5

var _tween: Tween


func _ready() -> void:
	color = Color.BLACK
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func is_covering() -> bool:
	return modulate.a > 0.01


## Fades to black; blocks clicks while covered.
func fade_out(time: float = DEFAULT_TIME) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade(1.0, time)


func fade_in(time: float = DEFAULT_TIME) -> void:
	await _fade(0.0, time)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _fade(to: float, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, time)
	await _tween.finished
