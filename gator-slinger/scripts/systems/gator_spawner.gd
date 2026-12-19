class_name GatorSpawner
extends Node3D

signal gator_spawned(gator: Gator)
signal gator_defeated(gator: Gator)
signal wave_started(wave: int, total_gators: int)
signal wave_cleared(wave: int)

@export var gator_scene: PackedScene
@export var max_alive_gators: int = 6
@export var initial_spawn_count: int = 4
@export var respawn_delay: float = 2.5
@export var min_spawn_distance: float = 12.0

@export_group("Wave System")
@export var wave_mode: bool = false
@export var base_wave_gators: int = 3
@export var gators_added_per_wave: int = 2
@export var speed_increase_per_wave: float = 0.1
@export var max_speed_multiplier: float = 1.85
@export var wave_break_duration: float = 5.0
@export var wave_spawn_interval: float = 1.2

var current_wave: int = 0
var _spawn_points: Array[Marker3D] = []
var _alive_gators: Array[Gator] = []
var _unjailed_ko_gators: Array[Gator] = []
var _pending_respawns: int = 0
var _to_spawn_in_wave: int = 0
var _break_timer: float = 0.0
var _in_break: bool = false
var _wave_spawn_cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for child: Node in get_children():
		if child is Marker3D:
			_spawn_points.append(child as Marker3D)

	GameEvents.gator_jailed.connect(_on_gator_jailed)
	call_deferred("_begin_spawning")


func _process(delta: float) -> void:
	if not wave_mode:
		return

	if _in_break:
		_break_timer = maxf(_break_timer - delta, 0.0)
		GameEvents.wave_changed.emit(current_wave, 0, 0, _break_timer)
		if _break_timer <= 0.0:
			_in_break = false
			_start_next_wave()
		return

	if _to_spawn_in_wave > 0 and _alive_gators.size() < max_alive_gators:
		_wave_spawn_cooldown -= delta
		if _wave_spawn_cooldown <= 0.0:
			if _spawn_gator(true):
				_to_spawn_in_wave -= 1
				_wave_spawn_cooldown = wave_spawn_interval
				_broadcast_wave_status()


func _begin_spawning() -> void:
	# Wait two physics frames so deferred procedural geometry and NavigationRegion3D are baked and synced.
	await get_tree().physics_frame
	await get_tree().physics_frame

	if wave_mode:
		_start_next_wave()
	else:
		var count: int = mini(initial_spawn_count, max_alive_gators)
		for i: int in range(count):
			_spawn_gator(i < _spawn_points.size())


func _start_next_wave() -> void:
	current_wave += 1
	var total_for_wave: int = base_wave_gators + (current_wave - 1) * gators_added_per_wave
	_to_spawn_in_wave = total_for_wave
	_unjailed_ko_gators.clear()
	_wave_spawn_cooldown = 0.0

	var initial_batch: int = mini(_to_spawn_in_wave, mini(max_alive_gators, 4))
	for _i: int in range(initial_batch):
		if _spawn_gator(true):
			_to_spawn_in_wave -= 1

	AudioManager.play_sfx("wave_start", Vector3.ZERO, 0.04)
	wave_started.emit(current_wave, total_for_wave)
	GameEvents.wave_started.emit(current_wave, total_for_wave)
	_broadcast_wave_status()
	GameEvents.wave_banner_requested.emit(
		"WAVE %d" % current_wave,
		"Defeat & jail %d Bow-Tie Gators!" % total_for_wave
	)


func _spawn_gator(allow_visible_fallback: bool = false) -> bool:
	if gator_scene == null or _spawn_points.is_empty():
		return false
	if _alive_gators.size() >= max_alive_gators:
		return false

	var spawn_marker: Marker3D = _pick_spawn_marker(allow_visible_fallback)
	if spawn_marker == null:
		if not wave_mode:
			_schedule_respawn()
		return false

	var gator: Gator = gator_scene.instantiate() as Gator
	if gator == null:
		return false

	var parent_node: Node = get_tree().current_scene
	if parent_node == null:
		parent_node = get_parent()
	parent_node.add_child(gator)

	var offset: Vector3 = Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5))
	gator.global_position = spawn_marker.global_position + offset
	gator.rotation.y = _rng.randf_range(0.0, TAU)

	if wave_mode and current_wave > 1:
		var speed_mult: float = minf(1.0 + float(current_wave - 1) * speed_increase_per_wave, max_speed_multiplier)
		gator.apply_wave_scaling(speed_mult)

	gator.died.connect(_on_gator_died)
	gator.knocked_out.connect(_on_gator_knocked_out)

	_alive_gators.append(gator)
	gator_spawned.emit(gator)
	return true


