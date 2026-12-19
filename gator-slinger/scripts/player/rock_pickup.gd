class_name RockPickup
extends Area3D

signal rock_count_changed(current: int, max_count: int)
signal nearby_rock_changed(has_nearby: bool, is_full: bool)

@export var max_rocks: int = 10
@export var starting_rocks: int = 10

var rock_count: int = 0
var _nearby_rocks: Array[Rock] = []
var _highlighted_rock: Rock = null


func _ready() -> void:
	rock_count = clampi(starting_rocks, 0, max_rocks)
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	GameEvents.wave_started.connect(_on_wave_started)
	call_deferred("_broadcast_state")


func _process(_delta: float) -> void:
	_update_highlight()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pickup"):
		try_pickup_nearest()


func has_rocks() -> bool:
	return rock_count > 0


func consume_rock() -> bool:
	if rock_count <= 0:
		return false
	rock_count -= 1
	_emit_rock_count()
	_update_prompt()
	return true


func add_rocks(amount: int) -> int:
	if amount <= 0:
		return 0
	var before: int = rock_count
	rock_count = mini(rock_count + amount, max_rocks)
	var gained: int = rock_count - before
	_emit_rock_count()
	_update_prompt()
	if gained > 0:
		GameEvents.rock_picked_up.emit(gained)
	return gained


func refill_rocks() -> void:
	rock_count = max_rocks
	_emit_rock_count()
	_update_prompt()


func try_pickup_nearest() -> bool:
	_prune_invalid_rocks()
	if _nearby_rocks.is_empty() or rock_count >= max_rocks:
		_update_prompt()
		return false

	var closest: Rock = _get_closest_rock()
	if closest == null:
		_update_prompt()
		return false

	if _highlighted_rock == closest:
		_highlighted_rock = null

	_nearby_rocks.erase(closest)
	closest.collect()
	rock_count += 1
	AudioManager.play_sfx("rock_pickup", global_position, 0.1)
	_emit_rock_count()
	_update_prompt()
	GameEvents.rock_picked_up.emit(1)
	return true


func _on_wave_started(_wave: int, _total_gators: int) -> void:
	refill_rocks()


func _broadcast_state() -> void:
	_emit_rock_count()
	_update_prompt()


func _emit_rock_count() -> void:
	rock_count_changed.emit(rock_count, max_rocks)
	GameEvents.rock_count_changed.emit(rock_count, max_rocks)


func _update_prompt() -> void:
	_prune_invalid_rocks()
	var has_nearby: bool = not _nearby_rocks.is_empty()
	var is_full: bool = rock_count >= max_rocks
	nearby_rock_changed.emit(has_nearby, is_full)
	GameEvents.pickup_prompt_changed.emit(has_nearby, is_full)
	_update_highlight()


func _update_highlight() -> void:
	_prune_invalid_rocks()
	var next_target: Rock = _get_closest_rock()
	var is_full: bool = rock_count >= max_rocks
	if _highlighted_rock != next_target:
		if is_instance_valid(_highlighted_rock):
			_highlighted_rock.set_highlighted(false)
		_highlighted_rock = next_target
	if is_instance_valid(_highlighted_rock):
		_highlighted_rock.set_highlighted(true, is_full)


func _prune_invalid_rocks() -> void:
	for i: int in range(_nearby_rocks.size() - 1, -1, -1):
		var rock: Rock = _nearby_rocks[i]
		if not is_instance_valid(rock) or not rock.is_pickable():
			_nearby_rocks.remove_at(i)


func _get_closest_rock() -> Rock:
	var closest: Rock = null
	var closest_dist_sq: float = INF
	for rock: Rock in _nearby_rocks:
		var dist_sq: float = global_position.distance_squared_to(rock.global_position)
		if dist_sq < closest_dist_sq:
			closest_dist_sq = dist_sq
			closest = rock
	return closest


func _on_area_entered(area: Area3D) -> void:
	var rock: Rock = area.get_parent() as Rock
	if rock != null and rock.is_pickable() and not _nearby_rocks.has(rock):
		_nearby_rocks.append(rock)
		_update_prompt()


func _on_area_exited(area: Area3D) -> void:
	var rock: Rock = area.get_parent() as Rock
	if rock != null:
		if rock == _highlighted_rock:
			rock.set_highlighted(false)
			_highlighted_rock = null
		_nearby_rocks.erase(rock)
		_update_prompt()
