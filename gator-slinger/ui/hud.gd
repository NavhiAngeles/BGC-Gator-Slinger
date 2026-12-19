extends CanvasLayer

@onready var rock_count_label: Label = %RockCountLabel
@onready var mode_label: Label = %ModeLabel
@onready var prompt_label: Label = %PromptLabel
@onready var crosshair: Control = %Crosshair
@onready var charge_bar: ProgressBar = %ChargeBar


func _ready() -> void:
	GameEvents.rock_count_changed.connect(_on_rock_count_changed)
	GameEvents.pickup_prompt_changed.connect(_on_pickup_prompt_changed)
	GameEvents.weapon_mode_changed.connect(_on_weapon_mode_changed)
	GameEvents.aim_state_changed.connect(_on_aim_state_changed)
	GameEvents.charge_changed.connect(_on_charge_changed)

	prompt_label.visible = false
	crosshair.visible = false
	charge_bar.visible = false
	charge_bar.value = 0.0


func _on_rock_count_changed(current: int, max_count: int) -> void:
	rock_count_label.text = "Rocks: %d / %d" % [current, max_count]


func _on_pickup_prompt_changed(is_visible: bool, is_full: bool) -> void:
	prompt_label.visible = is_visible
	prompt_label.text = "Rock bag full" if is_full else "[E] Pick up rock"


func _on_weapon_mode_changed(mode_name: String) -> void:
	mode_label.text = "Mode: %s [Q]" % mode_name


func _on_aim_state_changed(is_aiming: bool) -> void:
	crosshair.visible = is_aiming


func _on_charge_changed(ratio: float, is_charging: bool) -> void:
	charge_bar.visible = is_charging
	charge_bar.value = ratio * 100.0
