class_name CombatController
extends Node

enum Mode {
	HAND_THROW,
	SLINGSHOT,
}

signal aim_changed(is_aiming: bool)
signal face_camera_changed(should_face: bool)
signal camera_shake_requested(strength: float)
signal shot_fired(rock: Rock, mode: Mode)

@export_group("References")
@export var player: Player
@export var rock_pickup: RockPickup
@export var muzzle_marker: Marker3D
@export var slingshot_visual: Node3D
@export var slingshot_band: Node3D
@export var trajectory_preview: TrajectoryPreview
@export var rock_scene: PackedScene

@export_group("Hand Throw (Mode A)")
@export var hand_min_speed: float = 9.0
@export var hand_max_speed: float = 19.0
@export var hand_charge_time: float = 0.9
@export var hand_upward_bias: float = 0.28
@export var hand_shake_strength: float = 0.04

@export_group("Slingshot (Mode B)")
@export var slingshot_min_speed: float = 24.0
@export var slingshot_max_speed: float = 44.0
@export var slingshot_charge_time: float = 0.65
@export var slingshot_upward_bias: float = 0.04
@export var slingshot_shake_strength: float = 0.11

@export_group("Aiming")
@export var aim_ray_distance: float = 80.0
@export var min_aim_distance: float = 3.0
@export var aim_collision_mask: int = 17

var mode: Mode = Mode.HAND_THROW
var _is_aiming: bool = false
var _is_charging: bool = false
var _charge_ratio: float = 0.0
var _band_rest_z: float = 0.02


func _ready() -> void:
	_resolve_fallback_references()
	if slingshot_band != null:
		_band_rest_z = slingshot_band.position.z
	if player != null:
		player.mouse_capture_changed.connect(_on_mouse_capture_changed)
		player.died.connect(_cancel_actions)
	_update_slingshot_visual()
	call_deferred("_broadcast_initial_state")


func _resolve_fallback_references() -> void:
	var parent_node: Node = get_parent()
	if player == null and parent_node is Player:
		player = parent_node as Player
	if rock_pickup == null and parent_node != null:
		rock_pickup = parent_node.get_node_or_null("PickupDetector") as RockPickup
	if trajectory_preview == null and parent_node != null:
		trajectory_preview = parent_node.get_node_or_null("TrajectoryPreview") as TrajectoryPreview
	if muzzle_marker == null and parent_node != null:
		muzzle_marker = parent_node.get_node_or_null("Visuals/HandMarker/MuzzleMarker") as Marker3D
	if slingshot_visual == null and parent_node != null:
		slingshot_visual = parent_node.get_node_or_null("Visuals/HandMarker/SlingshotMesh") as Node3D
	if slingshot_band == null and slingshot_visual != null:
		slingshot_band = slingshot_visual.get_node_or_null("Band") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.is_dead or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event.is_action_pressed("switch_mode"):
		_toggle_mode()
		return

	match mode:
		Mode.HAND_THROW:
			_handle_hand_throw_input(event)
		Mode.SLINGSHOT:
			_handle_slingshot_input(event)


func _process(delta: float) -> void:
	if player == null or player.is_dead or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if _is_charging:
		# Safety fallback: if shoot button was released outside _unhandled_input, fire cleanly.
		if not Input.is_action_pressed("shoot"):
			_fire_current_mode()
			if mode == Mode.HAND_THROW or not _is_aiming:
				face_camera_changed.emit(false)
			if mode == Mode.SLINGSHOT and not _is_aiming:
				GameEvents.aim_state_changed.emit(false)
			return

		var charge_duration: float = hand_charge_time if mode == Mode.HAND_THROW else slingshot_charge_time
		_charge_ratio = minf(_charge_ratio + delta / maxf(charge_duration, 0.05), 1.0)
		GameEvents.charge_changed.emit(_charge_ratio, true)

	_update_slingshot_band()
	_update_trajectory_preview()


func _toggle_mode() -> void:
	_cancel_actions()
	mode = Mode.SLINGSHOT if mode == Mode.HAND_THROW else Mode.HAND_THROW
	_update_slingshot_visual()
	_play_mode_switch_sound()
	GameEvents.weapon_mode_changed.emit(_get_mode_label())


func _handle_hand_throw_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot"):
		if rock_pickup == null or not rock_pickup.has_rocks():
			_play_empty_sound()
			GameEvents.hud_notice_requested.emit("No rocks! Pick up rocks in planters/parks [E]")
			return
		_start_charge()
		face_camera_changed.emit(true)
	elif event.is_action_released("shoot") and _is_charging:
		_fire_current_mode()
		face_camera_changed.emit(false)


func _handle_slingshot_input(event: InputEvent) -> void:
	if event.is_action_pressed("aim"):
		_set_aiming(true)
	elif event.is_action_released("aim"):
		# Only exit ADS zoom; do not cancel an active LMB pullback so shots are never eaten.
		_set_aiming(false)
		if _is_charging:
			face_camera_changed.emit(true)
			GameEvents.aim_state_changed.emit(true)
	elif event.is_action_pressed("shoot"):
		if rock_pickup == null or not rock_pickup.has_rocks():
			_play_empty_sound()
			GameEvents.hud_notice_requested.emit("No rocks! Pick up rocks in planters/parks [E]")
			return
		_start_charge()
		face_camera_changed.emit(true)
		GameEvents.aim_state_changed.emit(true)
	elif event.is_action_released("shoot") and _is_charging:
		_fire_current_mode()
		if not _is_aiming:
			face_camera_changed.emit(false)
			GameEvents.aim_state_changed.emit(false)


func _set_aiming(aiming: bool) -> void:
	if _is_aiming == aiming:
		return
	_is_aiming = aiming
	aim_changed.emit(_is_aiming)
	face_camera_changed.emit(_is_aiming or _is_charging)
	GameEvents.aim_state_changed.emit(_is_aiming or _is_charging)


