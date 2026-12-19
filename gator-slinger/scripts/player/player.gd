class_name Player
extends CharacterBody3D

signal mouse_capture_changed(is_captured: bool)
signal health_changed(current: int, max_health: int)
signal damaged(amount: int)
signal died()

@export_group("Health")
@export var max_health: int = 100
@export var invulnerability_time: float = 0.6

@export_group("Movement")
@export var walk_speed: float = 5.5
@export var sprint_speed: float = 9.0
@export var aim_speed_multiplier: float = 0.65
@export var speed_boost_multiplier: float = 1.45
@export var acceleration: float = 12.0
@export var air_acceleration: float = 4.0
@export var jump_velocity: float = 5.5
@export var turn_speed: float = 10.0
@export var walk_step_interval: float = 0.44
@export var sprint_step_interval: float = 0.29

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0025
@export_range(-85.0, 0.0, 0.5, "suffix:°") var min_pitch_deg: float = -65.0
@export_range(0.0, 85.0, 0.5, "suffix:°") var max_pitch_deg: float = 45.0
@export var default_fov: float = 75.0
@export var aim_fov: float = 50.0
@export var default_spring_length: float = 4.0
@export var aim_spring_length: float = 2.6
@export var default_camera_h_offset: float = 0.62
@export var aim_camera_h_offset: float = 0.72
@export var default_camera_v_offset: float = 0.22
@export var aim_camera_v_offset: float = 0.16
@export var aim_transition_speed: float = 12.0
@export var shake_decay: float = 6.0

@onready var visuals: Node3D = $Visuals
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var combat_controller: CombatController = $CombatController
@onready var rock_pickup: RockPickup = $PickupDetector

var current_health: int = 100
var is_dead: bool = false

var _invuln_timer: float = 0.0
var _step_timer: float = 0.0
var _golden_rock_timer: float = 0.0
var _speed_boost_timer: float = 0.0
var _is_aiming: bool = false
var _face_camera: bool = false
var _current_h_offset: float = 0.62
var _current_v_offset: float = 0.22
var _shake_trauma: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _anim_player: AnimationPlayer
var _anim_map: Dictionary = {}
var _current_anim_key: String = ""
var _oneshot_anim_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	add_to_group("player")
	current_health = max_health

	_apply_saved_settings()
	_update_camera_aspect()
	GameEvents.settings_changed.connect(_apply_saved_settings)
	GameEvents.pause_toggled.connect(_on_pause_toggled)
	GameEvents.viewport_resized.connect(_on_viewport_resized)

	# SpringArm3D is nested under CameraPivot, so exclude the player body explicitly.
	spring_arm.add_excluded_object(get_rid())
	if combat_controller != null:
		combat_controller.aim_changed.connect(set_aiming)
		combat_controller.face_camera_changed.connect(set_face_camera)
		combat_controller.camera_shake_requested.connect(add_camera_shake)
		combat_controller.shot_fired.connect(_on_shot_fired)

	_setup_character_animations()
	_set_mouse_captured(true)
	call_deferred("_broadcast_initial_state")


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or get_tree().paused:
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
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - delta, 0.0)
	if _oneshot_anim_timer > 0.0:
		_oneshot_anim_timer = maxf(_oneshot_anim_timer - delta, 0.0)
	_update_powerups(delta)
	_update_camera_aim_and_shake(delta)
	_update_character_animation()


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
		move_and_slide()
		return

	_handle_jump()
	_handle_movement(delta)
	move_and_slide()
	_update_footsteps(delta)


func take_damage(amount: int, _source: Node = null) -> void:
	if is_dead or amount <= 0 or _invuln_timer > 0.0:
		return

	_invuln_timer = invulnerability_time
	current_health = maxi(current_health - amount, 0)
	add_camera_shake(0.18)
	AudioManager.play_sfx("player_hurt", global_position, 0.08)

	_broadcast_health()
	damaged.emit(amount)
	GameEvents.player_damaged.emit(amount)

	if current_health <= 0:
		_die()
	else:
		_play_first_oneshot(["HitRecieve", "HitReact"], 0.35)


