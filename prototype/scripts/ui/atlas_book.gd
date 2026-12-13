class_name AtlasBookOverlay
extends Control

signal closed
signal save_requested
signal return_to_title_requested

var is_open: bool = false
var _from_title: bool = false
var _current_tab: int = 0
var _selected_spirit: String = "ember"

var _tab_btns: Array[Button] = []
var _tab_panels: Array[Control] = []

# Atlas tab
var _map_canvas: Control
var _atlas_status_lbl: Label
var _notes_title_lbl: Label
var _notes_list_lbl: RichTextLabel

# Spirit Journal tab
var _spirit_btns: Dictionary = {}
var _spirit_detail_img: TextureRect
var _spirit_detail_name: Label
var _spirit_detail_role: Label
var _spirit_detail_bio: RichTextLabel

# Bag tab
var _bag_ink_lbl: Label
var _bag_list_box: VBoxContainer

# Settings tab
var _btn_lang_en: Button
var _btn_lang_ja: Button
var _speed_btns: Dictionary = {}
var _touch_btns: Dictionary = {}
var _amb_slider: HSlider
var _bgm_slider: HSlider
var _sfx_slider: HSlider
var _save_btn: Button
var _title_btn: Button
var _close_btn: Button
var _save_toast_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	LocalizationManager.locale_changed.connect(func(_l): _refresh_all())
	GameState.state_changed.connect(func(): if is_open: _refresh_all())


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.08, 0.06, 0.72)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := SafeAreaMargin.new()
	add_child(margin)

	var book_panel := PanelContainer.new()
	book_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	book_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT, StorybookTheme.COL_SEPIA, 16, 3, 20))
	margin.add_child(book_panel)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 14)
	book_panel.add_child(root_v)

	# Top Tab Bar + Close
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	root_v.add_child(tab_row)

	for i in 4:
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(140, 50)
		var idx := i
		tb.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_select_tab(idx)
		)
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(sp)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(120, 50)
	_close_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close()
	)
	tab_row.add_child(_close_btn)

	# Content Stack
	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(stack)

	_tab_panels.append(_build_atlas_tab())
	_tab_panels.append(_build_journal_tab())
	_tab_panels.append(_build_bag_tab())
	_tab_panels.append(_build_settings_tab())
	for p in _tab_panels:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_child(p)


func _build_atlas_tab() -> Control:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)

	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.93, 0.88, 0.76), StorybookTheme.COL_SEPIA, 12, 2, 12))
	hbox.add_child(map_frame)

	_map_canvas = _AtlasMapCanvas.new()
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_child(_map_canvas)

	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(360, 0)
	right_col.add_theme_constant_override("separation", 12)
	hbox.add_child(right_col)

	_atlas_status_lbl = Label.new()
	_atlas_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_atlas_status_lbl.add_theme_font_size_override("font_size", 20)
	right_col.add_child(_atlas_status_lbl)

	_notes_title_lbl = Label.new()
	_notes_title_lbl.add_theme_font_size_override("font_size", 20)
	_notes_title_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	right_col.add_child(_notes_title_lbl)

	var notes_panel := PanelContainer.new()
	notes_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT_DARK, StorybookTheme.COL_SEPIA_SOFT, 10, 1, 12))
	right_col.add_child(notes_panel)

	_notes_list_lbl = RichTextLabel.new()
	_notes_list_lbl.add_theme_font_size_override("normal_font_size", 18)
	_notes_list_lbl.add_theme_color_override("default_color", StorybookTheme.COL_SEPIA)
	notes_panel.add_child(_notes_list_lbl)
	return hbox


