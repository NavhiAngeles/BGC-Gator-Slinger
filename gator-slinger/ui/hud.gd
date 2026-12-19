extends CanvasLayer

const MAIN_MENU_PATH: String = "res://ui/main_menu.tscn"
const ICON_HAND: Texture2D = preload("res://assets/ui/icon_hand.svg")
const ICON_SLINGSHOT: Texture2D = preload("res://assets/ui/icon_slingshot.svg")
const ICON_ROCK: Texture2D = preload("res://assets/ui/icon_rock.svg")
const ICON_GATOR: Texture2D = preload("res://assets/ui/icon_gator.svg")
const ICON_JAIL: Texture2D = preload("res://assets/ui/icon_jail.svg")

@onready var margin_container: MarginContainer = $MarginContainer
@onready var rock_count_label: Label = %RockCountLabel
@onready var mode_icon: TextureRect = %ModeIcon
@onready var mode_label: Label = %ModeLabel
@onready var time_label: Label = %TimeLabel
@onready var jailed_label: Label = %JailedLabel
@onready var health_label: Label = %HealthLabel
@onready var health_bar: ProgressBar = %HealthBar

@onready var buff_row: HBoxContainer = %BuffRow
@onready var golden_rock_pill: PanelContainer = %GoldenRockPill
@onready var golden_rock_label: Label = %GoldenRockLabel
@onready var speed_boost_pill: PanelContainer = %SpeedBoostPill
@onready var speed_boost_label: Label = %SpeedBoostLabel

@onready var wave_label: Label = %WaveLabel
@onready var score_label: Label = %ScoreLabel
@onready var high_score_label: Label = %HighScoreLabel
@onready var combo_panel: PanelContainer = %ComboPanel
@onready var combo_label: Label = %ComboLabel

@onready var wave_banner: PanelContainer = %WaveBanner
@onready var wave_banner_title: Label = %WaveBannerTitle
@onready var wave_banner_subtitle: Label = %WaveBannerSubtitle

@onready var prompt_panel: PanelContainer = %PromptPanel
@onready var prompt_icon: TextureRect = %PromptIcon
@onready var prompt_label: Label = %PromptLabel
@onready var pickup_feedback_label: Label = %PickupFeedbackLabel
@onready var crosshair: Control = %Crosshair
@onready var hit_marker: Control = %HitMarker
@onready var charge_bar: ProgressBar = %ChargeBar
@onready var damage_numbers_layer: Control = %DamageNumbersLayer
@onready var damage_flash: ColorRect = %DamageFlash
@onready var low_health_overlay: ColorRect = %LowHealthOverlay

@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var final_stats_label: Label = %FinalStatsLabel
@onready var restart_button: Button = %RestartButton
@onready var game_over_menu_button: Button = %GameOverMenuButton

var _flash_tween: Tween
var _hit_marker_tween: Tween
var _banner_tween: Tween
var _crosshair_tween: Tween
var _pickup_tween: Tween
var _rock_flash_tween: Tween
var _combo_tween: Tween

var _hp_fill_style: StyleBoxFlat
var _prompt_style: StyleBoxFlat

var _latest_score: int = 0
var _latest_high_score: int = 0
var _latest_wave: int = 1
var _total_jailed: int = 0
var _health_ratio: float = 1.0
var _low_hp_pulse_time: float = 0.0
var _player_dead: bool = false

var _rock_prompt_visible: bool = false
var _rock_prompt_full: bool = false
var _is_carrying_gator: bool = false
var _has_nearby_ko_gator: bool = false
var _jail_distance: float = -1.0


