@tool
class_name BGCCityBuilder
extends Node3D

const MODEL_FOUNTAIN: PackedScene = preload("res://assets/models/props/fountain.glb")
const MODEL_BENCH: PackedScene = preload("res://assets/models/props/bench.glb")
const MODEL_STREET_LIGHT: PackedScene = preload("res://assets/models/props/street_light.glb")
const MODEL_TRASH_BIN: PackedScene = preload("res://assets/models/props/trash_bin.glb")
const MODEL_BUS_STOP: PackedScene = preload("res://assets/models/props/bus_stop.glb")
const MODEL_TRAFFIC_LIGHT: PackedScene = preload("res://assets/models/props/traffic_light.glb")
const MODEL_FIRE_HYDRANT: PackedScene = preload("res://assets/models/props/fire_hydrant.glb")
const MODEL_PALM: PackedScene = preload("res://assets/models/trees/palm_tree.glb")
const MODEL_PALM_2: PackedScene = preload("res://assets/models/trees/palm_tree_2.glb")
const MODEL_QUEEN_PALM: PackedScene = preload("res://assets/models/trees/queen_palm.glb")
const MODEL_STREET_TREE: PackedScene = preload("res://assets/models/trees/street_tree.glb")
const MODEL_BUSH: PackedScene = preload("res://assets/models/trees/bush.glb")
const MODEL_BUSHES: PackedScene = preload("res://assets/models/trees/bushes.glb")
const MODEL_HEDGE: PackedScene = preload("res://assets/models/trees/hedge.glb")
const MODEL_TAXI: PackedScene = preload("res://assets/models/vehicles/taxi.glb")
const MODEL_SEDAN_A: PackedScene = preload("res://assets/models/vehicles/sedan_a.glb")
const MODEL_SEDAN_B: PackedScene = preload("res://assets/models/vehicles/sedan_b.glb")
const MODEL_SUV: PackedScene = preload("res://assets/models/vehicles/suv.glb")

@export var rebuild_now: bool = false:
	set(value):
		if value:
			rebuild_now = false
			if is_inside_tree():
				build_city()

var _mats: Dictionary = {}
var _lamp_lights: Array[OmniLight3D] = []
var _last_night_factor: float = -1.0
var _tree_counter: int = 0


func _ready() -> void:
	build_city()
	if not Engine.is_editor_hint():
		GameEvents.time_of_day_changed.connect(_on_time_of_day_changed)


func build_city() -> void:
	_lamp_lights.clear()
	_tree_counter = 0
	for child: Node in get_children():
		child.queue_free()

	_init_materials()
	_build_base_asphalt()
	_build_sidewalks()
	_build_lane_markings_and_crosswalks()
	_build_central_plaza()
	_build_pocket_parks()
	_build_street_furniture()
	_build_parked_vehicles()


func _init_materials() -> void:
	_mats = {
		"asphalt": _make_mat(Color(0.2, 0.21, 0.24), 0.92),
		"sidewalk": _make_mat(Color(0.68, 0.67, 0.64), 0.85),
		"plaza": _make_mat(Color(0.76, 0.73, 0.66), 0.8),
		"plaza_ring": _make_mat(Color(0.6, 0.58, 0.54), 0.78),
		"white_line": _make_mat(Color(0.94, 0.94, 0.92), 0.7),
		"yellow_line": _make_mat(Color(0.95, 0.78, 0.16), 0.65),
		"grass": _make_mat(Color(0.24, 0.55, 0.26), 0.9),
		"mulch": _make_mat(Color(0.38, 0.32, 0.26), 0.95),
		"stone": _make_mat(Color(0.55, 0.55, 0.56), 0.85),
		"water": _make_mat(Color(0.22, 0.76, 0.88, 0.88), 0.15, 0.1, true, Color(0.18, 0.72, 0.86), 0.55),
		"wood": _make_mat(Color(0.54, 0.34, 0.18), 0.82),
		"steel": _make_mat(Color(0.2, 0.22, 0.25), 0.45, 0.6),
		"chrome": _make_mat(Color(0.82, 0.84, 0.88), 0.2, 0.85),
		"canopy_glass": _make_mat(Color(0.45, 0.74, 0.85, 0.48), 0.12, 0.2, true),
		"lamp_glow": _make_mat(Color(1.0, 0.95, 0.8), 0.2, 0.0, false, Color(1.0, 0.92, 0.72), 2.2),
		"bollard_stripe": _make_mat(Color(0.96, 0.82, 0.14), 0.4),
		"bus_blue": _make_mat(Color(0.14, 0.42, 0.78), 0.45),
		"tire": _make_mat(Color(0.12, 0.12, 0.14), 0.9),
		"car_glass": _make_mat(Color(0.18, 0.28, 0.36), 0.15, 0.4),
		"jeep_red": _make_mat(Color(0.86, 0.18, 0.22), 0.35, 0.2),
		"jeep_blue": _make_mat(Color(0.16, 0.38, 0.84), 0.35, 0.2),
		"jeep_yellow": _make_mat(Color(0.95, 0.72, 0.12), 0.35, 0.2),
	}


