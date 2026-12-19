@tool
class_name BGCBuildingGenerator
extends Node3D

const WINDOW_SHADER: Shader = preload("res://resources/shaders/skyscraper_windows.gdshader")
const LANDMARK_ROOF_GARDEN: PackedScene = preload("res://assets/models/city/building_roof_garden.glb")
const SKYSCRAPER_MODELS: Array[Dictionary] = [
	{
		"scene": preload("res://assets/models/city/skyscraper_a.glb"),
		"size": Vector3(1.24, 4.08, 1.24),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/skyscraper_b.glb"),
		"size": Vector3(2.04, 1.68, 1.24),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/skyscraper_c.glb"),
		"size": Vector3(0.97, 1.68, 0.84),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/skyscraper_d.glb"),
		"size": Vector3(6.72, 32.08, 10.26),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/skyscraper_e.glb"),
		"size": Vector3(1.24, 3.15, 1.24),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/skyscraper_f.glb"),
		"size": Vector3(1.24, 4.48, 1.24),
		"min_y": 0.0,
	},
	{
		"scene": preload("res://assets/models/city/apartment.glb"),
		"size": Vector3(10.32, 18.10, 5.79),
		"min_y": 0.0,
	},
]

@export var seed_value: int = 101:
	set(value):
		seed_value = value
		if is_inside_tree():
			generate_buildings()

@export var block_size: Vector2 = Vector2(20.0, 20.0):
	set(value):
		block_size = value
		if is_inside_tree():
			generate_buildings()

@export_range(1, 4, 1) var building_count: int = 2:
	set(value):
		building_count = value
		if is_inside_tree():
			generate_buildings()

@export var min_height: float = 18.0
@export var max_height: float = 46.0
@export var include_podium: bool = true

@export var facade_palette: Array[Color] = [
	Color(0.18, 0.25, 0.34, 1.0),
	Color(0.24, 0.28, 0.33, 1.0),
	Color(0.16, 0.3, 0.36, 1.0),
	Color(0.32, 0.31, 0.3, 1.0),
]

@export var glass_palette: Array[Color] = [
	Color(0.28, 0.56, 0.78, 1.0),
	Color(0.22, 0.62, 0.66, 1.0),
	Color(0.45, 0.64, 0.78, 1.0),
	Color(0.62, 0.56, 0.44, 1.0),
]

@export var randomize_now: bool = false:
	set(value):
		if value:
			seed_value = randi() % 100000
			randomize_now = false

var _window_materials: Array[Dictionary] = []
var _beacon_materials: Array[StandardMaterial3D] = []
var _last_night_factor: float = -1.0


func _ready() -> void:
	generate_buildings()
	if not Engine.is_editor_hint():
		GameEvents.time_of_day_changed.connect(_on_time_of_day_changed)


func generate_buildings() -> void:
	_window_materials.clear()
	_beacon_materials.clear()
	for child: Node in get_children():
		child.queue_free()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value

	var slots: Array[Rect2] = _compute_slots(building_count, block_size)
	for i: int in range(slots.size()):
		if i % 3 == 2:
			_build_glass_tower(slots[i], rng, i)
		else:
			_build_glb_skyscraper(slots[i], rng, i)


func _compute_slots(count: int, area: Vector2) -> Array[Rect2]:
	var half: Vector2 = area * 0.5
	var gap: float = 1.6
	match count:
		1:
			return [Rect2(-half, area)]
		2:
			if area.x >= area.y:
				var w: float = (area.x - gap) * 0.5
				return [
					Rect2(Vector2(-half.x, -half.y), Vector2(w, area.y)),
					Rect2(Vector2(gap * 0.5, -half.y), Vector2(w, area.y)),
				]
			var h: float = (area.y - gap) * 0.5
			return [
				Rect2(Vector2(-half.x, -half.y), Vector2(area.x, h)),
				Rect2(Vector2(-half.x, gap * 0.5), Vector2(area.x, h)),
			]
		3:
			var w3: float = (area.x - gap) * 0.5
			var h3: float = (area.y - gap) * 0.5
			return [
				Rect2(Vector2(-half.x, -half.y), Vector2(w3, area.y)),
				Rect2(Vector2(gap * 0.5, -half.y), Vector2(w3, h3)),
				Rect2(Vector2(gap * 0.5, gap * 0.5), Vector2(w3, h3)),
			]
		_:
			var w4: float = (area.x - gap) * 0.5
			var h4: float = (area.y - gap) * 0.5
			return [
				Rect2(Vector2(-half.x, -half.y), Vector2(w4, h4)),
				Rect2(Vector2(gap * 0.5, -half.y), Vector2(w4, h4)),
				Rect2(Vector2(-half.x, gap * 0.5), Vector2(w4, h4)),
				Rect2(Vector2(gap * 0.5, gap * 0.5), Vector2(w4, h4)),
			]