func _ready() -> void:
	_setup_dynamic_styles()

	GameEvents.rock_count_changed.connect(_on_rock_count_changed)
	GameEvents.rock_picked_up.connect(_on_rock_picked_up)
	GameEvents.pickup_prompt_changed.connect(_on_pickup_prompt_changed)
	GameEvents.weapon_mode_changed.connect(_on_weapon_mode_changed)
	GameEvents.aim_state_changed.connect(_on_aim_state_changed)
	GameEvents.charge_changed.connect(_on_charge_changed)
	GameEvents.player_health_changed.connect(_on_player_health_changed)
	GameEvents.player_damaged.connect(_on_player_damaged)
	GameEvents.player_died.connect(_on_player_died)
	GameEvents.time_of_day_changed.connect(_on_time_of_day_changed)
	GameEvents.gator_hit.connect(_on_gator_hit)
	GameEvents.gator_jailed.connect(_on_gator_jailed)
	GameEvents.carry_state_changed.connect(_on_carry_state_changed)
	GameEvents.score_changed.connect(_on_score_changed)
	GameEvents.wave_changed.connect(_on_wave_changed)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.wave_banner_requested.connect(_on_wave_banner_requested)
	GameEvents.powerup_status_changed.connect(_on_powerup_status_changed)
	GameEvents.hud_notice_requested.connect(_on_hud_notice_requested)
	GameEvents.pause_toggled.connect(_on_pause_toggled)
	GameEvents.viewport_resized.connect(_on_viewport_resized)

	DisplayManager.apply_safe_margins(margin_container, 18)

	restart_button.pressed.connect(_on_restart_pressed)
	game_over_menu_button.pressed.connect(_on_main_menu_pressed)

	_latest_high_score = SaveManager.high_score
	high_score_label.text = "Best: %d" % _latest_high_score

	prompt_panel.visible = false
	pickup_feedback_label.modulate.a = 0.0
	crosshair.visible = true
	crosshair.modulate = Color(1.0, 1.0, 1.0, 0.88)
	hit_marker.visible = false
	charge_bar.visible = false
	charge_bar.value = 0.0
	combo_panel.visible = false
	buff_row.visible = false
	wave_banner.modulate.a = 0.0
	damage_flash.color.a = 0.0
	low_health_overlay.color.a = 0.0
	game_over_overlay.visible = false


func _process(delta: float) -> void:
	if _player_dead or _health_ratio > 0.32:
		low_health_overlay.color.a = lerpf(low_health_overlay.color.a, 0.0, clampf(6.0 * delta, 0.0, 1.0))
	else:
		_low_hp_pulse_time += delta * 4.5
		var pulse: float = 0.5 + 0.5 * sin(_low_hp_pulse_time)
		low_health_overlay.color.a = lerpf(0.06, 0.22, pulse)


