class_name TrafficLoop
extends Path3D

const CAR_MODELS: Array[PackedScene] = [
	preload("res://assets/models/vehicles/taxi.glb"),
	preload("res://assets/models/vehicles/sedan_a.glb"),
	preload("res://assets/models/vehicles/suv.glb"),
	preload("res://assets/models/vehicles/sedan_b.glb"),
]

@export var car_count: int = 3
@export var cruise_speed: float = 7.5
@export var reverse_direction: bool = false
@export var brake_distance: float = 5.5

var _cars: Array[Dictionary] = []
var _headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _night_factor: float = 0.0


func _ready() -> void:
	if curve == null or curve.get_baked_length() <= 1.0:
		return

	_setup_shared_light_materials()
	_spawn_traffic_cars()
	GameEvents.time_of_day_changed.connect(_on_time_of_day_changed)


func _physics_process(delta: float) -> void:
	var path_len: float = curve.get_baked_length()
	if path_len <= 1.0:
		return

	var dir_sign: float = -1.0 if reverse_direction else 1.0
	for car_data: Dictionary in _cars:
		var follower: PathFollow3D = car_data["follower"] as PathFollow3D
		var ray: RayCast3D = car_data["ray"] as RayCast3D
		var current_speed: float = float(car_data["speed"])

		var target_speed: float = cruise_speed
		if ray.is_colliding():
			target_speed = 0.0

		current_speed = lerpf(current_speed, target_speed, clampf(6.0 * delta, 0.0, 1.0))
		car_data["speed"] = current_speed
		follower.progress = fposmod(follower.progress + dir_sign * current_speed * delta, path_len)


func _spawn_traffic_cars() -> void:
	var path_len: float = curve.get_baked_length()
	var spacing: float = path_len / float(maxi(car_count, 1))

	for i: int in range(car_count):
		var follower: PathFollow3D = PathFollow3D.new()
		follower.name = "TrafficCar_%d" % i
		follower.loop = true
		follower.rotation_mode = PathFollow3D.ROTATION_Y
		add_child(follower)
		follower.progress = float(i) * spacing

		var car_root: Node3D = Node3D.new()
		if reverse_direction:
			car_root.rotation.y = PI
		follower.add_child(car_root)

		var model_scene: PackedScene = CAR_MODELS[(i + (2 if reverse_direction else 0)) % CAR_MODELS.size()]
		var car_model: Node3D = model_scene.instantiate() as Node3D
		if car_model != null:
			# Quaternius vehicles face +Z; rotate 180 deg to align with -Z travel direction
			car_model.rotation.y = PI
			car_root.add_child(car_model)

		# Subtle emissive headlight & taillight glow pads
		_add_box(car_root, Vector3(0.28, 0.14, 0.06), Vector3(-0.6, 0.56, -2.06), _headlight_mat)
		_add_box(car_root, Vector3(0.28, 0.14, 0.06), Vector3(0.6, 0.56, -2.06), _headlight_mat)
		_add_box(car_root, Vector3(0.3, 0.14, 0.06), Vector3(-0.6, 0.6, 2.06), _taillight_mat)
		_add_box(car_root, Vector3(0.3, 0.14, 0.06), Vector3(0.6, 0.6, 2.06), _taillight_mat)

		var ray: RayCast3D = RayCast3D.new()
		ray.position = Vector3(0.0, 0.65, -2.2)
		ray.target_position = Vector3(0.0, 0.0, -brake_distance)
		# Yield for Player (Layer 2) and Gators (Layer 5)
		ray.collision_mask = 18
		car_root.add_child(ray)

		_cars.append({
			"follower": follower,
			"ray": ray,
			"speed": cruise_speed,
		})


func _setup_shared_light_materials() -> void:
	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.albedo_color = Color(1.0, 0.97, 0.86)
	_headlight_mat.emission_enabled = true
	_headlight_mat.emission = Color(1.0, 0.95, 0.8)
	_headlight_mat.emission_energy_multiplier = 0.6

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.95, 0.16, 0.16)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.12, 0.12)
	_taillight_mat.emission_energy_multiplier = 0.8


func _on_time_of_day_changed(_hour: float, night_factor: float) -> void:
	if absf(night_factor - _night_factor) < 0.01:
		return
	_night_factor = night_factor
	_headlight_mat.emission_energy_multiplier = lerpf(0.5, 3.2, _night_factor)
	_taillight_mat.emission_energy_multiplier = lerpf(0.7, 2.6, _night_factor)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = mat
	inst.mesh = box
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