func _build_glb_skyscraper(slot: Rect2, rng: RandomNumberGenerator, index: int) -> void:
	var footprint_x: float = slot.size.x * rng.randf_range(0.84, 0.95)
	var footprint_z: float = slot.size.y * rng.randf_range(0.84, 0.95)
	var height: float = rng.randf_range(min_height, max_height)
	var center: Vector2 = slot.get_center()

	var entry: Dictionary
	if index == 0 and (seed_value == 505 or seed_value == 202):
		entry = {
			"scene": LANDMARK_ROOF_GARDEN,
			"size": Vector3(0.33, 0.83, 0.23),
			"min_y": -0.73,
		}
	else:
		entry = SKYSCRAPER_MODELS[(seed_value + index * 3) % SKYSCRAPER_MODELS.size()]

	var packed: PackedScene = entry["scene"] as PackedScene
	var base_size: Vector3 = entry["size"] as Vector3
	var min_y: float = float(entry["min_y"])

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TowerGLB_%d" % index
	body.position = Vector3(center.x, 0.0, center.y)
	add_child(body)

	var model: Node3D = packed.instantiate() as Node3D
	if model != null:
		var rot_steps: int = rng.randi_range(0, 3)
		var swap_xz: bool = (rot_steps % 2 == 1)
		var target_x: float = footprint_z if swap_xz else footprint_x
		var target_z: float = footprint_x if swap_xz else footprint_z
		var sy: float = height / maxf(base_size.y, 0.1)
		model.rotation.y = float(rot_steps) * PI * 0.5
		model.scale = Vector3(
			target_x / maxf(base_size.x, 0.1),
			sy,
			target_z / maxf(base_size.z, 0.1)
		)
		model.position.y = -min_y * sy
		body.add_child(model)

	# Subtle rooftop night accent ring so GLB skyscrapers also glow at night
	var beacon_mat: StandardMaterial3D = StandardMaterial3D.new()
	var warm: bool = rng.randf() > 0.3
	var glow_col: Color = Color(1.0, 0.85, 0.45) if warm else Color(0.45, 0.88, 1.0)
	beacon_mat.albedo_color = glow_col
	beacon_mat.emission_enabled = true
	beacon_mat.emission = glow_col
	beacon_mat.emission_energy_multiplier = 1.4 if Engine.is_editor_hint() else 0.15
	_beacon_materials.append(beacon_mat)

	var trim_mesh: BoxMesh = BoxMesh.new()
	trim_mesh.size = Vector3(footprint_x * 0.82, 0.32, footprint_z * 0.82)
	trim_mesh.material = beacon_mat
	var trim_inst: MeshInstance3D = MeshInstance3D.new()
	trim_inst.mesh = trim_mesh
	trim_inst.position.y = height - 0.6
	body.add_child(trim_inst)

	var col_shape: BoxShape3D = BoxShape3D.new()
	col_shape.size = Vector3(footprint_x, height, footprint_z)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = col_shape
	col.position.y = height * 0.5
	body.add_child(col)


