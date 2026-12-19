class_name PowerUp
extends Area3D

enum Type {
	GOLDEN_ROCK,
	ROCK_BUNDLE,
	SPEED_BOOST,
}

signal collected(powerup: PowerUp)

@export var powerup_type: Type = Type.GOLDEN_ROCK
@export var duration: float = 15.0
@export var rock_bundle_amount: int = 5
@export var bob_speed: float = 2.6
@export var spin_speed: float = 1.8

@onready var visual_pivot: Node3D = $VisualPivot
@onready var label_3d: Label3D = $Label3D

var _time: float = 0.0
var _base_y: float = 0.65


func _ready() -> void:
	_base_y = visual_pivot.position.y
	body_entered.connect(_on_body_entered)
	_build_visual()


func _process(delta: float) -> void:
	_time += delta
	visual_pivot.rotation.y += spin_speed * delta
	visual_pivot.position.y = _base_y + sin(_time * bob_speed) * 0.14


func _build_visual() -> void:
	for child: Node in visual_pivot.get_children():
		child.queue_free()

	match powerup_type:
		Type.GOLDEN_ROCK:
			var gold_mat: StandardMaterial3D = _make_glow_mat(Color(1.0, 0.82, 0.18), Color(1.0, 0.78, 0.1), 1.4, 0.55)
			var rock: SphereMesh = SphereMesh.new()
			rock.radius = 0.34
			rock.height = 0.64
			rock.radial_segments = 6
			rock.rings = 3
			rock.material = gold_mat
			var inst: MeshInstance3D = MeshInstance3D.new()
			inst.mesh = rock
			inst.scale = Vector3(1.15, 0.88, 0.95)
			visual_pivot.add_child(inst)
			label_3d.text = "GOLDEN ROCK\n2x Damage"
			label_3d.modulate = Color(1.0, 0.9, 0.35)
		Type.ROCK_BUNDLE:
			var rock_mat: StandardMaterial3D = _make_glow_mat(Color(0.74, 0.64, 0.52), Color(0.95, 0.68, 0.3), 0.75, 0.1)
			var offsets: Array[Vector3] = [
				Vector3(-0.2, 0.0, 0.0),
				Vector3(0.2, 0.0, 0.05),
				Vector3(0.0, 0.24, -0.04),
			]
			for off: Vector3 in offsets:
				var s: SphereMesh = SphereMesh.new()
				s.radius = 0.21
				s.height = 0.4
				s.radial_segments = 6
				s.rings = 3
				s.material = rock_mat
				var inst: MeshInstance3D = MeshInstance3D.new()
				inst.mesh = s
				inst.position = off
				visual_pivot.add_child(inst)
			label_3d.text = "ROCK BUNDLE\n+%d Rocks" % rock_bundle_amount
			label_3d.modulate = Color(0.98, 0.84, 0.62)
		Type.SPEED_BOOST:
			var cyan_mat: StandardMaterial3D = _make_glow_mat(Color(0.2, 0.9, 1.0), Color(0.15, 0.85, 1.0), 1.5, 0.3)
			var prism: PrismMesh = PrismMesh.new()
			prism.size = Vector3(0.55, 0.65, 0.25)
			prism.material = cyan_mat
			var inst: MeshInstance3D = MeshInstance3D.new()
			inst.mesh = prism
			visual_pivot.add_child(inst)
			label_3d.text = "SPEED BOOST"
			label_3d.modulate = Color(0.45, 0.95, 1.0)


func _make_glow_mat(albedo: Color, emission: Color, energy: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = 0.3
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	return mat


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		var player: Player = body as Player
		if player.is_dead:
			return
		player.apply_powerup(powerup_type, duration, rock_bundle_amount)
		AudioManager.play_sfx("powerup_pickup", global_position, 0.08)
		collected.emit(self)
		queue_free()
