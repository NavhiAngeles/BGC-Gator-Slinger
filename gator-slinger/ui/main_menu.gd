extends Control

const GAME_SCENE_PATH: String = "res://scenes/levels/bgc.tscn"

@onready var menu_card: PanelContainer = %MenuCard
@onready var high_score_label: Label = %HighScoreLabel
@onready var play_button: Button = %PlayButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var settings_panel: SettingsPanel = %SettingsPanel


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	play_button.pressed.connect(_on_play_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	settings_panel.closed.connect(_on_settings_closed)

	settings_panel.visible = false
	high_score_label.text = "High Score: %d" % SaveManager.high_score


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_settings_pressed() -> void:
	settings_panel.refresh_from_save()
	menu_card.visible = false
	settings_panel.visible = true


func _on_settings_closed() -> void:
	settings_panel.visible = false
	menu_card.visible = true


func _on_quit_pressed() -> void:
	get_tree().quit()
