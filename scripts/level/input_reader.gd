class_name InputReader
extends RefCounted
## Turns direction key presses/releases into one SimInput per tick.
## Event driven, so a quick tap between two ticks is not lost. Of the held keys,
## the one pressed last wins (pressing up while holding right goes up; releasing up goes right again).

const ACTIONS: Dictionary[StringName, Vector2i] = {
	&"move_up": Vector2i(0, -1),
	&"move_down": Vector2i(0, 1),
	&"move_left": Vector2i(-1, 0),
	&"move_right": Vector2i(1, 0),
}

## Held directions, oldest press first.
var _held: Array[Vector2i] = []
var _pressed := Vector2i.ZERO


## Feeds an input event; returns true if it was a direction key (pressed or released).
func handle_event(event: InputEvent) -> bool:
	for action: StringName in ACTIONS:
		if event.is_action_pressed(action, false):
			press(ACTIONS[action])
			return true
		if event.is_action_released(action):
			release(ACTIONS[action])
			return true
	return false


func press(dir: Vector2i) -> void:
	_held.erase(dir)
	_held.append(dir)
	_pressed = dir


func release(dir: Vector2i) -> void:
	_held.erase(dir)


## Input for the next tick. The tap memory is cleared by reading.
func read() -> SimInput:
	var input := SimInput.new(_held.back() if not _held.is_empty() else Vector2i.ZERO, _pressed)
	_pressed = Vector2i.ZERO
	return input


## Forgets keys that are no longer down (release events can be missed while the game is paused
## or the window loses focus). `is_down` is called with an action name.
func drop_released(is_down: Callable) -> void:
	for action: StringName in ACTIONS:
		if not is_down.call(action):
			_held.erase(ACTIONS[action])


func clear() -> void:
	_held.clear()
	_pressed = Vector2i.ZERO
