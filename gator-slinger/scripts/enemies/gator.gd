class_name Gator
extends CharacterBody3D

signal damaged(amount: int, current_health: int, max_health: int, is_headshot: bool)
signal died(gator: Gator)

@export_group("Health")
@export var max_health: int = 100

@export_group("Hit Reaction")
@export var knockback_strength: float = 6.5
@export var knockback_upward: float = 2.6
@export var knockback_friction: float = 12.0
@export var hit_flash_duration: float = 0.14
@export var death_duration: float = 2.0

@onready var model_pivot: Node3D = $ModelPivot
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var body_hurtbox: HurtBox = $HurtBox
@onready var head_hurtbox: HurtBox = $HeadHurtBox
@onready var health_bar_anchor: Node3D = $HealthBarAnchor
@onready var health_viewport: SubViewport = $HealthBarAnchor/SubViewport
@onready var health_bar_sprite: Sprite3D = $HealthBarAnchor/HealthBarSprite
@onready var health_progress: ProgressBar = $HealthBarAnchor/SubViewport/HealthBarUI/VBoxContainer/HealthProgress
@onready var status_label: Label = $HealthBarAnchor/SubViewport/HealthBarUI/VBoxContainer/StatusLabel

var current_health: int = 100
var _is_dead: bool = false
var _meshes: Array[MeshInstance3D] = []
var _flash_material: StandardMaterial3D
var _headshot_flash_material: StandardMaterial3D
var _flash_timer: Timer
var _status_timer: Timer


func _ready() -> void:
	current_health = max_health
	_collect_meshes(model_pivot)
	_setup_flash_materials()
	_setup_timers()
	_setup_health_bar()

	body_hurtbox.hit_received.connect(_on_hurtbox_hit_received)
	head_hurtbox.hit_received.connect(_on_hurtbox_hit_received)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, knockback_friction * delta)
	move_and_slide()


func take_damage(amount: int, is_headshot: bool = false, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if _is_dead or amount <= 0:
		return

	current_health = maxi(current_health - amount, 0)
	_update_health_bar(is_headshot, amount)
	_trigger_hit_flash(is_headshot)
	_apply_knockback(knockback_dir, is_headshot)

	damaged.emit(amount, current_health, max_health, is_headshot)

	if current_health <= 0:
		_die()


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
	if _is_dead:
		return
	for mesh_inst: MeshInstance3D in _meshes:
		mesh_inst.material_override = null


func _die() -> void:
	_is_dead = true
	_flash_timer.stop()
	_status_timer.stop()
	_clear_hit_flash()

	body_collision.set_deferred("disabled", true)
	body_hurtbox.set_deferred("monitorable", false)
	head_hurtbox.set_deferred("monitorable", false)
	health_bar_anchor.visible = false
	velocity = Vector3.ZERO

	died.emit(self)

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
	tween.set_parallel(false)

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
		status_label.text = "HEADSHOT! -%d" % amount
		status_label.modulate = Color(1.0, 0.9, 0.25, 1.0)
		_status_timer.start(0.7)
	else:
		status_label.text = "%d / %d" % [current_health, max_health]
		status_label.modulate = Color.WHITE


func _reset_status_label() -> void:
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