func apply_powerup(powerup_type: PowerUp.Type, duration: float, bundle_amount: int = 5) -> void:
	match powerup_type:
		PowerUp.Type.GOLDEN_ROCK:
			_golden_rock_timer = maxf(_golden_rock_timer, duration)
		PowerUp.Type.ROCK_BUNDLE:
			if rock_pickup != null:
				rock_pickup.add_rocks(bundle_amount)
		PowerUp.Type.SPEED_BOOST:
			_speed_boost_timer = maxf(_speed_boost_timer, duration)
	GameEvents.powerup_status_changed.emit(_golden_rock_timer, _speed_boost_timer)


func has_golden_rock() -> bool:
	return _golden_rock_timer > 0.0


func get_camera() -> Camera3D:
	return camera


func set_aiming(aiming: bool) -> void:
	_is_aiming = aiming


func set_face_camera(should_face: bool) -> void:
	_face_camera = should_face


func add_camera_shake(strength: float) -> void:
	_shake_trauma = minf(_shake_trauma + strength, 0.35)


func _apply_saved_settings() -> void:
	mouse_sensitivity = SaveManager.mouse_sensitivity
	default_fov = SaveManager.fov
	aim_fov = maxf(default_fov - 25.0, 35.0)


func _on_viewport_resized(_new_size: Vector2i) -> void:
	_update_camera_aspect()


func _update_camera_aspect() -> void:
	if camera == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0:
		camera.keep_aspect = Camera3D.KEEP_WIDTH if vp_size.x < vp_size.y else Camera3D.KEEP_HEIGHT


func _on_pause_toggled(is_paused: bool) -> void:
	if is_dead:
		return
	_set_mouse_captured(not is_paused)


func _on_shot_fired(_rock: Rock, mode: CombatController.Mode) -> void:
	if mode == CombatController.Mode.SLINGSHOT:
		_play_first_oneshot(["Gun_Shoot", "Idle_Gun_Shoot", "Punch_Right", "Punch"], 0.25)
	else:
		_play_first_oneshot(["Punch_Right", "Punch", "Sword_Slash"], 0.28)


func _die() -> void:
	is_dead = true
	_is_aiming = false
	_face_camera = false
	_golden_rock_timer = 0.0
	_speed_boost_timer = 0.0
	_set_mouse_captured(false)
	_play_anim("Death", 0.15)
	died.emit()
	GameEvents.player_died.emit()


func _broadcast_initial_state() -> void:
	_broadcast_health()
	GameEvents.powerup_status_changed.emit(_golden_rock_timer, _speed_boost_timer)


func _broadcast_health() -> void:
	health_changed.emit(current_health, max_health)
	GameEvents.player_health_changed.emit(current_health, max_health)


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


func _update_powerups(delta: float) -> void:
	var changed: bool = false
	if _golden_rock_timer > 0.0:
		_golden_rock_timer = maxf(_golden_rock_timer - delta, 0.0)
		changed = true
	if _speed_boost_timer > 0.0:
		_speed_boost_timer = maxf(_speed_boost_timer - delta, 0.0)
		changed = true
	if changed:
		GameEvents.powerup_status_changed.emit(_golden_rock_timer, _speed_boost_timer)


