extends Node

const BASE_WIDTH: float = 1280.0
const BASE_HEIGHT: float = 720.0

var is_fullscreen: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(_on_viewport_size_changed)
	call_deferred("_apply_initial_display")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_F11 or (key_event.keycode == KEY_ENTER and key_event.alt_pressed):
				set_fullscreen(not is_fullscreen)
				SaveManager.set_fullscreen(is_fullscreen)
				get_viewport().set_input_as_handled()


func set_fullscreen(enabled: bool) -> void:
	is_fullscreen = enabled
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	call_deferred("_update_responsive_scale")


func apply_safe_margins(margin_container: MarginContainer, base_padding: int = 20) -> void:
	if margin_container == null:
		return
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()

	var extra_left: int = 0
	var extra_top: int = 0
	var extra_right: int = 0
	var extra_bottom: int = 0

	if win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var screen_pos: Vector2i = DisplayServer.window_get_position()
		extra_left = maxi(safe.position.x - screen_pos.x, 0)
		extra_top = maxi(safe.position.y - screen_pos.y, 0)
		extra_right = maxi((screen_pos.x + win_size.x) - (safe.position.x + safe.size.x), 0)
		extra_bottom = maxi((screen_pos.y + win_size.y) - (safe.position.y + safe.size.y), 0)

	# Cap extra insets so desktop taskbars never push HUD far inward
	extra_left = mini(extra_left, 64)
	extra_top = mini(extra_top, 48)
	extra_right = mini(extra_right, 64)
	extra_bottom = mini(extra_bottom, 48)

	margin_container.add_theme_constant_override("margin_left", base_padding + extra_left)
	margin_container.add_theme_constant_override("margin_top", base_padding + extra_top)
	margin_container.add_theme_constant_override("margin_right", base_padding + extra_right)
	margin_container.add_theme_constant_override("margin_bottom", base_padding + 8 + extra_bottom)


func _apply_initial_display() -> void:
	is_fullscreen = SaveManager.fullscreen
	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	_update_responsive_scale()


func _on_viewport_size_changed() -> void:
	_update_responsive_scale()


func _update_responsive_scale() -> void:
	var root_win: Window = get_tree().root
	if root_win == null:
		return
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return

	var aspect: float = float(win_size.x) / float(win_size.y)
	# Scale UI gracefully down on very narrow/portrait or tiny screens so panels never overlap
	var scale_factor: float = 1.0
	if aspect < 1.25:
		scale_factor = clampf(aspect / 1.35, 0.72, 1.0)
	elif win_size.x < 960 or win_size.y < 540:
		scale_factor = clampf(minf(float(win_size.x) / BASE_WIDTH, float(win_size.y) / BASE_HEIGHT), 0.78, 1.0)

	root_win.content_scale_factor = scale_factor
	GameEvents.viewport_resized.emit(win_size)
