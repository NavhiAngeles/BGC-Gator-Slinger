class_name Rock
extends RigidBody3D

enum State {
	IDLE_ON_GROUND,
	HELD,
	FLYING,
}

signal hit_something(body: Node)
signal state_changed(new_state: State)

@export var damage: int = 25
@export var despawn_delay: float = 6.0
@export var settle_speed_threshold: float = 0.3
@export var hurtbox_collision_mask: int = 32
@export var state: State = State.IDLE_ON_GROUND

@onready var pickup_area: Area3D = $PickupArea
@onready var hit_detector: Area3D = $HitDetector
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var rock_visual: Node3D = $RockVisual
@onready var pickup_indicator: Node3D = $PickupIndicator
@onready var indicator_label: Label3D = $PickupIndicator/IndicatorLabel
@onready var arrow_mesh: MeshInstance3D = $PickupIndicator/ArrowMesh

var _despawn_timer: Timer
var _has_emitted_hit: bool = false
var _landed_after_throw: bool = false
var _consumed_on_hit: bool = false
var _prev_position: Vector3 = Vector3.ZERO
var _highlight_mat: StandardMaterial3D
var _is_highlighted: bool = false
var _indicator_bob_time: float = 0.0
var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	hit_detector.area_entered.connect(_on_hit_area_entered)

	_despawn_timer = Timer.new()
	_despawn_timer.one_shot = true
	_despawn_timer.timeout.connect(_on_despawn_timeout)
	add_child(_despawn_timer)

	_prev_position = global_position
	_collect_meshes(rock_visual)
	_apply_state(state)


func _process(delta: float) -> void:
	if pickup_indicator != null and pickup_indicator.visible:
		_indicator_bob_time += delta * 4.8
		var bob: float = sin(_indicator_bob_time) * 0.07
		pickup_indicator.global_position = global_position + Vector3(0.0, 0.56 + bob, 0.0)
		pickup_indicator.global_rotation = Vector3.ZERO
		if arrow_mesh != null:
			arrow_mesh.rotation.y += delta * 2.4


func _physics_process(_delta: float) -> void:
	if _consumed_on_hit:
		return

	if state == State.FLYING:
		if _check_swept_hurtbox_hit():
			return
		_prev_position = global_position

		if _landed_after_throw and linear_velocity.length_squared() <= settle_speed_threshold * settle_speed_threshold:
			_set_state(State.IDLE_ON_GROUND)


func is_pickable() -> bool:
	return state == State.IDLE_ON_GROUND


func set_held() -> void:
	_despawn_timer.stop()
	_has_emitted_hit = false
	_landed_after_throw = false
	_consumed_on_hit = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_set_state(State.HELD)


func launch(initial_velocity: Vector3) -> void:
	_despawn_timer.stop()
	_has_emitted_hit = false
	_landed_after_throw = false
	_consumed_on_hit = false
	_prev_position = global_position
	var prev_state: State = state
	state = State.FLYING
	_apply_state(State.FLYING)
	if prev_state != state:
		state_changed.emit(state)
	linear_velocity = initial_velocity


func collect() -> void:
	set_highlighted(false)
	_despawn_timer.stop()
	queue_free()


func set_highlighted(enabled: bool, is_bag_full: bool = false) -> void:
	var should_show: bool = enabled and is_pickable()
	_is_highlighted = should_show

	if pickup_indicator != null:
		pickup_indicator.visible = should_show
		if should_show:
			pickup_indicator.global_position = global_position + Vector3(0.0, 0.56, 0.0)
			pickup_indicator.global_rotation = Vector3.ZERO
			if indicator_label != null:
				indicator_label.text = "Bag Full" if is_bag_full else "[E] Pick Up"
				indicator_label.modulate = Color(1.0, 0.55, 0.45, 1.0) if is_bag_full else Color(1.0, 0.94, 0.35, 1.0)
			if arrow_mesh != null:
				arrow_mesh.visible = not is_bag_full

	if _meshes.is_empty():
		return
	if should_show and not is_bag_full:
		if _highlight_mat == null:
			_highlight_mat = StandardMaterial3D.new()
			_highlight_mat.albedo_color = Color(0.85, 0.8, 0.62)
			_highlight_mat.roughness = 0.7
			_highlight_mat.emission_enabled = true
			_highlight_mat.emission = Color(1.0, 0.88, 0.32)
			_highlight_mat.emission_energy_multiplier = 0.9
		for m: MeshInstance3D in _meshes:
			m.material_override = _highlight_mat
	else:
		for m: MeshInstance3D in _meshes:
			if m.material_override == _highlight_mat:
				m.material_override = null


func apply_golden_buff() -> void:
	damage *= 2
	var gold_mat: StandardMaterial3D = StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.84, 0.2)
	gold_mat.metallic = 0.65
	gold_mat.roughness = 0.25
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.78, 0.12)
	gold_mat.emission_energy_multiplier = 1.6
	for m: MeshInstance3D in _meshes:
		m.material_override = gold_mat


func _collect_meshes(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		_meshes.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	_apply_state(state)
	state_changed.emit(state)


func _apply_state(target_state: State) -> void:
	match target_state:
		State.IDLE_ON_GROUND:
			freeze = false
			collision_shape.set_deferred("disabled", false)
			pickup_area.set_deferred("monitorable", true)
			hit_detector.set_deferred("monitoring", false)
		State.HELD:
			set_highlighted(false)
			freeze = true
			collision_shape.set_deferred("disabled", true)
			pickup_area.set_deferred("monitorable", false)
			hit_detector.set_deferred("monitoring", false)
		State.FLYING:
			set_highlighted(false)
			freeze = false
			collision_shape.set_deferred("disabled", false)
			pickup_area.set_deferred("monitorable", false)
			hit_detector.set_deferred("monitoring", true)


func _check_swept_hurtbox_hit() -> bool:
	if _prev_position.distance_squared_to(global_position) < 0.0001:
		return false
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_prev_position,
		global_position,
		hurtbox_collision_mask
	)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var result: Dictionary = space_state.intersect_ray(query)
	if not result.is_empty():
		var collider: Object = result["collider"]
		if collider is HurtBox:
			_handle_hurtbox_hit(collider as HurtBox)
			return true
	return false


func _on_hit_area_entered(area: Area3D) -> void:
	if state != State.FLYING or _consumed_on_hit:
		return
	if area is HurtBox:
		_handle_hurtbox_hit(area as HurtBox)


func _handle_hurtbox_hit(hurtbox: HurtBox) -> void:
	_consumed_on_hit = true
	_despawn_timer.stop()
	var knockback_dir: Vector3 = linear_velocity.normalized() if linear_velocity.length_squared() > 0.01 else Vector3.ZERO
	AudioManager.play_sfx("hit_thud", global_position, 0.12)
	hurtbox.apply_hit(damage, knockback_dir)
	if not _has_emitted_hit:
		_has_emitted_hit = true
		hit_something.emit(hurtbox)
	queue_free()


func _on_body_entered(body: Node) -> void:
	if state != State.FLYING or _consumed_on_hit:
		return

	if not _has_emitted_hit:
		_has_emitted_hit = true
		AudioManager.play_sfx("hit_thud", global_position, 0.14, -3.0)
		hit_something.emit(body)

	if not _landed_after_throw:
		_landed_after_throw = true
		_despawn_timer.start(despawn_delay)


func _on_despawn_timeout() -> void:
	queue_free()
