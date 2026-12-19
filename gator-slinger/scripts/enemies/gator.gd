class_name Gator
extends CharacterBody3D

enum AIState {
	WANDER,
	ALERT,
	CHASE,
	ATTACK,
	FLEE,
	STUNNED,
	KNOCKED_OUT,
	CARRIED,
	JAILED,
	DEAD,
}

signal damaged(amount: int, current_health: int, max_health: int, is_headshot: bool)
signal knocked_out(gator: Gator)
signal died(gator: Gator)
signal state_changed(new_state: AIState)

@export_group("Health")
@export var max_health: int = 100
@export_range(0.0, 0.5, 0.05) var flee_health_ratio: float = 0.25

@export_group("Movement & AI")
@export var wander_speed: float = 2.2
@export var chase_speed: float = 4.6
@export var flee_speed: float = 5.4
@export var turn_speed: float = 7.0
@export var wander_radius: float = 12.0
@export var wander_pause_min: float = 1.4
@export var wander_pause_max: float = 3.2
@export var detection_range: float = 15.0
@export var lose_interest_range: float = 22.0
@export var alert_duration: float = 0.65
@export var attack_range: float = 2.1
@export var attack_hit_range: float = 2.6
@export var bite_damage: int = 15
@export var attack_cooldown: float = 1.25
@export var flee_safe_distance: float = 18.0

@export_group("Hit Reaction")
@export var knockback_strength: float = 6.5
@export var knockback_upward: float = 2.6
@export var knockback_friction: float = 12.0
@export var stun_duration: float = 0.45
@export var headshot_stun_duration: float = 0.65
@export var hit_flash_duration: float = 0.14
@export var death_duration: float = 2.0

@onready var model_pivot: Node3D = $ModelPivot
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var body_hurtbox: HurtBox = $HurtBox
@onready var head_hurtbox: HurtBox = $HeadHurtBox
@onready var capture_area: Area3D = $CaptureArea
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var los_ray: RayCast3D = $LineOfSightRay
@onready var health_bar_anchor: Node3D = $HealthBarAnchor
@onready var health_viewport: SubViewport = $HealthBarAnchor/SubViewport
@onready var health_bar_sprite: Sprite3D = $HealthBarAnchor/HealthBarSprite
@onready var health_progress: ProgressBar = $HealthBarAnchor/SubViewport/HealthBarUI/VBoxContainer/HealthProgress
@onready var status_label: Label = $HealthBarAnchor/SubViewport/HealthBarUI/VBoxContainer/StatusLabel

var current_health: int = 100
var ai_state: AIState = AIState.WANDER

var _player: Player
var _home_position: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _repath_timer: float = 0.0
var _lost_sight_timer: float = 0.0
var _wander_idle_timer: float = 0.0
var _has_wander_target: bool = false
var _waddle_time: float = 0.0
var _status_override_active: bool = false
var _last_hit_was_headshot: bool = false

var _meshes: Array[MeshInstance3D] = []
var _flash_material: StandardMaterial3D
var _headshot_flash_material: StandardMaterial3D
var _flash_timer: Timer
var _status_timer: Timer
var _flip_tween: Tween
var _jailed_idle_phase: float = 0.0
var _jail_walk_bounds: Vector2 = Vector2(2.2, 1.45)
var _jail_target: Vector3 = Vector3.ZERO
var _jail_pause_timer: float = 0.0
var _jail_has_target: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	current_health = max_health
	_home_position = global_position
	_player = get_tree().get_first_node_in_group("player") as Player

	_collect_meshes(model_pivot)
	_tint_bowtie()
	_setup_flash_materials()
	_setup_timers()
	_setup_health_bar()

	body_hurtbox.hit_received.connect(_on_hurtbox_hit_received)
	head_hurtbox.hit_received.connect(_on_hurtbox_hit_received)


