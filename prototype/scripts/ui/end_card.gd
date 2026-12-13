class_name PrototypeEndCard
extends Control

signal keep_exploring_pressed
signal return_to_title_pressed

var _title_lbl: Label
var _sub_lbl: Label
var _stats_lbl: Label
var _btn_explore: Button
var _btn_title: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	LocalizationManager.locale_changed.connect(func(_l): _refresh_texts())


func _build_ui() -> void:
	var bd := TextureRect.new()
	add_child(bd)
	bd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bd.texture = LocalizationManager.load_texture_safe("res://assets/backdrops/brinewick_dawn.png")
	bd.modulate = Color(0.95, 0.92, 0.86, 0.45)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 360)
	card.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT, StorybookTheme.COL_GOLD, 18, 3, 32))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	card.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sb_font := LocalizationManager.get_storybook_font()
	if sb_font != null:
		_title_lbl.add_theme_font_override("font", sb_font)
	_title_lbl.add_theme_font_size_override("font_size", 32)
	vb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 21)
	vb.add_child(_sub_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.add_theme_font_size_override("font_size", 19)
	_stats_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	vb.add_child(_stats_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	vb.add_child(row)

	_btn_explore = Button.new()
	_btn_explore.custom_minimum_size = Vector2(210, 54)
	_btn_explore.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		visible = false
		keep_exploring_pressed.emit()
	)
	row.add_child(_btn_explore)

	_btn_title = Button.new()
	_btn_title.custom_minimum_size = Vector2(210, 54)
	_btn_title.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		visible = false
		return_to_title_pressed.emit()
	)
	row.add_child(_btn_title)


func show_end_card() -> void:
	visible = true
	_refresh_texts()


func _refresh_texts() -> void:
	_title_lbl.text = LocalizationManager.tr_key("ui_end_title")
	_sub_lbl.text = LocalizationManager.tr_key("ui_end_sub")
	var sp_count := 0
	for k in GameState.spirits.keys():
		if GameState.spirits[k]:
			sp_count += 1
	var item_count := GameState.collected_ever.size()
	_stats_lbl.text = "%s: %d / 6   •   %s: %d / 5   •   %s: %d" % [
		LocalizationManager.tr_key("ui_tab_journal"),
		sp_count,
		LocalizationManager.tr_key("ui_tab_bag"),
		item_count,
		LocalizationManager.tr_key("ui_margin_notes"),
		GameState.margin_notes.size()
	]
	_btn_explore.text = LocalizationManager.tr_key("ui_keep_exploring")
	_btn_title.text = LocalizationManager.tr_key("ui_return_title")
