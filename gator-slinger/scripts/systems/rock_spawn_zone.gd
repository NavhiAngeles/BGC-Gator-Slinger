class_name RockSpawnZone
extends Node3D

@export var zone_size: Vector2 = Vector2(7.0, 5.0)
@export var spawn_height: float = 0.55
@export var min_center_clearance: float = 0.0


func get_random_point(rng: RandomNumberGenerator) -> Vector3:
	var half: Vector2 = zone_size * 0.5
	for _attempt: int in range(16):
		var lx: float = rng.randf_range(-half.x, half.x)
		var lz: float = rng.randf_range(-half.y, half.y)
		if min_center_clearance > 0.0 and Vector2(lx, lz).length() < min_center_clearance:
			continue
		return to_global(Vector3(lx, spawn_height, lz))
	return to_global(Vector3(min_center_clearance, spawn_height, 0.0))
