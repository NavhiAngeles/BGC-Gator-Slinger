class_name GatorCarrier
extends Area3D

signal carried_gator_changed(gator: Gator)

@export var player: Player
@export var carry_marker: Marker3D

var carried_gator: Gator = null
var _nearby_ko_gators: Array[Gator] = []


func _ready() -> void:
	var parent_node: Node = get_parent()
	if player == null and parent_node is Player:
		player = parent_node as Player
	if carry_marker == null and parent_node != null:
		carry_marker = parent_node.get_node_or_null("Visuals/CarryMarker") as Marker3D

	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	if player != null:
		player.died.connect(_on_player_died)


func _process(_delta: float) -> void:
	if carried_gator != null and not is_instance_valid(carried_gator):
		carried_gator = null
		_broadcast_state()
		return

	if carried_gator != null:
		_broadcast_state()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.is_dead or get_tree().paused:
		return

	if event.is_action_pressed("pickup"):
		if carried_gator == null and try_pickup_nearest_ko_gator():
			get_viewport().set_input_as_handled()


func is_carrying() -> bool:
	return carried_gator != null and is_instance_valid(carried_gator)


func try_pickup_nearest_ko_gator() -> bool:
	_prune_nearby()
	if _nearby_ko_gators.is_empty() or carry_marker == null:
		_broadcast_state()
		return false

	var closest: Gator = _get_closest_gator()
	if closest == null:
		_broadcast_state()
		return false

	_nearby_ko_gators.erase(closest)
	carried_gator = closest
	carried_gator.start_carried(carry_marker)
	AudioManager.play_sfx("rock_pickup", global_position, 0.06)
	carried_gator_changed.emit(carried_gator)
	_broadcast_state()
	return true


func deposit_into_jail(jail: GatorJail) -> void:
	if not is_carrying() or jail == null:
		return
	var gator_to_jail: Gator = carried_gator
	carried_gator = null
	jail.deposit_gator(gator_to_jail)
	carried_gator_changed.emit(null)
	_broadcast_state()


func _on_player_died() -> void:
	if is_carrying() and player != null:
		var dropped: Gator = carried_gator
		carried_gator = null
		dropped.drop_knocked_out(player.global_position)
		carried_gator_changed.emit(null)
		_broadcast_state()


func _on_area_entered(area: Area3D) -> void:
	var gator: Gator = area.get_parent() as Gator
	if gator != null and gator.is_capturable() and not _nearby_ko_gators.has(gator):
		_nearby_ko_gators.append(gator)
		_broadcast_state()


func _on_area_exited(area: Area3D) -> void:
	var gator: Gator = area.get_parent() as Gator
	if gator != null:
		_nearby_ko_gators.erase(gator)
		_broadcast_state()


func _prune_nearby() -> void:
	for i: int in range(_nearby_ko_gators.size() - 1, -1, -1):
		var g: Gator = _nearby_ko_gators[i]
		if not is_instance_valid(g) or not g.is_capturable():
			_nearby_ko_gators.remove_at(i)


func _get_closest_gator() -> Gator:
	var closest: Gator = null
	var best_dist_sq: float = INF
	for g: Gator in _nearby_ko_gators:
		var d_sq: float = global_position.distance_squared_to(g.global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			closest = g
	return closest


func _broadcast_state() -> void:
	_prune_nearby()
	var jail_dist: float = -1.0
	if is_carrying():
		var jail: Node3D = get_tree().get_first_node_in_group("gator_jail") as Node3D
		if jail != null:
			jail_dist = global_position.distance_to(jail.global_position)
	GameEvents.carry_state_changed.emit(is_carrying(), not _nearby_ko_gators.is_empty(), jail_dist)
