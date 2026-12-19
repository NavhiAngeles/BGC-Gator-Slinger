class_name HurtBox
extends Area3D

signal hit_received(damage: int, is_headshot: bool, knockback_dir: Vector3)

@export var is_headshot: bool = false
@export var damage_multiplier: float = 1.0


func apply_hit(base_damage: int, knockback_dir: Vector3) -> void:
	var final_damage: int = int(roundi(float(base_damage) * damage_multiplier))
	hit_received.emit(final_damage, is_headshot, knockback_dir)
