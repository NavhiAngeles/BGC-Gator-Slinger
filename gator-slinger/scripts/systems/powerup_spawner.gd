class_name PowerUpSpawner
extends Node3D

@export var powerup_scene: PackedScene
@export var max_active_powerups: int = 3
@export var spawn_interval: float = 28.0

var _spawn_points: Array[Marker3D] = []
var _active_powerups: Array[PowerUp] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _timer: Timer


func _ready() -> void:
	_rng.randomize()
	for child: Node in get_children():
		if child is Marker3D:
			_spawn_points.append(child as Marker3D)

	_timer = Timer.new()
	_timer.wait_time = spawn_interval
	_timer.one_shot = false
	_timer.timeout.connect(_on_spawn_timer)
	add_child(_timer)
	_timer.start()

	call_deferred("spawn_random_powerup")


func spawn_random_powerup() -> void:
	_prune_active()
	if powerup_scene == null or _spawn_points.is_empty() or _active_powerups.size() >= max_active_powerups:
		return

	var free_points: Array[Marker3D] = []
	for pt: Marker3D in _spawn_points:
		var occupied: bool = false
		for p: PowerUp in _active_powerups:
			if p.global_position.distance_to(pt.global_position) < 2.0:
				occupied = true
				break
		if not occupied:
			free_points.append(pt)

	if free_points.is_empty():
		return

	var chosen_point: Marker3D = free_points[_rng.randi_range(0, free_points.size() - 1)]
	var powerup: PowerUp = powerup_scene.instantiate() as PowerUp
	if powerup == null:
		return

	var types: Array[PowerUp.Type] = [
		PowerUp.Type.GOLDEN_ROCK,
		PowerUp.Type.ROCK_BUNDLE,
		PowerUp.Type.SPEED_BOOST,
	]
	powerup.powerup_type = types[_rng.randi_range(0, types.size() - 1)]

	var spawn_parent: Node = get_tree().current_scene
	if spawn_parent == null:
		spawn_parent = get_parent()
	spawn_parent.add_child(powerup)
	powerup.global_position = chosen_point.global_position
	powerup.collected.connect(_on_powerup_collected)
	_active_powerups.append(powerup)


func _on_spawn_timer() -> void:
	spawn_random_powerup()


func on_wave_cleared(_wave: int) -> void:
	spawn_random_powerup()


func _on_powerup_collected(powerup: PowerUp) -> void:
	_active_powerups.erase(powerup)


func _prune_active() -> void:
	for i: int in range(_active_powerups.size() - 1, -1, -1):
		if not is_instance_valid(_active_powerups[i]):
			_active_powerups.remove_at(i)
