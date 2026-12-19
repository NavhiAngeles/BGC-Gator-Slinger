class_name RockSpawner
extends Node3D

@export var rock_scene: PackedScene
@export var rock_count: int = 15
@export var spawn_area_half_size: Vector2 = Vector2(22.0, 22.0)
@export var min_distance_from_origin: float = 3.0
@export var spawn_height: float = 0.6

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	spawn_rocks()


func spawn_rocks() -> void:
	if rock_scene == null:
		push_warning("RockSpawner has no rock_scene assigned.")
		return

	for i: int in range(rock_count):
		var rock: Rock = rock_scene.instantiate() as Rock
		if rock == null:
			continue
		add_child(rock)
		rock.global_position = _pick_spawn_position()
		rock.rotation = Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU)
		)


func _pick_spawn_position() -> Vector3:
	for _attempt: int in range(30):
		var x: float = _rng.randf_range(-spawn_area_half_size.x, spawn_area_half_size.x)
		var z: float = _rng.randf_range(-spawn_area_half_size.y, spawn_area_half_size.y)
		if Vector2(x, z).length() < min_distance_from_origin:
			continue
		# Avoid spawning inside TestWall (0, 2, -8, size 6x4x1) or TestLedge (5, 0.5, -4, size 3x1x3)
		if absf(x) < 3.6 and z > -9.1 and z < -6.9:
			continue
		if x > 3.0 and x < 7.0 and z > -6.0 and z < -2.0:
			continue
		return Vector3(x, spawn_height, z)
	return Vector3(min_distance_from_origin, spawn_height, 0.0)
