extends Node

signal rock_count_changed(current: int, max_count: int)
signal pickup_prompt_changed(is_visible: bool, is_full: bool)
signal weapon_mode_changed(mode_name: String)
signal aim_state_changed(is_aiming: bool)
signal charge_changed(ratio: float, is_charging: bool)