func _update_camera_aim_and_shake(delta: float) -> void:
	var weight: float = clampf(aim_transition_speed * delta, 0.0, 1.0)
	var boost_fov: float = 5.0 if (_speed_boost_timer > 0.0 and not _is_aiming) else 0.0
	var target_fov: float = aim_fov if _is_aiming else (default_fov + boost_fov)
	var target_length: float = aim_spring_length if _is_aiming else default_spring_length
	var target_h_offset: float = aim_camera_h_offset if _is_aiming else default_camera_h_offset
	var target_v_offset: float = aim_camera_v_offset if _is_aiming else default_camera_v_offset

	camera.fov = lerpf(camera.fov, target_fov, weight)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_length, weight)
	_current_h_offset = lerpf(_current_h_offset, target_h_offset, weight)
	_current_v_offset = lerpf(_current_v_offset, target_v_offset, weight)

	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if _shake_trauma > 0.001:
		shake_x = _rng.randf_range(-_shake_trauma, _shake_trauma)
		shake_y = _rng.randf_range(-_shake_trauma, _shake_trauma)
		_shake_trauma = maxf(_shake_trauma - shake_decay * delta, 0.0)

	camera.h_offset = _current_h_offset + shake_x
	camera.v_offset = _current_v_offset + shake_y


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
	if _speed_boost_timer > 0.0:
		target_speed *= speed_boost_multiplier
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


func _update_footsteps(delta: float) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horiz_speed < 0.8:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		var is_sprinting_now: bool = horiz_speed > walk_speed + 0.8
		_step_timer = sprint_step_interval if is_sprinting_now else walk_step_interval
		AudioManager.play_sfx("footstep", global_position, 0.14, -4.0)


func _setup_character_animations() -> void:
	_anim_player = _find_animation_player(visuals)
	if _anim_player == null:
		return

	var looping_keys: PackedStringArray = PackedStringArray([
		"Idle", "Idle_Neutral", "Walk", "Run",
		"Idle_Hold", "Walk_Hold", "Run_Hold",
		"Idle_Gun", "Idle_Gun_Pointing", "Run_Shoot", "Jump_Idle"
	])

	for anim_name: StringName in _anim_player.get_animation_list():
		var full_name: String = String(anim_name)
		var short_key: String = full_name.get_slice("|", full_name.get_slice_count("|") - 1)
		_anim_map[short_key] = anim_name
		if looping_keys.has(short_key):
			var anim: Animation = _anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR


func _update_character_animation() -> void:
	if _anim_player == null or is_dead or _oneshot_anim_timer > 0.0:
		return

	if not is_on_floor():
		_play_first_anim(["Jump", "Jump_Idle", "Run"], 0.12)
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var holding: bool = combat_controller != null and combat_controller.mode == CombatController.Mode.SLINGSHOT

	if horiz_speed > walk_speed + 0.9:
		if holding:
			_play_first_anim(["Run_Shoot", "Run_Hold", "Run"], 0.15)
		else:
			_play_first_anim(["Run", "Walk"], 0.15)
	elif horiz_speed > 0.5:
		if holding and _is_aiming:
			_play_first_anim(["Run_Shoot", "Walk_Hold", "Walk"], 0.15)
		else:
			_play_first_anim(["Walk", "Run"], 0.15)
	else:
		if holding and (_is_aiming or _face_camera):
			_play_first_anim(["Idle_Gun_Pointing", "Idle_Gun", "Idle_Hold", "Idle"], 0.15)
		elif holding:
			_play_first_anim(["Idle_Gun", "Idle_Hold", "Idle"], 0.18)
		else:
			_play_first_anim(["Idle", "Idle_Neutral"], 0.18)


func _play_first_oneshot(keys: Array[String], lock_time: float) -> void:
	for k: String in keys:
		if _anim_map.has(k):
			_play_oneshot_anim(k, lock_time)
			return


func _play_first_anim(keys: Array[String], blend: float) -> void:
	for k: String in keys:
		if _anim_map.has(k):
			_play_anim(k, blend)
			return


func _play_oneshot_anim(key: String, lock_time: float) -> void:
	if _anim_player == null or not _anim_map.has(key):
		return
	_oneshot_anim_timer = lock_time
	_current_anim_key = key
	_anim_player.play(_anim_map[key] as StringName, 0.08)


func _play_anim(key: String, blend: float) -> void:
	if _anim_player == null or _current_anim_key == key:
		return
	if not _anim_map.has(key):
		return
	_current_anim_key = key
	_anim_player.play(_anim_map[key] as StringName, blend)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null