func _start_charge() -> void:
	_is_charging = true
	_charge_ratio = 0.0
	GameEvents.charge_changed.emit(0.0, true)
	_play_draw_sound()


func _stop_charge() -> void:
	if not _is_charging and _charge_ratio == 0.0:
		return
	_is_charging = false
	_charge_ratio = 0.0
	GameEvents.charge_changed.emit(0.0, false)


func _cancel_actions() -> void:
	_stop_charge()
	if _is_aiming:
		_set_aiming(false)
	else:
		face_camera_changed.emit(false)
		GameEvents.aim_state_changed.emit(false)
	if trajectory_preview != null:
		trajectory_preview.hide_trajectory()


func _fire_current_mode() -> void:
	var power: float = _charge_ratio
	_stop_charge()

	if rock_scene == null or rock_pickup == null or muzzle_marker == null or player == null:
		return
	if not rock_pickup.consume_rock():
		_play_empty_sound()
		GameEvents.hud_notice_requested.emit("No rocks! Pick up rocks in planters/parks [E]")
		return

	var launch_velocity: Vector3 = _compute_launch_velocity(power)
	var rock: Rock = rock_scene.instantiate() as Rock
	if rock == null:
		return

	rock.state = Rock.State.FLYING
	var spawn_parent: Node = get_tree().current_scene
	if spawn_parent == null:
		spawn_parent = player.get_parent()
	spawn_parent.add_child(rock)
	rock.global_position = muzzle_marker.global_position
	if player.has_golden_rock():
		rock.apply_golden_buff()
	rock.launch(launch_velocity)

	var shake: float = hand_shake_strength if mode == Mode.HAND_THROW else slingshot_shake_strength
	camera_shake_requested.emit(shake)

	if mode == Mode.HAND_THROW:
		_play_throw_sound()
	else:
		_play_slingshot_fire_sound()

	shot_fired.emit(rock, mode)


func _compute_launch_velocity(charge_ratio: float) -> Vector3:
	var camera: Camera3D = player.get_camera()
	var muzzle_pos: Vector3 = muzzle_marker.global_position
	var cam_origin: Vector3 = camera.global_position
	var cam_forward: Vector3 = -camera.global_basis.z

	var target_point: Vector3 = cam_origin + cam_forward * aim_ray_distance
	var space_state: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam_origin,
		target_point,
		aim_collision_mask
	)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		if cam_origin.distance_to(hit_pos) >= min_aim_distance:
			target_point = hit_pos

	var aim_dir: Vector3 = (target_point - muzzle_pos).normalized()
	var upward_bias: float = hand_upward_bias if mode == Mode.HAND_THROW else slingshot_upward_bias
	var launch_dir: Vector3 = (aim_dir + Vector3.UP * upward_bias).normalized()

	var min_spd: float = hand_min_speed if mode == Mode.HAND_THROW else slingshot_min_speed
	var max_spd: float = hand_max_speed if mode == Mode.HAND_THROW else slingshot_max_speed
	var speed: float = lerpf(min_spd, max_spd, charge_ratio)
	return launch_dir * speed


func _update_trajectory_preview() -> void:
	if trajectory_preview == null or player == null or muzzle_marker == null or rock_pickup == null:
		return

	var should_show: bool = rock_pickup.has_rocks() and (
		(mode == Mode.SLINGSHOT and (_is_aiming or _is_charging))
		or (mode == Mode.HAND_THROW and _is_charging)
	)
	if not should_show:
		trajectory_preview.hide_trajectory()
		return

	var preview_velocity: Vector3 = _compute_launch_velocity(_charge_ratio)
	trajectory_preview.show_trajectory(
		muzzle_marker.global_position,
		preview_velocity,
		player.get_gravity(),
		[player.get_rid()]
	)


func _update_slingshot_visual() -> void:
	if slingshot_visual != null:
		slingshot_visual.visible = (mode == Mode.SLINGSHOT)


func _update_slingshot_band() -> void:
	if slingshot_band == null:
		return
	var pull: float = _charge_ratio if (mode == Mode.SLINGSHOT and _is_charging) else 0.0
	slingshot_band.position.z = lerpf(_band_rest_z, _band_rest_z + 0.22, pull)


func _broadcast_initial_state() -> void:
	GameEvents.weapon_mode_changed.emit(_get_mode_label())
	GameEvents.aim_state_changed.emit(false)
	GameEvents.charge_changed.emit(0.0, false)


func _get_mode_label() -> String:
	return "Hand Throw" if mode == Mode.HAND_THROW else "Slingshot"


func _on_mouse_capture_changed(is_captured: bool) -> void:
	if not is_captured:
		_cancel_actions()


# --- Audio Hooks (wired to AudioManager autoload) ---

func _play_mode_switch_sound() -> void:
	AudioManager.play_sfx("mode_switch", Vector3.ZERO, 0.05)


func _play_draw_sound() -> void:
	if mode == Mode.SLINGSHOT and muzzle_marker != null:
		AudioManager.play_sfx("slingshot_draw", muzzle_marker.global_position, 0.06)


func _play_throw_sound() -> void:
	var pos: Vector3 = muzzle_marker.global_position if muzzle_marker != null else Vector3.ZERO
	AudioManager.play_sfx("rock_throw", pos, 0.1)


func _play_slingshot_fire_sound() -> void:
	var pos: Vector3 = muzzle_marker.global_position if muzzle_marker != null else Vector3.ZERO
	AudioManager.play_sfx("slingshot_twang", pos, 0.08)


func _play_empty_sound() -> void:
	AudioManager.play_sfx("empty_click", Vector3.ZERO, 0.04)