func _physics_process(delta: float) -> void:
	if ai_state == AIState.JAILED:
		_process_jailed(delta)
		return

	if ai_state in [AIState.DEAD, AIState.KNOCKED_OUT, AIState.CARRIED]:
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player

	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	if not is_on_floor():
		velocity += get_gravity() * delta

	match ai_state:
		AIState.WANDER:
			_process_wander(delta)
		AIState.ALERT:
			_process_alert(delta)
		AIState.CHASE:
			_process_chase(delta)
		AIState.ATTACK:
			_process_attack(delta)
		AIState.FLEE:
			_process_flee(delta)
		AIState.STUNNED:
			_process_stunned(delta)

	move_and_slide()
	_update_waddle(delta)


func apply_wave_scaling(speed_multiplier: float) -> void:
	wander_speed *= speed_multiplier
	chase_speed *= speed_multiplier
	flee_speed *= speed_multiplier


func is_capturable() -> bool:
	return ai_state == AIState.KNOCKED_OUT


func take_damage(amount: int, is_headshot: bool = false, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if ai_state in [AIState.DEAD, AIState.KNOCKED_OUT, AIState.CARRIED, AIState.JAILED] or amount <= 0:
		return

	_last_hit_was_headshot = is_headshot
	current_health = maxi(current_health - amount, 0)
	_update_health_bar(is_headshot, amount)
	_trigger_hit_flash(is_headshot)
	_apply_knockback(knockback_dir, is_headshot)
	AudioManager.play_sfx("gator_hiss", global_position, 0.1)

	var hit_pos: Vector3 = head_hurtbox.global_position if is_headshot else global_position + Vector3(0.0, 0.8, 0.0)
	damaged.emit(amount, current_health, max_health, is_headshot)
	GameEvents.gator_hit.emit(hit_pos, amount, is_headshot)

	if current_health <= 0:
		if not get_tree().get_nodes_in_group("gator_jail").is_empty():
			_enter_knocked_out()
		else:
			_die()
		return

	_enter_state(AIState.STUNNED)
	_state_timer = headshot_stun_duration if is_headshot else stun_duration


func start_carried(carry_anchor: Node3D) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_enter_state(AIState.CARRIED)
	capture_area.set_deferred("monitorable", false)
	body_collision.set_deferred("disabled", true)
	health_bar_anchor.visible = false
	velocity = Vector3.ZERO

	if get_parent() != null:
		get_parent().remove_child(self)
	carry_anchor.add_child(self)
	visible = true
	top_level = false
	position = Vector3.ZERO
	rotation = Vector3(0.0, PI * 0.5, 0.0)
	scale = Vector3.ONE * 0.52
	model_pivot.rotation = Vector3(0.0, 0.0, PI)
	model_pivot.position = Vector3(0.0, 0.18, 0.0)


func drop_knocked_out(world_pos: Vector3) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	var scene_root: Node = get_tree().current_scene
	if scene_root != null:
		if get_parent() != null:
			get_parent().remove_child(self)
		scene_root.add_child(self)
	visible = true
	scale = Vector3.ONE
	global_position = Vector3(world_pos.x, 0.0, world_pos.z)
	rotation = Vector3(0.0, rotation.y, 0.0)
	model_pivot.rotation = Vector3(0.0, 0.0, PI)
	model_pivot.position = Vector3(0.0, 0.34, 0.0)
	_enter_state(AIState.KNOCKED_OUT)
	capture_area.set_deferred("monitorable", true)
	health_bar_anchor.visible = true
	health_progress.visible = false
	status_label.text = "KO! [E] Carry"
	status_label.modulate = Color(1.0, 0.9, 0.25, 1.0)


func place_in_jail(
	jail_parent: Node3D,
	local_slot: Vector3,
	slot_yaw: float,
	walk_half_bounds: Vector2 = Vector2(2.2, 1.45)
) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flash_timer.stop()
	_status_timer.stop()
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = null

	_enter_state(AIState.JAILED)
	_jailed_idle_phase = _rng.randf_range(0.0, TAU)
	_jail_walk_bounds = walk_half_bounds
	_jail_has_target = false
	_jail_pause_timer = _rng.randf_range(0.4, 1.4)
	collision_layer = 0
	collision_mask = 0
	capture_area.set_deferred("monitorable", false)
	body_collision.set_deferred("disabled", true)
	body_hurtbox.set_deferred("monitorable", false)
	head_hurtbox.set_deferred("monitorable", false)
	health_bar_anchor.visible = false
	velocity = Vector3.ZERO

	if get_parent() != null:
		get_parent().remove_child(self)
	jail_parent.add_child(self)
	visible = true
	top_level = false
	scale = Vector3.ONE * 0.6
	position = local_slot
	rotation = Vector3(0.0, slot_yaw, 0.0)
	model_pivot.rotation = Vector3.ZERO
	model_pivot.position = Vector3(0.0, 0.45, 0.0)


func _process_jailed(delta: float) -> void:
	if not _jail_has_target:
		_jail_pause_timer -= delta
		_jailed_idle_phase += delta * 2.4
		model_pivot.rotation.y = sin(_jailed_idle_phase) * 0.14
		model_pivot.rotation.z = lerpf(model_pivot.rotation.z, 0.0, clampf(8.0 * delta, 0.0, 1.0))
		if _jail_pause_timer <= 0.0:
			_jail_target = Vector3(
				_rng.randf_range(-_jail_walk_bounds.x, _jail_walk_bounds.x),
				position.y,
				_rng.randf_range(-_jail_walk_bounds.y, _jail_walk_bounds.y)
			)
			_jail_has_target = true
		return

	var to_target: Vector3 = _jail_target - position
	to_target.y = 0.0
	if to_target.length() < 0.35:
		_jail_has_target = false
		_jail_pause_timer = _rng.randf_range(1.2, 2.8)
		return

	var move_dir: Vector3 = to_target.normalized()

	# Soft separation from sibling jailed gators so inmates don't overlap
	var parent_node: Node = get_parent()
	if parent_node != null:
		for sibling: Node in parent_node.get_children():
			if sibling == self or not (sibling is Gator):
				continue
			var other: Gator = sibling as Gator
			var away: Vector3 = position - other.position
			away.y = 0.0
			var dist: float = away.length()
			if dist > 0.001 and dist < 1.25:
				move_dir += away.normalized() * ((1.25 - dist) * 1.4)

	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		var jail_speed: float = 1.05
		position.x = clampf(position.x + move_dir.x * jail_speed * delta, -_jail_walk_bounds.x, _jail_walk_bounds.x)
		position.z = clampf(position.z + move_dir.z * jail_speed * delta, -_jail_walk_bounds.y, _jail_walk_bounds.y)
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(5.5 * delta, 0.0, 1.0))

		_waddle_time += delta * 6.5
		model_pivot.rotation.z = sin(_waddle_time) * 0.075
		model_pivot.rotation.y = lerpf(model_pivot.rotation.y, 0.0, clampf(6.0 * delta, 0.0, 1.0))