func _build_journal_tab() -> Control:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(grid)

	for sid in GameState.SPIRIT_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(160, 168)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(vb)
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var img := TextureRect.new()
		img.name = "Img"
		img.custom_minimum_size = Vector2(108, 108)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(img)

		var lbl := Label.new()
		lbl.name = "Lbl"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 17)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lbl)

		var s_id: String = str(sid)
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_selected_spirit = s_id
			_refresh_journal_tab()
		)
		grid.add_child(btn)
		_spirit_btns[sid] = btn

	var detail := PanelContainer.new()
	detail.custom_minimum_size = Vector2(360, 0)
	detail.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT_DARK, StorybookTheme.COL_SEPIA_SOFT, 12, 2, 16))
	hbox.add_child(detail)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail.add_child(dv)

	_spirit_detail_img = TextureRect.new()
	_spirit_detail_img.custom_minimum_size = Vector2(180, 180)
	_spirit_detail_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spirit_detail_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dv.add_child(_spirit_detail_img)

	_spirit_detail_name = Label.new()
	_spirit_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spirit_detail_name.add_theme_font_size_override("font_size", 24)
	dv.add_child(_spirit_detail_name)

	_spirit_detail_role = Label.new()
	_spirit_detail_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spirit_detail_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spirit_detail_role.add_theme_font_size_override("font_size", 17)
	_spirit_detail_role.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	dv.add_child(_spirit_detail_role)

	_spirit_detail_bio = RichTextLabel.new()
	_spirit_detail_bio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_spirit_detail_bio.add_theme_font_size_override("normal_font_size", 19)
	_spirit_detail_bio.add_theme_color_override("default_color", StorybookTheme.COL_SEPIA)
	dv.add_child(_spirit_detail_bio)
	return hbox


func _build_bag_tab() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)

	_bag_ink_lbl = Label.new()
	_bag_ink_lbl.add_theme_font_size_override("font_size", 24)
	_bag_ink_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	vb.add_child(_bag_ink_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_bag_list_box = VBoxContainer.new()
	_bag_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_bag_list_box)
	return vb


func _build_settings_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 16)
	scroll.add_child(vb)

	# Language Row
	var lang_row := _make_setting_row("ui_lang_label")
	vb.add_child(lang_row["row"])
	_btn_lang_en = Button.new()
	_btn_lang_en.custom_minimum_size = Vector2(130, 48)
	_btn_lang_en.text = "English"
	_btn_lang_en.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		LocalizationManager.set_locale("en")
		SaveManager.save_settings()
	)
	lang_row["controls"].add_child(_btn_lang_en)

	_btn_lang_ja = Button.new()
	_btn_lang_ja.custom_minimum_size = Vector2(130, 48)
	_btn_lang_ja.text = "日本語"
	_btn_lang_ja.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		LocalizationManager.set_locale("ja")
		SaveManager.save_settings()
	)
	lang_row["controls"].add_child(_btn_lang_ja)

	# Text Speed Row
	var spd_row := _make_setting_row("ui_text_speed")
	vb.add_child(spd_row["row"])
	for sp_id in ["normal", "fast", "instant"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(110, 48)
		var sid: String = str(sp_id)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			GameState.text_speed = sid
			SaveManager.save_settings()
			_refresh_settings_tab()
		)
		spd_row["controls"].add_child(b)
		_speed_btns[sp_id] = b

	# Touch Controls Row (Mobile Twist #2)
	var tch_row := _make_setting_row("ui_touch_label")
	vb.add_child(tch_row["row"])
	for tm in ["auto", "on", "off"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(110, 48)
		var t_mode: String = str(tm)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			GameState.set_touch_controls_mode(t_mode)
			SaveManager.save_settings()
			_refresh_settings_tab()
		)
		tch_row["controls"].add_child(b)
		_touch_btns[tm] = b

	# Volumes
	var amb_row := _make_setting_row("ui_ambient_vol")
	vb.add_child(amb_row["row"])
	_amb_slider = HSlider.new()
	_amb_slider.custom_minimum_size = Vector2(240, 36)
	_amb_slider.min_value = 0.0
	_amb_slider.max_value = 1.0
	_amb_slider.step = 0.05
	_amb_slider.value = GameState.ambient_volume
	_amb_slider.value_changed.connect(func(v: float):
		AudioManager.set_ambient_volume(v)
		SaveManager.save_settings()
	)
	amb_row["controls"].add_child(_amb_slider)

	var bgm_row := _make_setting_row("ui_bgm_vol")
	vb.add_child(bgm_row["row"])
	_bgm_slider = HSlider.new()
	_bgm_slider.custom_minimum_size = Vector2(240, 36)
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 1.0
	_bgm_slider.step = 0.05
	_bgm_slider.value = GameState.bgm_volume
	_bgm_slider.value_changed.connect(func(v: float):
		AudioManager.set_bgm_volume(v)
		SaveManager.save_settings()
	)
	bgm_row["controls"].add_child(_bgm_slider)

	var sfx_row := _make_setting_row("ui_sfx_vol")
	vb.add_child(sfx_row["row"])
	_sfx_slider = HSlider.new()
	_sfx_slider.custom_minimum_size = Vector2(240, 36)
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = GameState.sfx_volume
	_sfx_slider.value_changed.connect(func(v: float):
		AudioManager.set_sfx_volume(v)
		SaveManager.save_settings()
	)
	sfx_row["controls"].add_child(_sfx_slider)

	# Save / Return to Title Row
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 16)
	vb.add_child(act_row)

	_save_btn = Button.new()
	_save_btn.custom_minimum_size = Vector2(180, 52)
	_save_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		save_requested.emit()
		_save_toast_lbl.text = LocalizationManager.tr_key("ui_saved_toast")
	)
	act_row.add_child(_save_btn)

	_title_btn = Button.new()
	_title_btn.custom_minimum_size = Vector2(200, 52)
	_title_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close()
		return_to_title_requested.emit()
	)
	act_row.add_child(_title_btn)

	_save_toast_lbl = Label.new()
	_save_toast_lbl.add_theme_color_override("font_color", Color(0.24, 0.50, 0.25))
	act_row.add_child(_save_toast_lbl)
	return scroll


