extends Node
## Window mode handling shared by every scene (menus and gameplay).
## The project starts fullscreen (project.godot); F11 toggles windowed mode.

const WINDOWED_SIZE := Vector2i(1280, 720)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must work while the game is paused


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(WINDOWED_SIZE)
		var screen_rect := DisplayServer.screen_get_usable_rect()
		DisplayServer.window_set_position(screen_rect.position + (screen_rect.size - WINDOWED_SIZE) / 2)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