func _make_mat(
	color: Color,
	roughness: float = 0.8,
	metallic: float = 0.0,
	transparent: bool = false,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy
	return mat


func _build_base_asphalt() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "AsphaltGround"
	ground.position = Vector3(0.0, -0.5, 0.0)
	add_child(ground)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(124.0, 1.0, 124.0)
	col.shape = box_col
	ground.add_child(col)

	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = Vector3(124.0, 1.0, 124.0)
	box_mesh.material = _mats["asphalt"]
	mesh.mesh = box_mesh
	ground.add_child(mesh)


func _build_sidewalks() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Sidewalks"
	add_child(root)

	_add_box_mesh(root, Vector3(28.0, 0.04, 28.0), Vector3(0.0, 0.02, 0.0), _mats["plaza"])

	var block_centers: Array[Vector2] = [
		Vector2(-40.0, -40.0), Vector2(0.0, -40.0), Vector2(40.0, -40.0),
		Vector2(-40.0, 0.0), Vector2(40.0, 0.0),
		Vector2(-40.0, 40.0), Vector2(0.0, 40.0), Vector2(40.0, 40.0),
	]
	for center: Vector2 in block_centers:
		_add_box_mesh(root, Vector3(28.0, 0.04, 28.0), Vector3(center.x, 0.02, center.y), _mats["sidewalk"])


func _build_lane_markings_and_crosswalks() -> void:
	var root: Node3D = Node3D.new()
	root.name = "RoadMarkings"
	add_child(root)

	var ns_segments: Array[Vector2] = [
		Vector2(-56.0, -28.0),
		Vector2(-12.0, 12.0),
		Vector2(28.0, 56.0),
	]
	for road_x: float in [-20.0, 20.0]:
		for seg: Vector2 in ns_segments:
			var z: float = seg.x + 2.0
			while z < seg.y - 1.5:
				_add_box_mesh(root, Vector3(0.22, 0.015, 2.8), Vector3(road_x, 0.008, z), _mats["yellow_line"], false)
				z += 5.2

	for road_z: float in [-20.0, 20.0]:
		for seg: Vector2 in ns_segments:
			var x: float = seg.x + 2.0
			while x < seg.y - 1.5:
				_add_box_mesh(root, Vector3(2.8, 0.015, 0.22), Vector3(x, 0.008, road_z), _mats["yellow_line"], false)
				x += 5.2

	var intersections: Array[Vector2] = [
		Vector2(-20.0, -20.0),
		Vector2(20.0, -20.0),
		Vector2(-20.0, 20.0),
		Vector2(20.0, 20.0),
	]
	for inter: Vector2 in intersections:
		_add_crosswalk(root, Vector3(inter.x, 0.01, inter.y - 7.6), false)
		_add_crosswalk(root, Vector3(inter.x, 0.01, inter.y + 7.6), false)
		_add_crosswalk(root, Vector3(inter.x - 7.6, 0.01, inter.y), true)
		_add_crosswalk(root, Vector3(inter.x + 7.6, 0.01, inter.y), true)


func _add_crosswalk(parent: Node3D, center: Vector3, along_z: bool) -> void:
	for i: int in range(-2, 3):
		var offset: float = float(i) * 1.9
		if along_z:
			_add_box_mesh(parent, Vector3(2.8, 0.015, 0.9), center + Vector3(0.0, 0.0, offset), _mats["white_line"], false)
		else:
			_add_box_mesh(parent, Vector3(0.9, 0.015, 2.8), center + Vector3(offset, 0.0, 0.0), _mats["white_line"], false)


func _build_central_plaza() -> void:
	var plaza: Node3D = Node3D.new()
	plaza.name = "HighStreetPlaza"
	add_child(plaza)

	var ring_mesh: CylinderMesh = CylinderMesh.new()
	ring_mesh.top_radius = 7.2
	ring_mesh.bottom_radius = 7.4
	ring_mesh.height = 0.03
	ring_mesh.radial_segments = 24
	ring_mesh.material = _mats["plaza_ring"]
	var ring_inst: MeshInstance3D = MeshInstance3D.new()
	ring_inst.mesh = ring_mesh
	ring_inst.position = Vector3(0.0, 0.045, 0.0)
	plaza.add_child(ring_inst)

	_build_fountain(plaza, Vector3.ZERO)

	# 4 diagonal benches facing the fountain, keeping a wide clear approach to Gator Jail
	_build_bench(plaza, Vector3(-4.5, 0.0, -4.5), PI * 0.25)
	_build_bench(plaza, Vector3(4.5, 0.0, -4.5), -PI * 0.25)
	_build_bench(plaza, Vector3(-4.5, 0.0, 4.5), PI * 0.75)
	_build_bench(plaza, Vector3(4.5, 0.0, 4.5), -PI * 0.75)

	var planter_positions: Array[Vector3] = [
		Vector3(-9.5, 0.0, -9.5),
		Vector3(9.5, 0.0, -9.5),
		Vector3(-9.5, 0.0, 9.5),
		Vector3(9.5, 0.0, 9.5),
	]
	for pos: Vector3 in planter_positions:
		_build_rocky_planter(plaza, pos, Vector2(4.6, 4.6), true)

	# Manicured ornamental hedges & shrubs framing High Street plaza edges
	_build_hedge(plaza, Vector3(-5.8, 0.0, 12.6), 0.0, 1.35)
	_build_hedge(plaza, Vector3(5.8, 0.0, 12.6), 0.0, 1.35)
	_build_bush(plaza, Vector3(-11.4, 0.0, -6.5), 0.75)
	_build_bush(plaza, Vector3(11.4, 0.0, -6.5), 0.75)
	_build_bush(plaza, Vector3(-11.4, 0.0, 6.5), 0.75)
	_build_bush(plaza, Vector3(11.4, 0.0, 6.5), 0.75)

	_build_covered_walkway(plaza, Vector3(-12.2, 0.0, 0.0), 11.0, false)
	_build_covered_walkway(plaza, Vector3(12.2, 0.0, 0.0), 11.0, false)


func _build_fountain(parent: Node3D, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "BurgosFountain"
	body.position = pos
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl_col: CylinderShape3D = CylinderShape3D.new()
	cyl_col.radius = 2.95
	cyl_col.height = 2.4
	col.shape = cyl_col
	col.position.y = 1.2
	body.add_child(col)

	var fountain_model: Node3D = MODEL_FOUNTAIN.instantiate() as Node3D
	if fountain_model != null:
		fountain_model.scale = Vector3.ONE * 2.95
		fountain_model.position = Vector3(0.0, 2.36, 0.0)
		body.add_child(fountain_model)


func _build_bench(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(2.1, 0.95, 0.75)
	col.shape = box_col
	col.position.y = 0.475
	body.add_child(col)

	var bench_model: Node3D = MODEL_BENCH.instantiate() as Node3D
	if bench_model != null:
		bench_model.scale = Vector3.ONE * 3.2
		body.add_child(bench_model)


func _build_rocky_planter(parent: Node3D, pos: Vector3, size: Vector2, with_tree: bool) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	parent.add_child(holder)

	_add_box_mesh(holder, Vector3(size.x, 0.12, size.y), Vector3(0.0, 0.06, 0.0), _mats["stone"])
	_add_box_mesh(holder, Vector3(size.x - 0.5, 0.14, size.y - 0.5), Vector3(0.0, 0.075, 0.0), _mats["mulch"])

	if with_tree:
		_build_tree(holder, Vector3(0.0, 0.12, 0.0))


func _build_tree(parent: Node3D, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = float(_tree_counter) * 1.15
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.38
	cyl.height = 3.6
	col.shape = cyl
	col.position.y = 1.8
	body.add_child(col)

	var variant: int = _tree_counter % 4
	_tree_counter += 1

	var tree_model: Node3D
	match variant:
		0:
			tree_model = MODEL_PALM.instantiate() as Node3D
			if tree_model != null:
				tree_model.scale = Vector3.ONE * 2.25
		1:
			tree_model = MODEL_QUEEN_PALM.instantiate() as Node3D
			if tree_model != null:
				tree_model.scale = Vector3.ONE * 0.54
				tree_model.position.y = 0.03
		2:
			tree_model = MODEL_PALM_2.instantiate() as Node3D
			if tree_model != null:
				tree_model.scale = Vector3.ONE * 1.85
		_:
			tree_model = MODEL_STREET_TREE.instantiate() as Node3D
			if tree_model != null:
				tree_model.scale = Vector3.ONE * 2.9
				tree_model.position.y = 3.6

	if tree_model != null:
		body.add_child(tree_model)


func _build_bush(parent: Node3D, pos: Vector3, scale_val: float = 0.85) -> void:
	var bush: Node3D = MODEL_BUSH.instantiate() as Node3D
	if bush == null:
		return
	bush.position = Vector3(pos.x, pos.y + 0.29 * scale_val, pos.z)
	bush.scale = Vector3.ONE * scale_val
	parent.add_child(bush)


func _build_bush_cluster(parent: Node3D, pos: Vector3, yaw: float, scale_val: float = 0.72) -> void:
	var cluster: Node3D = MODEL_BUSHES.instantiate() as Node3D
	if cluster == null:
		return
	cluster.position = Vector3(pos.x, pos.y + 0.57 * scale_val, pos.z)
	cluster.rotation.y = yaw
	cluster.scale = Vector3.ONE * scale_val
	parent.add_child(cluster)


func _build_hedge(parent: Node3D, pos: Vector3, yaw: float, scale_val: float = 1.2) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(1.8 * scale_val, 1.3 * scale_val, 1.0 * scale_val)
	col.shape = box_col
	col.position.y = 0.65 * scale_val
	body.add_child(col)

	var hedge: Node3D = MODEL_HEDGE.instantiate() as Node3D
	if hedge != null:
		hedge.scale = Vector3.ONE * scale_val
		hedge.position.y = 0.17 * scale_val
		body.add_child(hedge)


func _build_covered_walkway(parent: Node3D, pos: Vector3, length: float, along_x: bool) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	if along_x:
		body.rotation.y = PI * 0.5
	parent.add_child(body)

	_add_box_mesh(body, Vector3(2.4, 0.14, length), Vector3(0.0, 3.45, 0.0), _mats["canopy_glass"])
	_add_box_mesh(body, Vector3(2.5, 0.16, 0.18), Vector3(0.0, 3.4, -length * 0.46), _mats["steel"])
	_add_box_mesh(body, Vector3(2.5, 0.16, 0.18), Vector3(0.0, 3.4, 0.0), _mats["steel"])
	_add_box_mesh(body, Vector3(2.5, 0.16, 0.18), Vector3(0.0, 3.4, length * 0.46), _mats["steel"])

	for z_off: float in [-length * 0.44, 0.0, length * 0.44]:
		_add_cylinder_mesh(body, 0.11, 0.11, 3.4, 8, Vector3(0.0, 1.7, z_off), _mats["steel"])
		var col: CollisionShape3D = CollisionShape3D.new()
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = 0.16
		cyl.height = 3.4
		col.shape = cyl
		col.position = Vector3(0.0, 1.7, z_off)
		body.add_child(col)


func _build_pocket_parks() -> void:
	var parks: Node3D = Node3D.new()
	parks.name = "PocketParks"
	add_child(parks)

	_build_park_patch(parks, Vector3(0.0, 0.0, -30.5), Vector2(18.0, 7.0), 0.0)
	_build_park_patch(parks, Vector3(0.0, 0.0, 30.5), Vector2(18.0, 7.0), PI)
	_build_park_patch(parks, Vector3(-30.5, 0.0, 0.0), Vector2(18.0, 7.0), PI * 0.5)
	_build_park_patch(parks, Vector3(30.5, 0.0, 0.0), Vector2(18.0, 7.0), -PI * 0.5)


func _build_park_patch(parent: Node3D, pos: Vector3, size: Vector2, yaw: float) -> void:
	var patch: Node3D = Node3D.new()
	patch.position = pos
	patch.rotation.y = yaw
	parent.add_child(patch)

	_add_box_mesh(patch, Vector3(size.x, 0.05, size.y), Vector3(0.0, 0.045, 0.0), _mats["grass"])
	_add_box_mesh(patch, Vector3(size.x * 0.46, 0.07, size.y * 0.62), Vector3(0.0, 0.06, 0.0), _mats["mulch"])
	_build_tree(patch, Vector3(-size.x * 0.34, 0.05, -1.0))
	_build_tree(patch, Vector3(size.x * 0.34, 0.05, -1.0))
	_build_bush_cluster(patch, Vector3(-size.x * 0.3, 0.05, -2.5), 0.0, 0.62)
	_build_bush_cluster(patch, Vector3(size.x * 0.3, 0.05, -2.5), PI, 0.62)
	_build_bench(patch, Vector3(-4.2, 0.05, 2.2), 0.0)
	_build_bench(patch, Vector3(4.2, 0.05, 2.2), 0.0)


func _build_street_furniture() -> void:
	var props: Node3D = Node3D.new()
	props.name = "StreetFurniture"
	add_child(props)

	var lamp_spots: Array[Array] = [
		[Vector3(-13.2, 0.0, -13.2), -PI * 0.25],
		[Vector3(13.2, 0.0, -13.2), PI * 0.25],
		[Vector3(-13.2, 0.0, 13.2), -PI * 0.75],
		[Vector3(13.2, 0.0, 13.2), PI * 0.75],
		[Vector3(-27.0, 0.0, -13.2), PI * 0.5],
		[Vector3(27.0, 0.0, -13.2), -PI * 0.5],
		[Vector3(-27.0, 0.0, 13.2), PI * 0.5],
		[Vector3(27.0, 0.0, 13.2), -PI * 0.5],
		[Vector3(-13.2, 0.0, -27.0), 0.0],
		[Vector3(13.2, 0.0, -27.0), 0.0],
		[Vector3(-13.2, 0.0, 27.0), PI],
		[Vector3(13.2, 0.0, 27.0), PI],
	]
	for entry: Array in lamp_spots:
		_build_lamp_post(props, entry[0] as Vector3, float(entry[1]))

	var bollard_spots: Array[Vector3] = [
		Vector3(-13.4, 0.0, -11.5), Vector3(-11.5, 0.0, -13.4),
		Vector3(13.4, 0.0, -11.5), Vector3(11.5, 0.0, -13.4),
		Vector3(-13.4, 0.0, 11.5), Vector3(-11.5, 0.0, 13.4),
		Vector3(13.4, 0.0, 11.5), Vector3(11.5, 0.0, 13.4),
		Vector3(-26.8, 0.0, -11.8), Vector3(26.8, 0.0, -11.8),
		Vector3(-26.8, 0.0, 11.8), Vector3(26.8, 0.0, 11.8),
	]
	for bpos: Vector3 in bollard_spots:
		_build_bollard(props, bpos)

	var trash_spots: Array[Vector3] = [
		Vector3(-7.6, 0.0, -5.6),
		Vector3(7.6, 0.0, 5.6),
		Vector3(-13.1, 0.0, -6.2),
		Vector3(13.1, 0.0, 6.2),
		Vector3(-8.0, 0.0, -27.4),
		Vector3(8.0, 0.0, 27.4),
	]
	for tpos: Vector3 in trash_spots:
		_build_trash_can(props, tpos)

	_build_bus_stop(props, Vector3(-13.1, 0.0, -3.0), -PI * 0.5)
	_build_bus_stop(props, Vector3(13.1, 0.0, 3.0), PI * 0.5)

	# Intersection traffic lights at all 4 major BGC crossings
	_build_traffic_light(props, Vector3(-14.2, 0.0, -14.2), PI * 0.5)
	_build_traffic_light(props, Vector3(14.2, 0.0, -14.2), 0.0)
	_build_traffic_light(props, Vector3(-14.2, 0.0, 14.2), PI)
	_build_traffic_light(props, Vector3(14.2, 0.0, 14.2), -PI * 0.5)

	# Fire hydrants along avenue sidewalks
	for hpos: Vector3 in [
		Vector3(-13.4, 0.0, 8.2),
		Vector3(13.4, 0.0, -8.2),
		Vector3(-26.8, 0.0, -6.5),
		Vector3(26.8, 0.0, 6.5),
	]:
		_build_fire_hydrant(props, hpos)

	_build_covered_walkway(props, Vector3(-28.0, 0.0, -38.0), 12.0, false)
	_build_covered_walkway(props, Vector3(28.0, 0.0, 38.0), 12.0, false)


func _build_lamp_post(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.16
	cyl.height = 5.6
	col.shape = cyl
	col.position.y = 2.8
	body.add_child(col)

	var lamp_model: Node3D = MODEL_STREET_LIGHT.instantiate() as Node3D
	if lamp_model != null:
		lamp_model.rotation.y = PI
		body.add_child(lamp_model)

	_add_box_mesh(body, Vector3(0.32, 0.1, 0.45), Vector3(0.0, 5.25, -1.55), _mats["lamp_glow"], false)

	var bulb: OmniLight3D = OmniLight3D.new()
	bulb.position = Vector3(0.0, 4.95, -1.55)
	bulb.light_color = Color(1.0, 0.88, 0.65)
	bulb.light_energy = 0.0
	bulb.omni_range = 12.5
	bulb.omni_attenuation = 1.6
	bulb.shadow_enabled = false
	body.add_child(bulb)
	_lamp_lights.append(bulb)


func _build_bollard(parent: Node3D, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.15
	cyl.height = 0.9
	col.shape = cyl
	col.position.y = 0.45
	body.add_child(col)

	_add_cylinder_mesh(body, 0.12, 0.13, 0.88, 8, Vector3(0.0, 0.44, 0.0), _mats["steel"])
	_add_cylinder_mesh(body, 0.128, 0.128, 0.12, 8, Vector3(0.0, 0.72, 0.0), _mats["bollard_stripe"])


func _build_trash_can(parent: Node3D, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(0.85, 0.95, 0.75)
	col.shape = box_col
	col.position.y = 0.475
	body.add_child(col)

	var bin_model: Node3D = MODEL_TRASH_BIN.instantiate() as Node3D
	if bin_model != null:
		bin_model.scale = Vector3.ONE * 0.28
		bin_model.position.y = 0.02
		body.add_child(bin_model)


func _build_bus_stop(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "BGCBusStop"
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(4.2, 3.0, 2.2)
	col.shape = box_col
	col.position.y = 1.5
	body.add_child(col)

	var stop_model: Node3D = MODEL_BUS_STOP.instantiate() as Node3D
	if stop_model != null:
		stop_model.scale = Vector3.ONE * 0.115
		stop_model.position.y = 2.11
		body.add_child(stop_model)


func _build_traffic_light(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.16
	cyl.height = 5.2
	col.shape = cyl
	col.position.y = 2.6
	body.add_child(col)

	_add_cylinder_mesh(body, 0.1, 0.14, 5.1, 8, Vector3(0.0, 2.55, 0.0), _mats["steel"])
	_add_box_mesh(body, Vector3(0.12, 0.12, 2.2), Vector3(0.0, 4.95, -1.0), _mats["steel"])

	var light_head: Node3D = MODEL_TRAFFIC_LIGHT.instantiate() as Node3D
	if light_head != null:
		light_head.scale = Vector3.ONE * 1.15
		light_head.position = Vector3(0.0, 4.1, -1.85)
		body.add_child(light_head)


func _build_fire_hydrant(parent: Node3D, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.25
	cyl.height = 0.9
	col.shape = cyl
	col.position.y = 0.45
	body.add_child(col)

	var hydrant: Node3D = MODEL_FIRE_HYDRANT.instantiate() as Node3D
	if hydrant != null:
		hydrant.scale = Vector3.ONE * 4.0
		body.add_child(hydrant)


func _build_parked_vehicles() -> void:
	var vehicles: Node3D = Node3D.new()
	vehicles.name = "ParkedVehicles"
	add_child(vehicles)

	# Stylized Filipino Jeepneys parked at outer avenue curbs
	_build_jeepney(vehicles, Vector3(-16.4, 0.0, -37.0), 0.0, _mats["jeep_red"])
	_build_jeepney(vehicles, Vector3(16.4, 0.0, 37.0), PI, _mats["jeep_blue"])
	_build_jeepney(vehicles, Vector3(-37.0, 0.0, 16.4), -PI * 0.5, _mats["jeep_yellow"])

	# Real 3D Taxis, Sedans & SUVs parked along BGC curbs
	_build_glb_car(vehicles, MODEL_TAXI, Vector3(-23.6, 0.0, 4.5), 0.0)
	_build_glb_car(vehicles, MODEL_TAXI, Vector3(23.6, 0.0, -4.5), PI)
	_build_glb_car(vehicles, MODEL_SUV, Vector3(5.0, 0.0, -23.6), -PI * 0.5)
	_build_glb_car(vehicles, MODEL_SEDAN_A, Vector3(-5.0, 0.0, 23.6), PI * 0.5)
	_build_glb_car(vehicles, MODEL_SEDAN_B, Vector3(36.0, 0.0, -16.4), -PI * 0.5)


func _build_glb_car(parent: Node3D, scene: PackedScene, pos: Vector3, yaw: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(2.0, 1.55, 4.35)
	col.shape = box_col
	col.position.y = 0.775
	body.add_child(col)

	var car_model: Node3D = scene.instantiate() as Node3D
	if car_model != null:
		body.add_child(car_model)


func _build_jeepney(parent: Node3D, pos: Vector3, yaw: float, paint: StandardMaterial3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Jeepney"
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_col: BoxShape3D = BoxShape3D.new()
	box_col.size = Vector3(2.2, 2.25, 6.2)
	col.shape = box_col
	col.position.y = 1.125
	body.add_child(col)

	_add_box_mesh(body, Vector3(1.9, 0.9, 1.75), Vector3(0.0, 0.85, -2.15), paint)
	_add_box_mesh(body, Vector3(2.15, 0.95, 4.15), Vector3(0.0, 0.9, 0.78), paint)
	_add_box_mesh(body, Vector3(2.2, 0.16, 4.4), Vector3(0.0, 2.15, 0.72), _mats["chrome"])
	_add_box_mesh(body, Vector3(1.9, 0.72, 0.12), Vector3(0.0, 1.65, -1.25), _mats["car_glass"])
	_add_box_mesh(body, Vector3(1.6, 0.65, 0.14), Vector3(0.0, 0.82, -3.04), _mats["chrome"])
	_add_box_mesh(body, Vector3(2.1, 0.22, 0.22), Vector3(0.0, 0.42, -3.12), _mats["chrome"])

	for sx: float in [-0.98, 0.98]:
		for sz: float in [-1.1, 0.8, 2.7]:
			_add_box_mesh(body, Vector3(0.1, 0.8, 0.1), Vector3(sx, 1.72, sz), _mats["chrome"])

	_add_vehicle_wheels(body, 1.04, -1.95, 1.85, 0.42)


func _add_vehicle_wheels(parent: Node3D, half_x: float, front_z: float, rear_z: float, radius: float) -> void:
	var wheel_mesh: CylinderMesh = CylinderMesh.new()
	wheel_mesh.top_radius = radius
	wheel_mesh.bottom_radius = radius
	wheel_mesh.height = 0.24
	wheel_mesh.radial_segments = 12
	wheel_mesh.material = _mats["tire"]

	for sx: float in [-half_x, half_x]:
		for sz: float in [front_z, rear_z]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.mesh = wheel_mesh
			wheel.position = Vector3(sx, radius, sz)
			wheel.rotation.z = PI * 0.5
			parent.add_child(wheel)


func _add_box_mesh(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool = true
) -> MeshInstance3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = mat
	mesh_inst.mesh = box
	mesh_inst.position = pos
	if not cast_shadows:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	return mesh_inst


func _add_cylinder_mesh(
	parent: Node3D,
	top_r: float,
	bottom_r: float,
	height: float,
	segments: int,
	pos: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bottom_r
	cyl.height = height
	cyl.radial_segments = segments
	cyl.material = mat
	mesh_inst.mesh = cyl
	mesh_inst.position = pos
	parent.add_child(mesh_inst)
	return mesh_inst


func _on_time_of_day_changed(_hour: float, night_factor: float) -> void:
	if absf(night_factor - _last_night_factor) < 0.01:
		return
	_last_night_factor = night_factor

	if _mats.has("lamp_glow"):
		var lamp_mat: StandardMaterial3D = _mats["lamp_glow"] as StandardMaterial3D
		lamp_mat.emission_energy_multiplier = lerpf(0.25, 3.4, night_factor)

	var energy: float = lerpf(0.0, 2.6, night_factor)
	for bulb: OmniLight3D in _lamp_lights:
		if is_instance_valid(bulb):
			bulb.light_energy = energy
			bulb.visible = energy > 0.02