func _make_setting_row(label_key: String) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	var lbl := Label.new()
	lbl.name = "Lbl"
	lbl.set_meta("loc_key", label_key)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 20)
	hb.add_child(lbl)
	var ctrls := HBoxContainer.new()
	ctrls.add_theme_constant_override("separation", 10)
	hb.add_child(ctrls)
	return {"row": hb, "controls": ctrls}


func open(initial_tab: int = 0, from_title: bool = false) -> void:
	_from_title = from_title
	is_open = true
	visible = true
	_save_toast_lbl.text = ""
	_select_tab(initial_tab)
	_refresh_all()


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _select_tab(idx: int) -> void:
	_current_tab = idx
	for i in _tab_panels.size():
		_tab_panels[i].visible = (i == idx)
		_tab_btns[i].modulate = Color(1.0, 0.94, 0.78) if i == idx else Color(1, 1, 1)


func _refresh_all() -> void:
	var tab_keys := ["ui_tab_atlas", "ui_tab_journal", "ui_tab_bag", "ui_tab_settings"]
	for i in _tab_btns.size():
		_tab_btns[i].text = LocalizationManager.tr_key(tab_keys[i])
		_tab_btns[i].disabled = _from_title and (i < 3)
	_close_btn.text = LocalizationManager.tr_key("ui_close")

	_refresh_atlas_tab()
	_refresh_journal_tab()
	_refresh_bag_tab()
	_refresh_settings_tab()


func _refresh_atlas_tab() -> void:
	_atlas_status_lbl.text = LocalizationManager.tr_key("ui_atlas_status_restored" if GameState.is_coast_restored else "ui_atlas_status_blank")
	_notes_title_lbl.text = LocalizationManager.tr_key("ui_margin_notes")
	if GameState.margin_notes.is_empty():
		_notes_list_lbl.text = LocalizationManager.tr_key("ui_no_notes_yet")
	else:
		var lines: Array[String] = []
		for nk in GameState.margin_notes:
			lines.append("• " + LocalizationManager.tr_key(nk))
		_notes_list_lbl.text = "\n\n".join(lines)
	_map_canvas.queue_redraw()


