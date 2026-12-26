extends Node

signal settings_changed

const SAVE_PATH := "user://crackveil_settings.cfg"
const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")

var damage_numbers_enabled: bool = true
var screen_shake_enabled: bool = true
var joystick_size_index: int = 1
var force_joystick_visible: bool = false
var ui_scale_index: int = 1
var high_contrast_enabled: bool = false
# R94 A2：手機原生版的震動提示（Haptics.pulse），預設開。
var haptics_enabled: bool = true
var save_path: String = SAVE_PATH


func _ready() -> void:
	save_path=preload("res://scripts/services/qa_bridge.gd").save_path(SAVE_PATH)
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func load_settings() -> void:
	_reset_runtime_defaults()
	var config := ConfigFile.new()
	var error := SAFE_CONFIG.fetch(config, save_path)
	if error != OK:
		if error != ERR_FILE_NOT_FOUND:
			save_settings()
			_queue_load_failure_toast()
		return
	damage_numbers_enabled = bool(config.get_value("settings", "damage_numbers_enabled", damage_numbers_enabled))
	screen_shake_enabled = bool(config.get_value("settings", "screen_shake_enabled", screen_shake_enabled))
	joystick_size_index = clamp(int(config.get_value("settings", "joystick_size_index", joystick_size_index)), 0, 2)
	force_joystick_visible = bool(config.get_value("settings", "force_joystick_visible", force_joystick_visible))
	ui_scale_index = clamp(int(config.get_value("settings", "ui_scale_index", ui_scale_index)), 0, 2)
	high_contrast_enabled = bool(config.get_value("settings", "high_contrast_enabled", high_contrast_enabled))
	haptics_enabled = bool(config.get_value("settings", "haptics_enabled", haptics_enabled))


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("settings", "damage_numbers_enabled", damage_numbers_enabled)
	config.set_value("settings", "screen_shake_enabled", screen_shake_enabled)
	config.set_value("settings", "joystick_size_index", joystick_size_index)
	config.set_value("settings", "force_joystick_visible", force_joystick_visible)
	config.set_value("settings", "ui_scale_index", ui_scale_index)
	config.set_value("settings", "high_contrast_enabled", high_contrast_enabled)
	config.set_value("settings", "haptics_enabled", haptics_enabled)
	if not SAFE_CONFIG.store(config, save_path):
		printerr("PLAYER_SETTINGS_SAVE_FAIL")
		if GameManager != null and GameManager.has_method("announce"):
			GameManager.announce("設定沒存好，請看看手機空間夠不夠。")


func set_damage_numbers_enabled(value: bool) -> void:
	if damage_numbers_enabled == value:
		return
	damage_numbers_enabled = value
	save_settings()
	settings_changed.emit()


func set_screen_shake_enabled(value: bool) -> void:
	if screen_shake_enabled == value:
		return
	screen_shake_enabled = value
	save_settings()
	settings_changed.emit()


func set_joystick_size_index(value: int) -> void:
	var next_value: int = clamp(value, 0, 2)
	if joystick_size_index == next_value:
		return
	joystick_size_index = next_value
	save_settings()
	settings_changed.emit()


func set_force_joystick_visible(value: bool) -> void:
	if force_joystick_visible == value:
		return
	force_joystick_visible = value
	save_settings()
	settings_changed.emit()


func set_ui_scale_index(value: int) -> void:
	var next_value: int = clamp(value, 0, 2)
	if ui_scale_index == next_value:
		return
	ui_scale_index = next_value
	save_settings()
	settings_changed.emit()


func set_high_contrast_enabled(value: bool) -> void:
	if high_contrast_enabled == value:
		return
	high_contrast_enabled = value
	save_settings()
	settings_changed.emit()


func set_haptics_enabled(value: bool) -> void:
	if haptics_enabled == value:
		return
	haptics_enabled = value
	save_settings()
	settings_changed.emit()


func get_ui_scale_multiplier() -> float:
	match clamp(ui_scale_index, 0, 2):
		0:
			return 0.92
		2:
			return 1.16
		_:
			return 1.0


func debug_use_save_path(path: String, reset: bool = true) -> void:
	save_path = path if path != "" else SAVE_PATH
	if reset:
		_reset_runtime_defaults()
		save_settings()
	else:
		load_settings()
	settings_changed.emit()


func _reset_runtime_defaults() -> void:
	damage_numbers_enabled = true
	screen_shake_enabled = true
	joystick_size_index = 1
	force_joystick_visible = false
	ui_scale_index = 1
	high_contrast_enabled = false
	haptics_enabled = true


func _queue_load_failure_toast() -> void:
	if GameManager != null and GameManager.has_method("announce"):
		GameManager.announce("設定檔壞掉了，已改回原本的設定。")