func _build_glass_tower(slot: Rect2, rng: RandomNumberGenerator, index: int) -> void:
	var footprint_x: float = slot.size.x * rng.randf_range(0.84, 0.96)
	var footprint_z: float = slot.size.y * rng.randf_range(0.84, 0.96)
	var height: float = rng.randf_range(min_height, max_height)
	var center: Vector2 = slot.get_center()

	var facade: Color = facade_palette[rng.randi_range(0, facade_palette.size() - 1)]
	var glass: Color = glass_palette[rng.randi_range(0, glass_palette.size() - 1)]
	var warm_lights: bool = rng.randf() > 0.25
	var glow: Color = Color(1.0, 0.88, 0.62, 1.0) if warm_lights else Color(0.68, 0.9, 1.0, 1.0)

	var tower_mat: ShaderMaterial = ShaderMaterial.new()
	tower_mat.shader = WINDOW_SHADER
	tower_mat.set_shader_parameter("facade_color", facade)
	tower_mat.set_shader_parameter("glass_color", glass)
	tower_mat.set_shader_parameter("emission_color", glow)
	var night_emission: float = rng.randf_range(1.25, 1.95)
	tower_mat.set_shader_parameter("emission_strength", night_emission if Engine.is_editor_hint() else 0.15)
	tower_mat.set_shader_parameter("floor_height", rng.randf_range(2.8, 3.6))
	tower_mat.set_shader_parameter("window_width", rng.randf_range(1.9, 2.6))
	tower_mat.set_shader_parameter("lit_ratio", rng.randf_range(0.32, 0.55))
	tower_mat.set_shader_parameter("seed_offset", float(seed_value + index * 17))
	_window_materials.append({
		"material": tower_mat,
		"night_emission": night_emission,
	})

	var trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	trim_mat.albedo_color = facade.lightened(0.22)
	trim_mat.metallic = 0.45
	trim_mat.roughness = 0.45

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TowerGlass_%d" % index
	body.position = Vector3(center.x, 0.0, center.y)
	add_child(body)

	var podium_height: float = 4.2 if include_podium else 0.0
	if include_podium:
		var podium_mesh: BoxMesh = BoxMesh.new()
		podium_mesh.size = Vector3(footprint_x, podium_height, footprint_z)
		podium_mesh.material = trim_mat
		var podium_inst: MeshInstance3D = MeshInstance3D.new()
		podium_inst.mesh = podium_mesh
		podium_inst.position.y = podium_height * 0.5
		body.add_child(podium_inst)

	var shaft_x: float = footprint_x * (0.86 if include_podium else 1.0)
	var shaft_z: float = footprint_z * (0.86 if include_podium else 1.0)
	var shaft_h: float = maxf(height - podium_height, 8.0)

	var shaft_mesh: BoxMesh = BoxMesh.new()
	shaft_mesh.size = Vector3(shaft_x, shaft_h, shaft_z)
	shaft_mesh.material = tower_mat
	var shaft_inst: MeshInstance3D = MeshInstance3D.new()
	shaft_inst.mesh = shaft_mesh
	shaft_inst.position.y = podium_height + shaft_h * 0.5
	body.add_child(shaft_inst)

	var crown_mesh: BoxMesh = BoxMesh.new()
	crown_mesh.size = Vector3(shaft_x * 0.56, 2.4, shaft_z * 0.56)
	crown_mesh.material = trim_mat
	var crown_inst: MeshInstance3D = MeshInstance3D.new()
	crown_inst.mesh = crown_mesh
	crown_inst.position.y = podium_height + shaft_h + 1.2
	body.add_child(crown_inst)

	var col_shape: BoxShape3D = BoxShape3D.new()
	col_shape.size = Vector3(footprint_x, height, footprint_z)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = col_shape
	col.position.y = height * 0.5
	body.add_child(col)


func _on_time_of_day_changed(_hour: float, night_factor: float) -> void:
	if absf(night_factor - _last_night_factor) < 0.01:
		return
	_last_night_factor = night_factor
	for entry: Dictionary in _window_materials:
		var mat: ShaderMaterial = entry["material"] as ShaderMaterial
		var peak: float = float(entry["night_emission"])
		mat.set_shader_parameter("emission_strength", lerpf(0.12, peak, night_factor))
	for bmat: StandardMaterial3D in _beacon_materials:
		bmat.emission_energy_multiplier = lerpf(0.1, 2.2, night_factor)
