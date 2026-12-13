extends Node

signal locale_changed(new_locale: String)

var current_locale: String = "en"
var _entries: Dictionary = {}
var _tr_en: Translation = null
var _tr_ja: Translation = null
var _texture_cache: Dictionary = {}
var _storybook_font: Font = null
var _ui_font: Font = null


func _ready() -> void:
	_load_csv()
	_setup_fonts()


func _exit_tree() -> void:
	if _storybook_font is FontFile:
		(_storybook_font as FontFile).fallbacks = []
	if _ui_font is FontFile:
		(_ui_font as FontFile).fallbacks = []
	_storybook_font = null
	_ui_font = null
	_tr_en = null
	_tr_ja = null
	_texture_cache.clear()
	_entries.clear()


func _load_csv() -> void:
	_entries.clear()
	var f := FileAccess.open("res://data/localization.csv", FileAccess.READ)
	if f == null:
		# Exported builds compile localization.csv into *.translation via csv_translation importer.
		_tr_en = ResourceLoader.load("res://data/localization.en.translation") as Translation
		_tr_ja = ResourceLoader.load("res://data/localization.ja.translation") as Translation
		if _tr_en == null and _tr_ja == null:
			push_error("LocalizationManager: Failed to open res://data/localization.csv or compiled translations.")
		return
	var is_header := true
	while not f.eof_reached():
		var cols: PackedStringArray = f.get_csv_line()
		if cols.size() < 3:
			continue
		if is_header:
			is_header = false
			continue
		var k: String = cols[0].strip_edges()
		if k.is_empty():
			continue
		_entries[k] = {
			"en": cols[1],
			"ja": cols[2]
		}
	f.close()


func _setup_fonts() -> void:
	var georgia := _load_font_safe("res://assets/fonts/georgia.ttf")
	var yugoth := _load_font_safe("res://assets/fonts/YuGothM.ttc")
	if georgia != null and yugoth != null:
		georgia.fallbacks = [yugoth]
		_storybook_font = georgia
		_ui_font = yugoth
	elif yugoth != null:
		_storybook_font = yugoth
		_ui_font = yugoth
	elif georgia != null:
		_storybook_font = georgia
		_ui_font = georgia


func _load_font_safe(res_path: String) -> FontFile:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is FontFile:
			return loaded.duplicate() as FontFile
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var ff := FontFile.new()
		var err := ff.load_dynamic_font(abs_path)
		if err == OK:
			return ff
	return null


func get_storybook_font() -> Font:
	return _storybook_font


func get_ui_font() -> Font:
	return _ui_font


func set_locale(locale: String) -> void:
	var clean := "ja" if locale == "ja" else "en"
	if current_locale == clean:
		return
	current_locale = clean
	locale_changed.emit(current_locale)


func toggle_locale() -> void:
	set_locale("ja" if current_locale == "en" else "en")


func tr_key(key: String, fallback: String = "") -> String:
	if _entries.has(key):
		var row: Dictionary = _entries[key]
		var val: String = row.get(current_locale, "")
		if not val.is_empty():
			return val
		var en_val: String = row.get("en", "")
		if not en_val.is_empty():
			return en_val
	if current_locale == "ja" and _tr_ja != null:
		var ja_msg := String(_tr_ja.get_message(key))
		if not ja_msg.is_empty():
			return ja_msg
	if _tr_en != null:
		var en_msg := String(_tr_en.get_message(key))
		if not en_msg.is_empty():
			return en_msg
	return fallback if not fallback.is_empty() else key


func has_key(key: String) -> bool:
	if _entries.has(key):
		return true
	if _tr_en != null and not String(_tr_en.get_message(key)).is_empty():
		return true
	return false


func get_all_keys() -> Array:
	if not _entries.is_empty():
		return _entries.keys()
	if _tr_en != null:
		return Array(_tr_en.get_message_list())
	return []


func get_raw_entry(key: String) -> Dictionary:
	return _entries.get(key, {})


func load_texture_safe(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			_texture_cache[res_path] = res
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_texture_cache[res_path] = tex
			return tex
	return null