func _refresh_journal_tab() -> void:
	for sid in GameState.SPIRIT_ORDER:
		var btn: Button = _spirit_btns[sid]
		var unlocked := bool(GameState.spirits.get(sid, false))
		var img: TextureRect = btn.find_child("Img", true, false)
		var lbl: Label = btn.find_child("Lbl", true, false)
		var tex_path := "res://assets/spirits/%s%s.png" % [sid, "" if unlocked else "_silhouette"]
		img.texture = LocalizationManager.load_texture_safe(tex_path)
		lbl.text = LocalizationManager.tr_key("spr_%s_name" % sid) if unlocked else LocalizationManager.tr_key("ui_undiscovered")
		btn.modulate = Color(1.0, 0.95, 0.80) if sid == _selected_spirit else Color(1, 1, 1)

	var sel_unlocked := bool(GameState.spirits.get(_selected_spirit, false))
	var d_path := "res://assets/spirits/%s%s.png" % [_selected_spirit, "" if sel_unlocked else "_silhouette"]
	_spirit_detail_img.texture = LocalizationManager.load_texture_safe(d_path)
	if sel_unlocked:
		_spirit_detail_name.text = LocalizationManager.tr_key("spr_%s_name" % _selected_spirit)
		_spirit_detail_role.text = LocalizationManager.tr_key("spr_%s_role" % _selected_spirit)
		_spirit_detail_bio.text = LocalizationManager.tr_key("spr_%s_bio" % _selected_spirit)
	else:
		_spirit_detail_name.text = LocalizationManager.tr_key("ui_undiscovered")
		_spirit_detail_role.text = LocalizationManager.tr_key("spr_%s_role" % _selected_spirit)
		_spirit_detail_bio.text = LocalizationManager.tr_key("spr_%s_hint" % _selected_spirit)


func _refresh_bag_tab() -> void:
	_bag_ink_lbl.text = "%s: %d" % [LocalizationManager.tr_key("ui_memory_ink"), GameState.memory_ink]
	for c in _bag_list_box.get_children():
		c.queue_free()
	for iid in GameState.ITEM_ORDER:
		var got := bool(GameState.collected_ever.get(iid, false))
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT_DARK, StorybookTheme.COL_SEPIA_SOFT, 10, 1, 12))
		_bag_list_box.add_child(p)
		var vb := VBoxContainer.new()
		p.add_child(vb)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 20)
		title.text = ("✓ " + LocalizationManager.tr_key(iid + "_name")) if got else ("○ " + LocalizationManager.tr_key("ui_undiscovered"))
		vb.add_child(title)
		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 17)
		desc.add_theme_color_override("font_color", StorybookTheme.COL_SEPIA_SOFT)
		desc.text = LocalizationManager.tr_key(iid + "_desc") if got else "..."
		vb.add_child(desc)


func _refresh_settings_tab() -> void:
	for node in _tab_panels[3].find_children("*", "Label", true, false):
		var lbl := node as Label
		if lbl != null and lbl.has_meta("loc_key"):
			lbl.text = LocalizationManager.tr_key(str(lbl.get_meta("loc_key")))

	_btn_lang_en.modulate = Color(1.0, 0.92, 0.72) if LocalizationManager.current_locale == "en" else Color(1, 1, 1)
	_btn_lang_ja.modulate = Color(1.0, 0.92, 0.72) if LocalizationManager.current_locale == "ja" else Color(1, 1, 1)

	var spd_keys := {"normal": "ui_speed_normal", "fast": "ui_speed_fast", "instant": "ui_speed_instant"}
	for k in _speed_btns.keys():
		_speed_btns[k].text = LocalizationManager.tr_key(spd_keys[k])
		_speed_btns[k].modulate = Color(1.0, 0.92, 0.72) if GameState.text_speed == k else Color(1, 1, 1)

	var tch_keys := {"auto": "ui_touch_auto", "on": "ui_touch_on", "off": "ui_touch_off"}
	for k in _touch_btns.keys():
		_touch_btns[k].text = LocalizationManager.tr_key(tch_keys[k])
		_touch_btns[k].modulate = Color(1.0, 0.92, 0.72) if GameState.touch_controls_mode == k else Color(1, 1, 1)

	_save_btn.text = LocalizationManager.tr_key("ui_save")
	_save_btn.visible = not _from_title
	_title_btn.text = LocalizationManager.tr_key("ui_return_title")
	_title_btn.visible = not _from_title


