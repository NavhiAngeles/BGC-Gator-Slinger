class_name Player
extends CharacterBody3D

signal mouse_capture_changed(is_captured: bool)

@export_group("Movement")
@export var walk_speed: float = 5.5
@export var sprint_speed: float = 9.0
@export var aim_speed_multiplier: float = 0.65
@export var acceleration: float = 12.0
@export var air_acceleration: float = 4.0
@export var jump_velocity: float = 5.5
@export var turn_speed: float = 10.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0025
@export_range(-85.0, 0.0, 0.5, "suffix:°") var min_pitch_deg: float = -65.0
@export_range(0.0, 85.0, 0.5, "suffix:°") var max_pitch_deg: float = 45.0
@export var default_fov: float = 75.0
@export var aim_fov: float = 50.0
@export var default_spring_length: float = 4.5
@export var aim_spring_length: float = 3.0
@export var default_camera_h_offset: float = 0.0
@export var aim_camera_h_offset: float = 0.55
@export var aim_transition_speed: float = 12.0
@export var shake_decay: float = 6.0

@onready var visuals: Node3D = $Visuals
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var combat_controller: CombatController = $CombatController

var _is_aiming: bool = false
var _face_camera: bool = false
var _current_h_offset: float = 0.0
var _shake_trauma: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	# SpringArm3D is nested under CameraPivot, so exclude the player body explicitly.
	spring_arm.add_excluded_object(get_rid())
	if combat_controller != null:
		combat_controller.aim_changed.connect(set_aiming)
		combat_controller.face_camera_changed.connect(set_face_camera)
		combat_controller.camera_shake_requested.connect(add_camera_shake)
	_set_mouse_captured(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_set_mouse_captured(false)
		return

	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_set_mouse_captured(true)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_handle_mouse_look(event as InputEventMouseMotion)


func _process(delta: float) -> void:
	_update_camera_aim_and_shake(delta)


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	move_and_slide()


func get_camera() -> Camera3D:
	return camera


func set_aiming(aiming: bool) -> void:
	_is_aiming = aiming


func set_face_camera(should_face: bool) -> void:
	_face_camera = should_face


func add_camera_shake(strength: float) -> void:
	_shake_trauma = minf(_shake_trauma + strength, 0.35)


func _set_mouse_captured(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	mouse_capture_changed.emit(captured)


func _handle_mouse_look(motion: InputEventMouseMotion) -> void:
	camera_pivot.rotate_y(-motion.relative.x * mouse_sensitivity)
	var next_pitch: float = spring_arm.rotation.x - motion.relative.y * mouse_sensitivity
	spring_arm.rotation.x = clampf(
		next_pitch,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _update_camera_aim_and_shake(delta: float) -> void:
	var weight: float = clampf(aim_transition_speed * delta, 0.0, 1.0)
	var target_fov: float = aim_fov if _is_aiming else default_fov
	var target_length: float = aim_spring_length if _is_aiming else default_spring_length
	var target_h_offset: float = aim_camera_h_offset if _is_aiming else default_camera_h_offset

	camera.fov = lerpf(camera.fov, target_fov, weight)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_length, weight)
	_current_h_offset = lerpf(_current_h_offset, target_h_offset, weight)

	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if _shake_trauma > 0.001:
		shake_x = _rng.randf_range(-_shake_trauma, _shake_trauma)
		shake_y = _rng.randf_range(-_shake_trauma, _shake_trauma)
		_shake_trauma = maxf(_shake_trauma - shake_decay * delta, 0.0)

	camera.h_offset = _current_h_offset + shake_x
	camera.v_offset = shake_y


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta


func _handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity


func _handle_movement(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis: Basis = camera_pivot.global_basis
	var back: Vector3 = Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
	var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var move_dir: Vector3 = (right * input_dir.x + back * input_dir.y).normalized()

	var is_sprinting: bool = Input.is_action_pressed("sprint") and move_dir != Vector3.ZERO and not _is_aiming
	var target_speed: float = sprint_speed if is_sprinting else walk_speed
	if _is_aiming:
		target_speed *= aim_speed_multiplier

	var accel: float = acceleration if is_on_floor() else air_acceleration
	var weight: float = clampf(accel * delta, 0.0, 1.0)

	velocity.x = lerpf(velocity.x, move_dir.x * target_speed, weight)
	velocity.z = lerpf(velocity.z, move_dir.z * target_speed, weight)

	if _face_camera:
		visuals.rotation.y = lerp_angle(visuals.rotation.y, camera_pivot.rotation.y, clampf(turn_speed * 1.6 * delta, 0.0, 1.0))
	elif move_dir.length_squared() > 0.001:
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		visuals.rotation.y = lerp_angle(visuals.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
