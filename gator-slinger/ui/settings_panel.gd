class_name SettingsPanel
extends PanelContainer

signal closed()

@onready var sens_slider: HSlider = %SensSlider
@onready var sens_value: Label = %SensValue
@onready var vol_slider: HSlider = %VolSlider
@onready var vol_value: Label = %VolValue
@onready var fov_slider: HSlider = %FovSlider
@onready var fov_value: Label = %FovValue
@onready var fullscreen_toggle: CheckButton = %FullscreenToggle
@onready var back_button: Button = %BackButton


func _ready() -> void:
	sens_slider.value_changed.connect(_on_any_changed)
	vol_slider.value_changed.connect(_on_any_changed)
	fov_slider.value_changed.connect(_on_any_changed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_on_back_pressed)
	refresh_from_save()


func refresh_from_save() -> void:
	sens_slider.set_value_no_signal(SaveManager.mouse_sensitivity * 1000.0)
	vol_slider.set_value_no_signal(SaveManager.master_volume * 100.0)
	fov_slider.set_value_no_signal(SaveManager.fov)
	fullscreen_toggle.set_pressed_no_signal(DisplayManager.is_fullscreen)
	_update_labels()


func _on_any_changed(_value: float) -> void:
	_update_labels()
	SaveManager.update_settings(
		sens_slider.value / 1000.0,
		vol_slider.value / 100.0,
		fov_slider.value
	)


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	DisplayManager.set_fullscreen(toggled_on)
	SaveManager.set_fullscreen(toggled_on)


func _update_labels() -> void:
	sens_value.text = "%.1f" % sens_slider.value
	vol_value.text = "%d%%" % int(roundi(vol_slider.value))
	fov_value.text = "%d°" % int(roundi(fov_slider.value))


func _on_back_pressed() -> void:
	SaveManager.save_data()
	closed.emit()