func _setup_dynamic_styles() -> void:
	var hp_sb: StyleBox = health_bar.get_theme_stylebox("fill")
	if hp_sb is StyleBoxFlat:
		_hp_fill_style = (hp_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
		health_bar.add_theme_stylebox_override("fill", _hp_fill_style)

	var p_sb: StyleBox = prompt_panel.get_theme_stylebox("panel")
	if p_sb is StyleBoxFlat:
		_prompt_style = (p_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
		prompt_panel.add_theme_stylebox_override("panel", _prompt_style)


func _on_rock_count_changed(current: int, max_count: int) -> void:
	rock_count_label.text = "%d / %d" % [current, max_count]
	if current == 0:
		rock_count_label.modulate = Color(1.0, 0.45, 0.42)
	else:
		rock_count_label.modulate = Color.WHITE


func _on_rock_picked_up(amount: int) -> void:
	var label_text: String = "+%d Stone" % amount if amount == 1 else "+%d Stones" % amount
	_show_pickup_indicator(label_text, Color(0.45, 1.0, 0.58, 1.0))


func _on_wave_started(wave: int, _total_gators: int) -> void:
	if wave > 1:
		_show_pickup_indicator("Stones Refilled (10 / 10)!", Color(1.0, 0.9, 0.35, 1.0))


func _show_pickup_indicator(text: String, tint: Color) -> void:
	pickup_feedback_label.text = text
	if _pickup_tween != null and _pickup_tween.is_valid():
		_pickup_tween.kill()
	pickup_feedback_label.modulate = tint
	pickup_feedback_label.scale = Vector2.ONE * 1.12
	_pickup_tween = create_tween()
	_pickup_tween.set_parallel(true)
	_pickup_tween.tween_property(pickup_feedback_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(pickup_feedback_label, "modulate:a", 0.0, 0.65).set_delay(0.35)

	if _rock_flash_tween != null and _rock_flash_tween.is_valid():
		_rock_flash_tween.kill()
	rock_count_label.modulate = tint
	_rock_flash_tween = create_tween()
	_rock_flash_tween.tween_property(rock_count_label, "modulate", Color.WHITE, 0.4)


func _on_pickup_prompt_changed(is_visible: bool, is_full: bool) -> void:
	_rock_prompt_visible = is_visible
	_rock_prompt_full = is_full
	_refresh_prompt()


func _on_carry_state_changed(is_carrying: bool, has_nearby_ko_gator: bool, jail_distance: float) -> void:
	_is_carrying_gator = is_carrying
	_has_nearby_ko_gator = has_nearby_ko_gator
	_jail_distance = jail_distance
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _player_dead:
		prompt_panel.visible = false
		return

	if _is_carrying_gator:
		prompt_panel.visible = true
		prompt_icon.texture = ICON_JAIL
		prompt_label.modulate = Color(1.0, 0.92, 0.38, 1.0)
		_set_prompt_border(Color(1.0, 0.82, 0.22, 0.95))
		if _jail_distance >= 0.0:
			prompt_label.text = "Bring gator to GATOR JAIL (%dm)" % int(roundi(_jail_distance))
		else:
			prompt_label.text = "Bring gator to GATOR JAIL!"
	elif _has_nearby_ko_gator:
		prompt_panel.visible = true
		prompt_icon.texture = ICON_GATOR
		prompt_label.modulate = Color(0.55, 1.0, 0.65, 1.0)
		_set_prompt_border(Color(0.35, 0.95, 0.52, 0.92))
		prompt_label.text = "[E] Carry defeated gator to jail"
	elif _rock_prompt_visible:
		prompt_panel.visible = true
		prompt_icon.texture = ICON_ROCK
		if _rock_prompt_full:
			prompt_label.modulate = Color(1.0, 0.62, 0.54, 1.0)
			_set_prompt_border(Color(0.95, 0.45, 0.4, 0.8))
			prompt_label.text = "Stone bag full (10 / 10)"
		else:
			prompt_label.modulate = Color.WHITE
			_set_prompt_border(Color(0.85, 0.9, 0.98, 0.65))
			prompt_label.text = "[E] Pick up stone"
	else:
		prompt_panel.visible = false


func _set_prompt_border(color: Color) -> void:
	if _prompt_style != null:
		_prompt_style.border_color = color


func _on_weapon_mode_changed(mode_name: String) -> void:
	mode_label.text = "%s [Q]" % mode_name
	mode_icon.texture = ICON_SLINGSHOT if mode_name == "Slingshot" else ICON_HAND


func _on_aim_state_changed(is_aiming: bool) -> void:
	if _player_dead:
		return
	crosshair.visible = not get_tree().paused
	if _crosshair_tween != null and _crosshair_tween.is_valid():
		_crosshair_tween.kill()
	var target_scale: Vector2 = Vector2.ONE * (0.72 if is_aiming else 1.0)
	var target_color: Color = Color(1.0, 0.95, 0.45, 1.0) if is_aiming else Color(1.0, 1.0, 1.0, 0.88)
	_crosshair_tween = create_tween()
	_crosshair_tween.set_parallel(true)
	_crosshair_tween.tween_property(crosshair, "scale", target_scale, 0.12)
	_crosshair_tween.tween_property(crosshair, "modulate", target_color, 0.12)


func _on_pause_toggled(is_paused: bool) -> void:
	crosshair.visible = (not is_paused) and (not _player_dead)


func _on_viewport_resized(_new_size: Vector2i) -> void:
	DisplayManager.apply_safe_margins(margin_container, 18)


func _on_charge_changed(ratio: float, is_charging: bool) -> void:
	charge_bar.visible = is_charging
	charge_bar.value = ratio * 100.0


func _on_player_health_changed(current: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = current
	health_label.text = "%d/%d" % [current, max_health]
	_health_ratio = float(current) / float(maxi(max_health, 1))

	if _hp_fill_style != null:
		if _health_ratio > 0.6:
			_hp_fill_style.bg_color = Color(0.24, 0.84, 0.44, 1.0)
		elif _health_ratio > 0.3:
			_hp_fill_style.bg_color = Color(0.96, 0.72, 0.16, 1.0)
		else:
			_hp_fill_style.bg_color = Color(0.92, 0.22, 0.24, 1.0)


func _on_player_damaged(_amount: int) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	damage_flash.color.a = 0.45
	_flash_tween = create_tween()
	_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_player_died() -> void:
	_player_dead = true
	crosshair.visible = false
	charge_bar.visible = false
	prompt_panel.visible = false
	final_stats_label.text = "Wave Reached: %d\nGators Jailed: %d\nScore: %d\nHigh Score: %d" % [
		_latest_wave,
		_total_jailed,
		_latest_score,
		_latest_high_score,
	]
	game_over_overlay.visible = true


func _on_score_changed(score: int, high_score: int, combo_multiplier: int) -> void:
	_latest_score = score
	_latest_high_score = high_score
	score_label.text = "Score: %d" % score
	high_score_label.text = "Best: %d" % high_score

	if combo_multiplier > 1:
		combo_panel.visible = true
		combo_label.text = "x%d COMBO" % combo_multiplier
		if _combo_tween != null and _combo_tween.is_valid():
			_combo_tween.kill()
		combo_panel.scale = Vector2.ONE * 1.18
		_combo_tween = create_tween()
		_combo_tween.tween_property(combo_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		combo_panel.visible = false


func _on_wave_changed(wave: int, active_gators: int, unjailed_ko: int, break_seconds: float) -> void:
	_latest_wave = maxi(wave, 1)
	if break_seconds > 0.05:
		wave_label.text = "Wave %d Clear • Next in %ds" % [wave, int(ceilf(break_seconds))]
	elif active_gators == 0 and unjailed_ko > 0:
		wave_label.text = "Wave %d • Jail %d KO'd!" % [wave, unjailed_ko]
	elif unjailed_ko > 0:
		wave_label.text = "Wave %d • %d Active | %d Jail" % [wave, active_gators, unjailed_ko]
	else:
		wave_label.text = "Wave %d • %d Left" % [wave, active_gators]


func _on_gator_jailed(_gator: Node, total_jailed: int) -> void:
	_total_jailed = total_jailed
	jailed_label.text = "%d Jailed" % total_jailed
	_show_pickup_indicator("Gator Jailed! +150 pts", Color(1.0, 0.88, 0.3, 1.0))


func _on_wave_banner_requested(title: String, subtitle: String) -> void:
	wave_banner_title.visible = not title.is_empty()
	wave_banner_title.text = title
	wave_banner_subtitle.visible = not subtitle.is_empty()
	wave_banner_subtitle.text = subtitle

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	wave_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(wave_banner, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(2.2)
	_banner_tween.tween_property(wave_banner, "modulate:a", 0.0, 0.45)


func _on_powerup_status_changed(golden_rock_time: float, speed_boost_time: float) -> void:
	var has_gold: bool = golden_rock_time > 0.05
	var has_speed: bool = speed_boost_time > 0.05

	golden_rock_pill.visible = has_gold
	speed_boost_pill.visible = has_speed
	buff_row.visible = has_gold or has_speed

	if has_gold:
		golden_rock_label.text = "2x DMG %.1fs" % golden_rock_time
	if has_speed:
		speed_boost_label.text = "SPEED %.1fs" % speed_boost_time


func _on_gator_hit(world_position: Vector3, damage: int, is_headshot: bool) -> void:
	_show_hit_marker(is_headshot)
	_spawn_damage_number(world_position, damage, is_headshot)


func _show_hit_marker(is_headshot: bool) -> void:
	if _hit_marker_tween != null and _hit_marker_tween.is_valid():
		_hit_marker_tween.kill()

	hit_marker.visible = true
	hit_marker.modulate = Color(1.0, 0.88, 0.2, 1.0) if is_headshot else Color(1.0, 1.0, 1.0, 1.0)
	hit_marker.scale = Vector2.ONE * (1.35 if is_headshot else 1.05)

	_hit_marker_tween = create_tween()
	_hit_marker_tween.set_parallel(true)
	_hit_marker_tween.tween_property(hit_marker, "scale", Vector2.ONE * 0.85, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hit_marker_tween.tween_property(hit_marker, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hit_marker_tween.chain().tween_callback(func() -> void: hit_marker.visible = false)


func _spawn_damage_number(world_pos: Vector3, damage: int, is_headshot: bool) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(world_pos):
		return

	var screen_pos: Vector2 = camera.unproject_position(world_pos)
	var dmg_label: Label = Label.new()
	dmg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg_label.text = "-%d CRIT!" % damage if is_headshot else "-%d" % damage
	dmg_label.add_theme_font_size_override("font_size", 26 if is_headshot else 20)
	dmg_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25) if is_headshot else Color.WHITE)
	dmg_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	dmg_label.add_theme_constant_override("outline_size", 5)
	damage_numbers_layer.add_child(dmg_label)

	dmg_label.position = screen_pos + Vector2(-28.0, -24.0)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(dmg_label, "position:y", dmg_label.position.y - 54.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(dmg_label, "modulate:a", 0.0, 0.8).set_delay(0.2)
	tween.chain().tween_callback(dmg_label.queue_free)


func _on_hud_notice_requested(message: String) -> void:
	_on_wave_banner_requested("", message)


func _on_time_of_day_changed(hour: float, _night_factor: float) -> void:
	var h: int = int(floorf(hour)) % 24
	var m: int = int(floorf((hour - floorf(hour)) * 60.0)) % 60
	time_label.text = "%02d:%02d" % [h, m]


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_PATH)