func _pick_spawn_marker(allow_visible_fallback: bool) -> Marker3D:
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	var camera: Camera3D = get_viewport().get_camera_3d()

	var hidden_far: Array[Marker3D] = []
	var hidden_any: Array[Marker3D] = []
	var far_any: Array[Marker3D] = []

	for marker: Marker3D in _spawn_points:
		var pos: Vector3 = marker.global_position
		var is_far: bool = player == null or pos.distance_to(player.global_position) >= min_spawn_distance
		var is_out_of_view: bool = _is_out_of_camera_view(pos, camera)

		if is_out_of_view and is_far:
			hidden_far.append(marker)
		if is_out_of_view:
			hidden_any.append(marker)
		if is_far:
			far_any.append(marker)

	if not hidden_far.is_empty():
		return hidden_far[_rng.randi_range(0, hidden_far.size() - 1)]
	if not hidden_any.is_empty():
		return hidden_any[_rng.randi_range(0, hidden_any.size() - 1)]
	if allow_visible_fallback and not far_any.is_empty():
		return far_any[_rng.randi_range(0, far_any.size() - 1)]
	if allow_visible_fallback:
		return _spawn_points[_rng.randi_range(0, _spawn_points.size() - 1)]
	return null


func _is_out_of_camera_view(world_pos: Vector3, camera: Camera3D) -> bool:
	if camera == null:
		return true
	var to_point: Vector3 = world_pos - camera.global_position
	var cam_forward: Vector3 = -camera.global_basis.z
	if to_point.dot(cam_forward) <= 0.0:
		return true
	return not camera.is_position_in_frustum(world_pos)


func _on_gator_knocked_out(gator: Gator) -> void:
	_alive_gators.erase(gator)
	if not _unjailed_ko_gators.has(gator):
		_unjailed_ko_gators.append(gator)
	gator_defeated.emit(gator)

	if wave_mode:
		_broadcast_wave_status()
		if _alive_gators.is_empty() and _to_spawn_in_wave == 0 and not _unjailed_ko_gators.is_empty():
			GameEvents.wave_banner_requested.emit(
				"ALL GATORS DEFEATED!",
				"Pick up [E] and put all %d in the GATOR JAIL!" % _unjailed_ko_gators.size()
			)
	else:
		_schedule_respawn()


func _on_gator_jailed(gator_node: Node, _total_jailed: int) -> void:
	if gator_node is Gator:
		_unjailed_ko_gators.erase(gator_node as Gator)

	if wave_mode and not _in_break:
		_check_wave_complete()


func _on_gator_died(gator: Gator) -> void:
	_alive_gators.erase(gator)
	_unjailed_ko_gators.erase(gator)
	gator_defeated.emit(gator)

	if wave_mode:
		_check_wave_complete()
	else:
		_schedule_respawn()


func _check_wave_complete() -> void:
	if _alive_gators.is_empty() and _to_spawn_in_wave == 0 and _unjailed_ko_gators.is_empty():
		_in_break = true
		_break_timer = wave_break_duration
		wave_cleared.emit(current_wave)
		GameEvents.wave_changed.emit(current_wave, 0, 0, _break_timer)
		GameEvents.wave_banner_requested.emit(
			"WAVE %d CLEARED!" % current_wave,
			"All gators jailed! Next wave in %ds" % int(ceilf(wave_break_duration))
		)
	else:
		_broadcast_wave_status()


func _broadcast_wave_status() -> void:
	var active_left: int = _alive_gators.size() + _to_spawn_in_wave
	GameEvents.wave_changed.emit(current_wave, active_left, _unjailed_ko_gators.size(), 0.0)


func _schedule_respawn() -> void:
	if _alive_gators.size() + _pending_respawns >= max_alive_gators:
		return
	_pending_respawns += 1
	var timer: SceneTreeTimer = get_tree().create_timer(respawn_delay)
	timer.timeout.connect(_on_respawn_timeout)


func _on_respawn_timeout() -> void:
	_pending_respawns = maxi(_pending_respawns - 1, 0)
	if not is_inside_tree():
		return
	_spawn_gator(false)
