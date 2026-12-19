extends Node

const SAVE_PATH: String = "user://savegame.cfg"

var high_score: int = 0
var mouse_sensitivity: float = 0.0025
var master_volume: float = 0.85
var fov: float = 75.0
var fullscreen: bool = false


func _ready() -> void:
	load_data()
	apply_audio_settings()


func load_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SAVE_PATH)
	if err != OK:
		return

	high_score = int(cfg.get_value("scores", "high_score", 0))
	mouse_sensitivity = clampf(float(cfg.get_value("settings", "mouse_sensitivity", 0.0025)), 0.0005, 0.008)
	master_volume = clampf(float(cfg.get_value("settings", "master_volume", 0.85)), 0.0, 1.0)
	fov = clampf(float(cfg.get_value("settings", "fov", 75.0)), 60.0, 100.0)
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))


func save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("scores", "high_score", high_score)
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.save(SAVE_PATH)


func submit_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		save_data()
		return true
	return false


func update_settings(new_sensitivity: float, new_volume: float, new_fov: float) -> void:
	mouse_sensitivity = clampf(new_sensitivity, 0.0005, 0.008)
	master_volume = clampf(new_volume, 0.0, 1.0)
	fov = clampf(new_fov, 60.0, 100.0)
	apply_audio_settings()
	save_data()
	GameEvents.settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	save_data()


func apply_audio_settings() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	if master_volume <= 0.001:
		AudioServer.set_bus_mute(master_idx, true)
	else:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(master_volume))
