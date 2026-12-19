class_name RockZoneManager
extends Node3D

signal rocks_replenished(spawned_count: int, total_world_rocks: int)

@export var rock_scene: PackedScene
@export var max_world_rocks: int = 24
@export var initial_rock_count: int = 18
@export var refill_interval: float = 60.0
@export var rocks_per_refill: int = 8

var _zones: Array[RockSpawnZone] = []
var _tracked_rocks: Array[Rock] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _refill_timer: Timer


func _ready() -> void:
	_rng.randomize()
	for child: Node in get_children():
		if child is RockSpawnZone:
			_zones.append(child as RockSpawnZone)

	_refill_timer = Timer.new()
	_refill_timer.wait_time = refill_interval
	_refill_timer.one_shot = false
	_refill_timer.timeout.connect(_on_refill_timeout)
	add_child(_refill_timer)
	_refill_timer.start()

	call_deferred("_spawn_initial_rocks")


func _spawn_initial_rocks() -> void:
	_spawn_up_to(mini(initial_rock_count, max_world_rocks))


func _on_refill_timeout() -> void:
	_prune_tracked_rocks()
	if _tracked_rocks.size() >= max_world_rocks:
		return
	var deficit: int = max_world_rocks - _tracked_rocks.size()
	_spawn_up_to(mini(rocks_per_refill, deficit))


func on_wave_cleared(_wave: int) -> void:
	_prune_tracked_rocks()
	if _tracked_rocks.size() >= max_world_rocks:
		return
	var deficit: int = max_world_rocks - _tracked_rocks.size()
	_spawn_up_to(mini(4, deficit))


func _spawn_up_to(count: int) -> void:
	if rock_scene == null or _zones.is_empty() or count <= 0:
		return

	var spawned: int = 0
	var spawn_parent: Node = get_tree().current_scene
	if spawn_parent == null:
		spawn_parent = get_parent()

	for i: int in range(count):
		_prune_tracked_rocks()
		if _tracked_rocks.size() >= max_world_rocks:
			break

		var zone: RockSpawnZone = _zones[_rng.randi_range(0, _zones.size() - 1)]
		var rock: Rock = rock_scene.instantiate() as Rock
		if rock == null:
			continue

		spawn_parent.add_child(rock)
		rock.global_position = zone.get_random_point(_rng)
		rock.rotation = Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU)
		)
		_tracked_rocks.append(rock)
		spawned += 1

	if spawned > 0:
		rocks_replenished.emit(spawned, _tracked_rocks.size())


func _prune_tracked_rocks() -> void:
	for i: int in range(_tracked_rocks.size() - 1, -1, -1):
		if not is_instance_valid(_tracked_rocks[i]):
			_tracked_rocks.remove_at(i)
