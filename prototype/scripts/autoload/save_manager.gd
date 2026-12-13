extends Node

const SAVE_PATH := "user://save_slot_1.json"
const SETTINGS_PATH := "user://settings.json"


func _ready() -> void:
	load_settings()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: Could not write save file.")
		return false
	f.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	f.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		GameState.from_dict(parsed)
		return true
	return false


func save_settings() -> void:
	var cfg := {
		"locale": LocalizationManager.current_locale,
		"text_speed": GameState.text_speed,
		"ambient_volume": GameState.ambient_volume,
		"bgm_volume": GameState.bgm_volume,
		"sfx_volume": GameState.sfx_volume,
		"touch_controls_mode": GameState.touch_controls_mode
	}
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg, "\t"))
		f.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		if parsed.has("locale"):
			LocalizationManager.set_locale(str(parsed["locale"]))
		if parsed.has("text_speed"):
			GameState.text_speed = str(parsed["text_speed"])
		if parsed.has("ambient_volume"):
			GameState.ambient_volume = clampf(float(parsed["ambient_volume"]), 0.0, 1.0)
		if parsed.has("bgm_volume"):
			GameState.bgm_volume = clampf(float(parsed["bgm_volume"]), 0.0, 1.0)
		if parsed.has("sfx_volume"):
			GameState.sfx_volume = clampf(float(parsed["sfx_volume"]), 0.0, 1.0)
		if parsed.has("touch_controls_mode"):
			GameState.set_touch_controls_mode(str(parsed["touch_controls_mode"]))