func _enter_knocked_out() -> void:
	_enter_state(AIState.KNOCKED_OUT)
	_flash_timer.stop()
	_status_timer.stop()
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = null

	body_collision.set_deferred("disabled", true)
	body_hurtbox.set_deferred("monitorable", false)
	head_hurtbox.set_deferred("monitorable", false)
	capture_area.set_deferred("monitorable", true)
	velocity = Vector3.ZERO

	health_bar_anchor.visible = true
	health_progress.visible = false
	status_label.text = "KO! [E] Carry"
	status_label.modulate = Color(1.0, 0.9, 0.25, 1.0)

	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = create_tween()
	_flip_tween.set_parallel(true)
	_flip_tween.tween_property(model_pivot, "rotation:z", PI, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_property(model_pivot, "position:y", 0.34, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	knocked_out.emit(self)
	GameEvents.gator_knocked_out.emit(self, _last_hit_was_headshot)


func _enter_state(new_state: AIState) -> void:
	if ai_state == new_state:
		return
	ai_state = new_state
	_repath_timer = 0.0

	match ai_state:
		AIState.WANDER:
			_has_wander_target = false
			_wander_idle_timer = _rng.randf_range(0.5, 1.5)
		AIState.ALERT:
			_state_timer = alert_duration
			_show_temp_status("!", Color(1.0, 0.78, 0.2, 1.0), alert_duration)
			AudioManager.play_sfx("gator_growl", global_position, 0.1)
		AIState.CHASE:
			_lost_sight_timer = 0.0
		AIState.FLEE:
			_show_temp_status("FLEE!", Color(0.55, 0.85, 1.0, 1.0), 1.0)
			_pick_flee_target()

	state_changed.emit(ai_state)


func _process_wander(delta: float) -> void:
	if _can_see_living_player():
		if _should_flee():
			_enter_state(AIState.FLEE)
		else:
			_enter_state(AIState.ALERT)
		return

	if not _is_nav_ready():
		_damp_horizontal_velocity(delta)
		return

	if not _has_wander_target:
		_damp_horizontal_velocity(delta)
		_wander_idle_timer -= delta
		if _wander_idle_timer <= 0.0:
			_pick_wander_target()
		return

	if nav_agent.is_navigation_finished():
		_has_wander_target = false
		_wander_idle_timer = _rng.randf_range(wander_pause_min, wander_pause_max)
		_damp_horizontal_velocity(delta)
		return

	_move_along_nav_path(wander_speed, delta)


func _process_alert(delta: float) -> void:
	_damp_horizontal_velocity(delta)
	if not _is_player_alive():
		_enter_state(AIState.WANDER)
		return

	_turn_toward(_player.global_position, delta, turn_speed * 1.4)
	_state_timer -= delta
	if _state_timer <= 0.0:
		if _should_flee():
			_enter_state(AIState.FLEE)
		elif global_position.distance_to(_player.global_position) <= lose_interest_range:
			_enter_state(AIState.CHASE)
		else:
			_enter_state(AIState.WANDER)


func _process_chase(delta: float) -> void:
	if not _is_player_alive():
		_enter_state(AIState.WANDER)
		return

	if _should_flee():
		_enter_state(AIState.FLEE)
		return

	var dist: float = global_position.distance_to(_player.global_position)
	if dist <= attack_range:
		_enter_state(AIState.ATTACK)
		return

	if dist > lose_interest_range and not _can_see_living_player():
		_lost_sight_timer += delta
		if _lost_sight_timer >= 3.0:
			_enter_state(AIState.WANDER)
			return
	else:
		_lost_sight_timer = 0.0

	if not _is_nav_ready():
		_damp_horizontal_velocity(delta)
		return

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		nav_agent.target_position = _player.global_position
		_repath_timer = 0.15

	_move_along_nav_path(chase_speed, delta)


func _process_attack(delta: float) -> void:
	_damp_horizontal_velocity(delta)
	if not _is_player_alive():
		_enter_state(AIState.WANDER)
		return

	if _should_flee():
		_enter_state(AIState.FLEE)
		return

	var dist: float = global_position.distance_to(_player.global_position)
	_turn_toward(_player.global_position, delta, turn_speed * 1.6)

	if dist > attack_range + 0.65:
		_enter_state(AIState.CHASE)
		return

	if _attack_cooldown_timer <= 0.0:
		_perform_snap_bite()


func _process_flee(delta: float) -> void:
	if not _is_player_alive():
		_enter_state(AIState.WANDER)
		return

	var dist: float = global_position.distance_to(_player.global_position)
	if dist >= flee_safe_distance:
		_enter_state(AIState.WANDER)
		return

	if not _is_nav_ready():
		_damp_horizontal_velocity(delta)
		return

	_repath_timer -= delta
	if _repath_timer <= 0.0 or nav_agent.is_navigation_finished():
		_pick_flee_target()
		_repath_timer = 0.6

	_move_along_nav_path(flee_speed, delta)


func _process_stunned(delta: float) -> void:
	_damp_horizontal_velocity(delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		if _should_flee():
			_enter_state(AIState.FLEE)
		elif _is_player_alive():
			_enter_state(AIState.CHASE)
		else:
			_enter_state(AIState.WANDER)


func _perform_snap_bite() -> void:
	_attack_cooldown_timer = attack_cooldown
	AudioManager.play_sfx("gator_hiss", global_position, 0.08)

	var bite_tween: Tween = create_tween()
	bite_tween.tween_property(model_pivot, "position:z", -0.35, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bite_tween.tween_property(model_pivot, "position:z", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if _is_player_alive() and global_position.distance_to(_player.global_position) <= attack_hit_range:
		_player.take_damage(bite_damage, self)


func _pick_wander_target() -> void:
	var nav_map: RID = nav_agent.get_navigation_map()
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(3.5, wander_radius)
	var candidate: Vector3 = _home_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	var closest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, candidate)
	nav_agent.target_position = closest
	_has_wander_target = true


func _pick_flee_target() -> void:
	if not _is_player_alive() or not _is_nav_ready():
		return
	var away_dir: Vector3 = global_position - _player.global_position
	away_dir.y = 0.0
	if away_dir.length_squared() < 0.01:
		away_dir = Vector3.FORWARD
	else:
		away_dir = away_dir.normalized()

	var nav_map: RID = nav_agent.get_navigation_map()
	var candidate: Vector3 = global_position + away_dir * 14.0
	nav_agent.target_position = NavigationServer3D.map_get_closest_point(nav_map, candidate)


func _move_along_nav_path(speed: float, delta: float) -> void:
	var next_pos: Vector3 = nav_agent.get_next_path_position()
	var dir: Vector3 = next_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		_damp_horizontal_velocity(delta)
		return

	dir = dir.normalized()
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(8.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(8.0 * delta, 0.0, 1.0))
	_turn_toward(next_pos, delta, turn_speed)


func _damp_horizontal_velocity(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, knockback_friction * delta)


func _turn_toward(world_pos: Vector3, delta: float, rate: float) -> void:
	var dir: Vector3 = world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(rate * delta, 0.0, 1.0))


func _can_see_living_player() -> bool:
	if not _is_player_alive():
		return false
	var target_pos: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	if los_ray.global_position.distance_to(target_pos) > detection_range:
		return false
	los_ray.target_position = los_ray.to_local(target_pos)
	los_ray.force_raycast_update()
	return los_ray.is_colliding() and los_ray.get_collider() == _player


func _is_player_alive() -> bool:
	return _player != null and is_instance_valid(_player) and not _player.is_dead


func _should_flee() -> bool:
	return current_health > 0 and float(current_health) / float(max_health) <= flee_health_ratio


func _is_nav_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0


func _update_waddle(delta: float) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if ai_state in [AIState.WANDER, AIState.CHASE, AIState.FLEE] and horiz_speed > 0.35:
		_waddle_time += delta * (4.0 + horiz_speed * 1.6)
		model_pivot.rotation.z = sin(_waddle_time) * 0.065
	else:
		model_pivot.rotation.z = lerpf(model_pivot.rotation.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))


func _on_hurtbox_hit_received(damage: int, is_headshot: bool, knockback_dir: Vector3) -> void:
	take_damage(damage, is_headshot, knockback_dir)


func _apply_knockback(knockback_dir: Vector3, is_headshot: bool) -> void:
	var horizontal: Vector3 = Vector3(knockback_dir.x, 0.0, knockback_dir.z)
	if horizontal.length_squared() > 0.001:
		horizontal = horizontal.normalized()
	else:
		horizontal = global_basis.z

	var mult: float = 1.35 if is_headshot else 1.0
	velocity.x = horizontal.x * knockback_strength * mult
	velocity.z = horizontal.z * knockback_strength * mult
	velocity.y = maxf(velocity.y, knockback_upward * mult)


func _trigger_hit_flash(is_headshot: bool) -> void:
	var mat: StandardMaterial3D = _headshot_flash_material if is_headshot else _flash_material
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = mat
	_flash_timer.start(hit_flash_duration)


func _clear_hit_flash() -> void:
	if ai_state in [AIState.DEAD, AIState.KNOCKED_OUT, AIState.CARRIED, AIState.JAILED]:
		return
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = null


func _die() -> void:
	_enter_state(AIState.DEAD)
	_flash_timer.stop()
	_status_timer.stop()
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = null

	body_collision.set_deferred("disabled", true)
	body_hurtbox.set_deferred("monitorable", false)
	head_hurtbox.set_deferred("monitorable", false)
	capture_area.set_deferred("monitorable", false)
	health_bar_anchor.visible = false
	velocity = Vector3.ZERO

	died.emit(self)
	GameEvents.gator_killed.emit(self, _last_hit_was_headshot)

	var fade_materials: Array[StandardMaterial3D] = []
	for mesh_inst: MeshInstance3D in _meshes:
		var base_mat: Material = mesh_inst.get_active_material(0)
		var dup_mat: StandardMaterial3D
		if base_mat is StandardMaterial3D:
			dup_mat = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			dup_mat = StandardMaterial3D.new()
		dup_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh_inst.material_override = dup_mat
		fade_materials.append(dup_mat)

	var flip_time: float = minf(0.45, death_duration * 0.35)
	var fade_time: float = maxf(death_duration - flip_time, 0.2)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(model_pivot, "rotation:z", PI, flip_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(model_pivot, "position:y", 0.34, flip_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var fade_tween: Tween = create_tween()
	fade_tween.set_parallel(true)
	for mat: StandardMaterial3D in fade_materials:
		fade_tween.tween_property(mat, "albedo_color:a", 0.0, fade_time).set_delay(flip_time)
	fade_tween.chain().tween_callback(queue_free)


func _setup_health_bar() -> void:
	health_bar_sprite.texture = health_viewport.get_texture()
	health_progress.max_value = max_health
	health_progress.value = current_health
	status_label.text = "%d / %d" % [current_health, max_health]


func _update_health_bar(is_headshot: bool, amount: int) -> void:
	health_progress.max_value = max_health
	health_progress.value = current_health
	if is_headshot:
		_show_temp_status("HEADSHOT! -%d" % amount, Color(1.0, 0.9, 0.25, 1.0), 0.7)
	elif not _status_override_active:
		status_label.text = "%d / %d" % [current_health, max_health]
		status_label.modulate = Color.WHITE


func _show_temp_status(text: String, color: Color, duration: float) -> void:
	_status_override_active = true
	status_label.text = text
	status_label.modulate = color
	_status_timer.start(duration)


func _reset_status_label() -> void:
	if ai_state == AIState.KNOCKED_OUT:
		return
	_status_override_active = false
	status_label.text = "%d / %d" % [current_health, max_health]
	status_label.modulate = Color.WHITE


func _setup_flash_materials() -> void:
	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.35, 0.35, 1.0)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 0.25, 0.25, 1.0)
	_flash_material.emission_energy_multiplier = 0.8

	_headshot_flash_material = StandardMaterial3D.new()
	_headshot_flash_material.albedo_color = Color(1.0, 0.92, 0.3, 1.0)
	_headshot_flash_material.emission_enabled = true
	_headshot_flash_material.emission = Color(1.0, 0.85, 0.2, 1.0)
	_headshot_flash_material.emission_energy_multiplier = 1.2


func _setup_timers() -> void:
	_flash_timer = Timer.new()
	_flash_timer.one_shot = true
	_flash_timer.timeout.connect(_clear_hit_flash)
	add_child(_flash_timer)

	_status_timer = Timer.new()
	_status_timer.one_shot = true
	_status_timer.timeout.connect(_reset_status_label)
	add_child(_status_timer)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child)


func _tint_bowtie() -> void:
	var bowtie_root: Node = model_pivot.get_node_or_null("BowTie")
	if bowtie_root == null:
		return
	var bow_mat: StandardMaterial3D = StandardMaterial3D.new()
	bow_mat.albedo_color = Color(0.96, 0.14, 0.34, 1.0)
	bow_mat.roughness = 0.42
	_apply_surface_mat_recursive(bowtie_root, bow_mat)


func _apply_surface_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(s, mat)
	for child: Node in node.get_children():
		_apply_surface_mat_recursive(child, mat)
