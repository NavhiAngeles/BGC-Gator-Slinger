extends Node

@export_group("Ambience")
@export var ambient_city_stream: AudioStream
@export var ambient_volume_db: float = -8.0

@export_group("SFX Placeholder Slots")
@export var footstep_stream: AudioStream
@export var rock_throw_stream: AudioStream
@export var slingshot_draw_stream: AudioStream
@export var slingshot_twang_stream: AudioStream
@export var hit_thud_stream: AudioStream
@export var gator_growl_stream: AudioStream
@export var gator_hiss_stream: AudioStream
@export var rock_pickup_stream: AudioStream
@export var player_hurt_stream: AudioStream
@export var mode_switch_stream: AudioStream
@export var empty_click_stream: AudioStream
@export var powerup_pickup_stream: AudioStream
@export var wave_start_stream: AudioStream
@export var gator_jailed_stream: AudioStream

@export_group("Pool Settings")
@export var pool_size_3d: int = 16
@export var pool_size_2d: int = 6
@export var debug_log_missing_streams: bool = false

var _ambient_player: AudioStreamPlayer
var _players_3d: Array[AudioStreamPlayer3D] = []
var _players_2d: Array[AudioStreamPlayer] = []
var _next_3d_idx: int = 0
var _next_2d_idx: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _logged_missing: Dictionary = {}


func _ready() -> void:
	_rng.randomize()

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientCityPlayer"
	_ambient_player.volume_db = ambient_volume_db
	add_child(_ambient_player)

	for i: int in range(pool_size_3d):
		var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3d.name = "SFX3D_%d" % i
		p3d.max_distance = 45.0
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3d)
		_players_3d.append(p3d)

	for i: int in range(pool_size_2d):
		var p2d: AudioStreamPlayer = AudioStreamPlayer.new()
		p2d.name = "SFX2D_%d" % i
		add_child(p2d)
		_players_2d.append(p2d)

	start_ambient_city()


func start_ambient_city() -> void:
	if ambient_city_stream == null:
		return
	if _ambient_player.stream != ambient_city_stream:
		_ambient_player.stream = ambient_city_stream
	_ambient_player.volume_db = ambient_volume_db
	if not _ambient_player.playing:
		_ambient_player.play()


func stop_ambient_city() -> void:
	_ambient_player.stop()


func play_sfx(
	sfx_name: String,
	world_position: Vector3 = Vector3.ZERO,
	pitch_variance: float = 0.08,
	volume_db: float = 0.0
) -> void:
	var stream: AudioStream = _resolve_stream(sfx_name)
	if stream == null:
		if debug_log_missing_streams and not _logged_missing.has(sfx_name):
			_logged_missing[sfx_name] = true
			print("[AudioManager] Placeholder SFX triggered (assign stream in audio_manager.tscn): ", sfx_name)
		return

	var pitch: float = 1.0 + _rng.randf_range(-pitch_variance, pitch_variance)

	if world_position != Vector3.ZERO and not _players_3d.is_empty():
		var player_3d: AudioStreamPlayer3D = _get_available_3d_player()
		player_3d.global_position = world_position
		player_3d.stream = stream
		player_3d.volume_db = volume_db
		player_3d.pitch_scale = pitch
		player_3d.play()
	elif not _players_2d.is_empty():
		var player_2d: AudioStreamPlayer = _get_available_2d_player()
		player_2d.stream = stream
		player_2d.volume_db = volume_db
		player_2d.pitch_scale = pitch
		player_2d.play()


func _resolve_stream(sfx_name: String) -> AudioStream:
	match sfx_name:
		"footstep":
			return footstep_stream
		"rock_throw":
			return rock_throw_stream
		"slingshot_draw":
			return slingshot_draw_stream
		"slingshot_twang":
			return slingshot_twang_stream
		"hit_thud":
			return hit_thud_stream
		"gator_growl":
			return gator_growl_stream
		"gator_hiss":
			return gator_hiss_stream
		"rock_pickup":
			return rock_pickup_stream
		"player_hurt":
			return player_hurt_stream
		"mode_switch":
			return mode_switch_stream
		"empty_click":
			return empty_click_stream
		"powerup_pickup":
			return powerup_pickup_stream
		"wave_start":
			return wave_start_stream
		"gator_jailed":
			return gator_jailed_stream
		_:
			return null


func _get_available_3d_player() -> AudioStreamPlayer3D:
	for p: AudioStreamPlayer3D in _players_3d:
		if not p.playing:
			return p
	var p: AudioStreamPlayer3D = _players_3d[_next_3d_idx]
	_next_3d_idx = (_next_3d_idx + 1) % _players_3d.size()
	return p


func _get_available_2d_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _players_2d:
		if not p.playing:
			return p
	var p: AudioStreamPlayer = _players_2d[_next_2d_idx]
	_next_2d_idx = (_next_2d_idx + 1) % _players_2d.size()
	return p