class _AtlasMapCanvas extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10 or h < 10:
			return
		var ink := Color(0.32, 0.23, 0.16, 0.92)
		var restored := GameState.is_coast_restored
		var tex_path := "res://assets/maps/brinewick_restored.png" if restored else "res://assets/maps/brinewick_blank.png"
		var map_tex := LocalizationManager.load_texture_safe(tex_path)
		var draw_rect := Rect2(0, 0, w, h)
		if map_tex != null:
			var aspect := float(map_tex.get_width()) / maxf(1.0, float(map_tex.get_height()))
			var box_aspect := w / h
			if box_aspect > aspect:
				var rw := h * aspect
				draw_rect = Rect2((w - rw) * 0.5, 0.0, rw, h)
			else:
				var rh := w / aspect
				draw_rect = Rect2(0.0, (h - rh) * 0.5, w, rh)
			draw_texture_rect(map_tex, draw_rect, false)

		var rx := draw_rect.position.x
		var ry := draw_rect.position.y
		var rw2 := draw_rect.size.x
		var rh2 := draw_rect.size.y

		var p_harbour := Vector2(rx + rw2 * 0.44, ry + rh2 * 0.80)
		var p_bakery := Vector2(rx + rw2 * 0.27, ry + rh2 * 0.62)
		var p_pier := Vector2(rx + rw2 * 0.72, ry + rh2 * 0.78)
		var p_pools := Vector2(rx + rw2 * 0.74, ry + rh2 * 0.50)
		var p_light := Vector2(rx + rw2 * 0.60, ry + rh2 * 0.18)

		if restored:
			draw_line(p_harbour, p_bakery, ink, 2.5)
			draw_line(p_harbour, p_pier, ink, 2.5)
			draw_line(p_pier, p_pools, ink, 2.0)
			draw_line(p_harbour, p_light, Color(0.80, 0.44, 0.18), 3.0)
			for pt in [p_harbour, p_bakery, p_pier, p_pools, p_light]:
				draw_circle(pt, 6.0, Color(0.95, 0.76, 0.34))
				draw_arc(pt, 8.0, 0.0, TAU, 16, ink, 1.8)
		else:
			draw_dashed_line(p_harbour, p_light, Color(0.45, 0.34, 0.24, 0.55), 2.5, 8.0)
			draw_circle(p_harbour, 6.0, Color(0.85, 0.64, 0.25))
			draw_arc(p_harbour, 8.5, 0.0, TAU, 16, ink, 1.8)

		# Live player position marker mapped roughly from world X [-15..+16], Z [-30..+12]
		var wp := GameState.player_position
		var ux := clampf((wp.x + 15.0) / 31.0, 0.15, 0.85)
		var uy := clampf((wp.z + 30.0) / 42.0, 0.15, 0.85)
		var player_pt := Vector2(rx + rw2 * lerpf(0.24, 0.76, ux), ry + rh2 * lerpf(0.18, 0.82, uy))
		draw_circle(player_pt, 7.0, Color(0.24, 0.56, 0.36))
		draw_arc(player_pt, 10.0, 0.0, TAU, 18, Color(0.98, 0.95, 0.86), 2.2)
