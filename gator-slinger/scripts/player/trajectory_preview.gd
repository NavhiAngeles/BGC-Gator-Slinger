class_name TrajectoryPreview
extends Node3D

@export var dot_count: int = 22
@export var time_step: float = 0.055
@export var dot_radius: float = 0.045
@export var collision_mask: int = 17

var _dots: Array[MeshInstance3D] = []


func _ready() -> void:
	var dot_material: StandardMaterial3D = StandardMaterial3D.new()
	dot_material.albedo_color = Color(1.0, 0.94, 0.52, 0.9)
	dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var dot_mesh: SphereMesh = SphereMesh.new()
	dot_mesh.radius = dot_radius
	dot_mesh.height = dot_radius * 2.0
	dot_mesh.radial_segments = 8
	dot_mesh.rings = 4
	dot_mesh.material = dot_material

	for i: int in range(dot_count):
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = dot_mesh
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.top_level = true
		dot.visible = false
		var scale_factor: float = lerpf(1.0, 0.45, float(i) / float(maxi(dot_count - 1, 1)))
		dot.scale = Vector3.ONE * scale_factor
		add_child(dot)
		_dots.append(dot)


func show_trajectory(
	start_pos: Vector3,
	launch_velocity: Vector3,
	gravity: Vector3,
	exclude_rids: Array[RID]
) -> void:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var prev_pos: Vector3 = start_pos
	var hit_occurred: bool = false

	for i: int in range(_dots.size()):
		var dot: MeshInstance3D = _dots[i]
		if hit_occurred:
			dot.visible = false
			continue

		var t: float = float(i + 1) * time_step
		var next_pos: Vector3 = start_pos + launch_velocity * t + 0.5 * gravity * t * t

		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(prev_pos, next_pos, collision_mask)
		query.exclude = exclude_rids
		var result: Dictionary = space_state.intersect_ray(query)

		if not result.is_empty():
			dot.global_position = result["position"] as Vector3
			dot.visible = true
			hit_occurred = true
		else:
			dot.global_position = next_pos
			dot.visible = true
			prev_pos = next_pos


func hide_trajectory() -> void:
	for dot: MeshInstance3D in _dots:
		dot.visible = false
