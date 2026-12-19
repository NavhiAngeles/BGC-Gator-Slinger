class_name PauseMenu
extends ColorRect

const MAIN_MENU_PATH: String = "res://ui/main_menu.tscn"

@onready var pause_card: PanelContainer = %PauseCard
@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var restart_button: Button = %RestartButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var settings_panel: SettingsPanel = %PauseSettingsPanel

var _player_dead: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	settings_panel.visible = false

	resume_button.pressed.connect(_on_resume_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	settings_panel.closed.connect(_on_settings_closed)
	GameEvents.player_died.connect(_on_player_died)


func _unhandled_input(event: InputEvent) -> void:
	if _player_dead:
		return
	if event.is_action_pressed("ui_cancel"):
		if visible and settings_panel.visible:
			_on_settings_closed()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	pause_card.visible = paused
	settings_panel.visible = false
	GameEvents.pause_toggled.emit(paused)


func _on_resume_pressed() -> void:
	set_paused(false)


func _on_settings_pressed() -> void:
	settings_panel.refresh_from_save()
	pause_card.visible = false
	settings_panel.visible = true


func _on_settings_closed() -> void:
	settings_panel.visible = false
	pause_card.visible = true


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _on_player_died() -> void:
	_player_dead = true
	if get_tree().paused:
		set_paused(false)
