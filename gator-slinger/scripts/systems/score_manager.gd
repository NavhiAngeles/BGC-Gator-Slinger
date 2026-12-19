class_name ScoreManager
extends Node

@export var points_per_hit: int = 10
@export var headshot_hit_bonus: int = 15
@export var points_per_gator: int = 100
@export var headshot_kill_bonus: int = 50
@export var jail_capture_bonus: int = 150
@export var combo_window: float = 3.0
@export var max_combo_multiplier: int = 5

var score: int = 0
var combo_multiplier: int = 1
var is_new_high_score: bool = false

var _combo_timer: float = 0.0
var _hit_streak: int = 0


func _ready() -> void:
	GameEvents.gator_hit.connect(_on_gator_hit)
	GameEvents.gator_killed.connect(_on_gator_defeated)
	GameEvents.gator_knocked_out.connect(_on_gator_defeated)
	GameEvents.gator_jailed.connect(_on_gator_jailed)
	call_deferred("_broadcast_score")


func _process(delta: float) -> void:
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_hit_streak = 0
			if combo_multiplier != 1:
				combo_multiplier = 1
				_broadcast_score()


func _on_gator_hit(_world_pos: Vector3, _damage: int, is_headshot: bool) -> void:
	_hit_streak += 1
	_combo_timer = combo_window
	combo_multiplier = mini(_hit_streak, max_combo_multiplier)

	var base_pts: int = points_per_hit + (headshot_hit_bonus if is_headshot else 0)
	_add_score(base_pts * combo_multiplier)


func _on_gator_defeated(_gator: Node, was_headshot: bool) -> void:
	var base_pts: int = points_per_gator + (headshot_kill_bonus if was_headshot else 0)
	_add_score(base_pts * combo_multiplier)


func _on_gator_jailed(_gator: Node, _total_jailed: int) -> void:
	_add_score(jail_capture_bonus)


func _add_score(points: int) -> void:
	score += points
	if SaveManager.submit_score(score):
		is_new_high_score = true
	_broadcast_score()


func _broadcast_score() -> void:
	GameEvents.score_changed.emit(score, SaveManager.high_score, combo_multiplier)
