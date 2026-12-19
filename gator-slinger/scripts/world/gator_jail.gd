class_name GatorJail
extends Node3D

signal gator_captured(gator: Gator, total_captured: int)

@export var max_visible_inmates: int = 12
@export var walk_half_bounds: Vector2 = Vector2(2.35, 1.55)

@onready var inmates_container: Node3D = $Inmates
@onready var drop_off_zone: Area3D = $DropOffZone
@onready var sign_label: Label3D = $SignLabel
@onready var zone_pad: MeshInstance3D = $DropOffZone/ZonePad

var captured_count: int = 0
var _inmates: Array[Gator] = []
var _pending_deposits: Array[Gator] = []
var _zone_mat: StandardMaterial3D
var _is_player_carrying: bool = false
var _pulse_time: float = 0.0


func _ready() -> void:
	add_to_group("gator_jail")
	drop_off_zone.body_entered.connect(_on_drop_off_body_entered)
	GameEvents.carry_state_changed.connect(_on_carry_state_changed)

	if zone_pad != null:
		var mat: Material = zone_pad.get_active_material(0)
		if mat is StandardMaterial3D:
			_zone_mat = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			zone_pad.material_override = _zone_mat

	_update_sign()


func _process(delta: float) -> void:
	if _zone_mat != null:
		if _is_player_carrying:
			_pulse_time += delta * 5.0
			var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
			_zone_mat.albedo_color = Color(0.2, 0.95, 0.45, lerpf(0.35, 0.72, pulse))
			_zone_mat.emission_energy_multiplier = lerpf(1.0, 2.6, pulse)
		else:
			_zone_mat.albedo_color = Color(0.95, 0.78, 0.18, 0.24)
			_zone_mat.emission_energy_multiplier = 0.35

	if _is_player_carrying:
		for body: Node3D in drop_off_zone.get_overlapping_bodies():
			if body is Player:
				_try_deposit_from_player(body as Player)
				break


func deposit_gator(gator: Gator) -> void:
	if gator == null or not is_instance_valid(gator):
		return
	if _inmates.has(gator) or _pending_deposits.has(gator):
		return
	_pending_deposits.append(gator)
	# Defer reparenting so it never runs inside a physics query flush (body_entered).
	call_deferred("_complete_deposit", gator)


func _complete_deposit(gator: Gator) -> void:
	_pending_deposits.erase(gator)
	if gator == null or not is_instance_valid(gator):
		return
	if _inmates.has(gator):
		return

	captured_count += 1

	# Keep the cage neat in later waves by replacing the oldest visible inmate if full.
	if _inmates.size() >= max_visible_inmates:
		var oldest: Gator = _inmates.pop_front() as Gator
		if is_instance_valid(oldest):
			oldest.queue_free()

	var slot_index: int = _inmates.size()
	var slot_pos: Vector3 = _get_inmate_slot(slot_index)
	var slot_yaw: float = _get_inmate_yaw(slot_index)

	gator.place_in_jail(inmates_container, slot_pos, slot_yaw, walk_half_bounds)
	_inmates.append(gator)

	_update_sign()
	AudioManager.play_sfx("gator_jailed", global_position, 0.06)
	gator_captured.emit(gator, captured_count)
	GameEvents.gator_jailed.emit(gator, captured_count)


func _on_drop_off_body_entered(body: Node3D) -> void:
	if body is Player:
		call_deferred("_try_deposit_from_player", body as Player)


func _try_deposit_from_player(player: Player) -> void:
	if player == null or not is_instance_valid(player) or player.is_dead:
		return
	var carrier: GatorCarrier = player.get_node_or_null("GatorCarrier") as GatorCarrier
	if carrier != null and carrier.is_carrying():
		carrier.deposit_into_jail(self)


func _on_carry_state_changed(is_carrying: bool, _has_nearby: bool, _dist: float) -> void:
	_is_player_carrying = is_carrying


func _get_inmate_slot(index: int) -> Vector3:
	# Place new inmates safely inside the roomy 7.0x5.4m cage floor (floor top y=0.18)
	var col: int = index % 3
	var row: int = (index / 3) % 3
	var x: float = (float(col) - 1.0) * 1.65
	var z: float = 0.85 - float(row) * 0.85
	return Vector3(x, 0.18, z)


func _get_inmate_yaw(index: int) -> float:
	# Face +Z (out through the front prison bars toward the plaza)
	var angles: Array[float] = [PI, PI - 0.22, PI + 0.22]
	return angles[index % angles.size()]


func _update_sign() -> void:
	if sign_label != null:
		sign_label.text = "GATOR JAIL\n%d Captured" % captured_count
