class_name TitleOverlay
extends Control

signal new_game_pressed
signal continue_pressed
signal settings_pressed

var _title_lbl: Label
var _tagline_lbl: Label
var _badge_lbl: Label
var _btn_new: Button
var _btn_cont: Button
var _btn_set: Button
var _btn_lang: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_texts()
	LocalizationManager.locale_changed.connect(func(_l): _refresh_texts())


func _make_vertical_scrim(top_col: Color, bot_col: Color) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, top_col)
	grad.set_color(1, bot_col)
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	gtex.width = 8
	gtex.height = 128
	var tr := TextureRect.new()
	tr.texture = gtex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _build_ui() -> void:
	# Smooth top & bottom gradient scrims so the 3D coastal diorama breathes cleanly
	var top_scrim := _make_vertical_scrim(Color(0.11, 0.09, 0.07, 0.72), Color(0.11, 0.09, 0.07, 0.0))
	add_child(top_scrim)
	top_scrim.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_scrim.offset_bottom = 250

	var bot_scrim := _make_vertical_scrim(Color(0.11, 0.09, 0.07, 0.0), Color(0.11, 0.09, 0.07, 0.76))
	add_child(bot_scrim)
	bot_scrim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_scrim.offset_top = -180

	var margin := SafeAreaMargin.new()
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_vbox)

	# Top Title Block + Language Pill
	var top_hbox := HBoxContainer.new()
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_hbox)

	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(130, 0)
	spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(spacer_l)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_theme_constant_override("separation", 6)
	top_hbox.add_child(title_box)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb_font := LocalizationManager.get_storybook_font()
	if sb_font != null:
		_title_lbl.add_theme_font_override("font", sb_font)
	_title_lbl.add_theme_font_size_override("font_size", 62)
	_title_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.12, 0.08, 0.04, 0.82))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	title_box.add_child(_title_lbl)

	var ornament := Label.new()
	ornament.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ornament.text = "────────  ✦  ────────"
	ornament.add_theme_font_size_override("font_size", 16)
	ornament.add_theme_color_override("font_color", Color(0.92, 0.76, 0.42, 0.90))
	title_box.add_child(ornament)

	_tagline_lbl = Label.new()
	_tagline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tagline_lbl.add_theme_font_size_override("font_size", 22)
	_tagline_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	_tagline_lbl.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.04, 0.78))
	_tagline_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_tagline_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(_tagline_lbl)

	var lang_wrap := VBoxContainer.new()
	lang_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(lang_wrap)
	_btn_lang = Button.new()
	_btn_lang.custom_minimum_size = Vector2(130, 48)
	_btn_lang.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		LocalizationManager.toggle_locale()
		SaveManager.save_settings()
	)
	lang_wrap.add_child(_btn_lang)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_spacer)

	# Bottom Menu Row + Prototype Badge
	var bot_hbox := HBoxContainer.new()
	bot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(bot_hbox)

	_badge_lbl = Label.new()
	_badge_lbl.custom_minimum_size = Vector2(210, 0)
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_badge_lbl.add_theme_font_size_override("font_size", 14)
	_badge_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78, 0.75))
	bot_hbox.add_child(_badge_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 26)
	bot_hbox.add_child(btn_row)

	_btn_new = Button.new()
	_btn_new.custom_minimum_size = Vector2(190, 56)
	_btn_new.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		new_game_pressed.emit()
	)
	btn_row.add_child(_btn_new)

	_btn_cont = Button.new()
	_btn_cont.custom_minimum_size = Vector2(190, 56)
	_btn_cont.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		continue_pressed.emit()
	)
	btn_row.add_child(_btn_cont)

	_btn_set = Button.new()
	_btn_set.custom_minimum_size = Vector2(190, 56)
	_btn_set.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		settings_pressed.emit()
	)
	btn_row.add_child(_btn_set)

	var spacer_r := Control.new()
	spacer_r.custom_minimum_size = Vector2(210, 0)
	spacer_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hbox.add_child(spacer_r)


func refresh_continue_state() -> void:
	if _btn_cont != null:
		_btn_cont.disabled = not SaveManager.has_save()


func _refresh_texts() -> void:
	_title_lbl.text = LocalizationManager.tr_key("game_title")
	_tagline_lbl.text = LocalizationManager.tr_key("game_tagline")
	_btn_new.text = LocalizationManager.tr_key("ui_new_game")
	_btn_cont.text = LocalizationManager.tr_key("ui_continue")
	_btn_set.text = LocalizationManager.tr_key("ui_settings")
	_btn_lang.text = "日本語" if LocalizationManager.current_locale == "en" else "English"
	_badge_lbl.text = "Brinewick Coast • Prototype" if LocalizationManager.current_locale == "en" else "潮風村の海岸 • 試作版"
	refresh_continue_state()
