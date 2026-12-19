class_name DayNightCycle
extends Node

@export_group("Scene References")
@export var sun_light: DirectionalLight3D
@export var world_environment: WorldEnvironment

@export_group("Cycle Timing")
@export var cycle_duration_seconds: float = 600.0
@export_range(0.0, 24.0, 0.25) var start_hour: float = 16.0
@export var time_scale: float = 1.0

@export_group("Sky Colors")
@export var day_sky_top: Color = Color(0.2, 0.48, 0.84, 1.0)
@export var day_sky_horizon: Color = Color(0.84, 0.87, 0.92, 1.0)
@export var sunset_sky_top: Color = Color(0.26, 0.24, 0.48, 1.0)
@export var sunset_sky_horizon: Color = Color(0.96, 0.54, 0.3, 1.0)
@export var night_sky_top: Color = Color(0.03, 0.05, 0.12, 1.0)
@export var night_sky_horizon: Color = Color(0.08, 0.11, 0.2, 1.0)

var current_hour: float = 16.0
var night_factor: float = 0.0


func _ready() -> void:
	current_hour = fposmod(start_hour, 24.0)
	_apply_lighting()
	call_deferred("_emit_time_update")


func _process(delta: float) -> void:
	if cycle_duration_seconds > 0.0 and time_scale != 0.0:
		current_hour = fposmod(current_hour + (24.0 / cycle_duration_seconds) * delta * time_scale, 24.0)
	_apply_lighting()
	_emit_time_update()


func _apply_lighting() -> void:
	# 6:00 = sunrise (0 deg), 12:00 = zenith (90 deg), 18:00 = sunset (180 deg)
	var day_fraction: float = current_hour / 24.0
	var sun_angle_rad: float = (day_fraction - 0.25) * TAU
	var sun_elevation: float = sin(sun_angle_rad)

	# Smooth, gradual dusk/dawn transition using smoothstep
	night_factor = smoothstep(0.28, -0.24, sun_elevation)
	var sunset_raw: float = clampf(1.0 - absf(sun_elevation) * 2.4, 0.0, 1.0)
	var sunset_factor: float = sunset_raw * sunset_raw * (3.0 - 2.0 * sunset_raw)

	if sun_light != null:
		var day_pitch: float = lerpf(-0.08, -PI * 0.46, clampf((sun_elevation + 0.1) / 1.1, 0.0, 1.0))
		var day_yaw: float = -0.5 + (day_fraction - 0.5) * 1.4
		var moon_rot: Vector3 = Vector3(-0.72, 0.65, 0.0)
		var day_rot: Vector3 = Vector3(day_pitch, day_yaw, 0.0)

		# Smoothly blend sun into soft moonlight without abrupt snapping
		var moon_blend: float = smoothstep(0.05, -0.22, sun_elevation)
		sun_light.rotation = day_rot.lerp(moon_rot, moon_blend)

		var sun_col: Color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.56, 0.32), sunset_factor)
		var moon_col: Color = Color(0.56, 0.68, 0.96)
		sun_light.light_color = sun_col.lerp(moon_col, moon_blend)

		var day_energy: float = lerpf(0.32, 1.2, smoothstep(-0.05, 0.45, sun_elevation))
		var moon_energy: float = lerpf(0.24, 0.34, night_factor)
		sun_light.light_energy = lerpf(day_energy, moon_energy, moon_blend)

	if world_environment != null and world_environment.environment != null:
		var env: Environment = world_environment.environment
		var base_top: Color = day_sky_top.lerp(night_sky_top, night_factor)
		var base_horizon: Color = day_sky_horizon.lerp(night_sky_horizon, night_factor)
		var final_top: Color = base_top.lerp(sunset_sky_top, sunset_factor * 0.65)
		var final_horizon: Color = base_horizon.lerp(sunset_sky_horizon, sunset_factor * 0.85)

		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = final_top
			sky_mat.sky_horizon_color = final_horizon
			sky_mat.ground_horizon_color = final_horizon.darkened(0.25)
			sky_mat.ground_bottom_color = final_top.darkened(0.5)

		env.fog_light_color = final_horizon.lerp(final_top, 0.25)
		env.ambient_light_energy = lerpf(1.05, 0.44, night_factor)
		env.glow_intensity = lerpf(0.55, 0.92, night_factor)


func _emit_time_update() -> void:
	GameEvents.time_of_day_changed.emit(current_hour, night_factor)
