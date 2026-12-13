class_name DialogueController
extends Control

signal sequence_finished(seq_id: String, last_choice: int)
signal line_event_triggered(event_name: String)

var is_active: bool = false
var _sequence: Dictionary = {}
var _lines: Array = []
var _index: int = 0
var _last_choice: int = 0
var _waiting_for_choice: bool = false
var _typing: bool = false
var _type_accum: float = 0.0
var _full_text: String = ""

var _storybook_root: Control
var _backdrop: TextureRect
var _portrait_left: TextureRect
var _portrait_right: TextureRect
var _sb_dlg_panel: PanelContainer
var _cutin_title_panel: PanelContainer
var _cutin_title_lbl: Label
var _sb_speaker_lbl: Label
var _sb_text_lbl: RichTextLabel
var _sb_choices_box: VBoxContainer
var _sb_hint_lbl: Label
var _is_cutin: bool = false
var _cutin_t: float = 0.0

var _quick_root: Control
var _qk_portrait: TextureRect
var _qk_speaker_lbl: Label
var _qk_text_lbl: RichTextLabel
var _qk_choices_box: VBoxContainer
var _qk_hint_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_storybook_ui()
	_build_quick_ui()
	LocalizationManager.locale_changed.connect(func(_l): _on_locale_changed())


func _build_storybook_ui() -> void:
	_storybook_root = Control.new()
	_storybook_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_storybook_root)
	_storybook_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg_col := ColorRect.new()
	bg_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_col.color = Color(0.16, 0.13, 0.10, 1.0)
	_storybook_root.add_child(bg_col)
	bg_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_backdrop = TextureRect.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.modulate = Color(0.95, 0.92, 0.86, 0.55)
	_storybook_root.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := SafeAreaMargin.new()
	_storybook_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Cut-In Title Ribbon (shown only when cutin == true)
	_cutin_title_panel = PanelContainer.new()
	_cutin_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_title_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_cutin_title_panel.visible = false
	_cutin_title_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.96, 0.92, 0.82, 0.90), StorybookTheme.COL_GOLD, 10, 2, 10))
	vbox.add_child(_cutin_title_panel)

	_cutin_title_lbl = Label.new()
	_cutin_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_title_lbl.add_theme_font_size_override("font_size", 18)
	_cutin_title_lbl.add_theme_color_override("font_color", StorybookTheme.COL_SEPIA)
	_cutin_title_panel.add_child(_cutin_title_lbl)

	# Portrait Stage Row
	var stage_row := HBoxContainer.new()
	stage_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_row.add_theme_constant_override("separation", 40)
	vbox.add_child(stage_row)

	_portrait_left = _make_portrait_slot(Vector2(240, 240))
	stage_row.add_child(_portrait_left.get_parent())

	var mid_gap := Control.new()
	mid_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_row.add_child(mid_gap)

	_portrait_right = _make_portrait_slot(Vector2(240, 240))
	stage_row.add_child(_portrait_right.get_parent())

	# Choices Box above dialogue
	_sb_choices_box = VBoxContainer.new()
	_sb_choices_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_choices_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_sb_choices_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_sb_choices_box)

	# Parchment Dialogue Box (mouse_filter IGNORE so clicking text advances cleanly!)
	_sb_dlg_panel = PanelContainer.new()
	_sb_dlg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_dlg_panel.custom_minimum_size = Vector2(0, 215)
	_sb_dlg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_dlg_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT, StorybookTheme.COL_SEPIA, 14, 3, 20))
	vbox.add_child(_sb_dlg_panel)

	var d_vbox := VBoxContainer.new()
	d_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_vbox.add_theme_constant_override("separation", 8)
	_sb_dlg_panel.add_child(d_vbox)

	_sb_speaker_lbl = Label.new()
	_sb_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_speaker_lbl.add_theme_font_size_override("font_size", 22)
	_sb_speaker_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	d_vbox.add_child(_sb_speaker_lbl)

	_sb_text_lbl = RichTextLabel.new()
	_sb_text_lbl.bbcode_enabled = false
	_sb_text_lbl.fit_content = false
	_sb_text_lbl.scroll_active = false
	_sb_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sb_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sb_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_text_lbl.add_theme_font_size_override("normal_font_size", 24)
	_sb_text_lbl.add_theme_color_override("default_color", StorybookTheme.COL_SEPIA)
	d_vbox.add_child(_sb_text_lbl)

	_sb_hint_lbl = Label.new()
	_sb_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sb_hint_lbl.add_theme_font_size_override("font_size", 16)
	_sb_hint_lbl.add_theme_color_override("font_color", StorybookTheme.COL_SEPIA_SOFT)
	d_vbox.add_child(_sb_hint_lbl)


func _build_quick_ui() -> void:
	_quick_root = Control.new()
	_quick_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quick_root)
	_quick_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := SafeAreaMargin.new()
	_quick_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_sp)

	_qk_choices_box = VBoxContainer.new()
	_qk_choices_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qk_choices_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_qk_choices_box)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(0, 195)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT, StorybookTheme.COL_SEPIA, 14, 2, 18))
	vbox.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 18)
	panel.add_child(hbox)

	_qk_portrait = _make_portrait_slot(Vector2(140, 140))
	hbox.add_child(_qk_portrait.get_parent())

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 6)
	hbox.add_child(text_col)

	_qk_speaker_lbl = Label.new()
	_qk_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qk_speaker_lbl.add_theme_font_size_override("font_size", 22)
	_qk_speaker_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	text_col.add_child(_qk_speaker_lbl)

	_qk_text_lbl = RichTextLabel.new()
	_qk_text_lbl.bbcode_enabled = false
	_qk_text_lbl.fit_content = false
	_qk_text_lbl.scroll_active = false
	_qk_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_qk_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qk_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_qk_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qk_text_lbl.add_theme_font_size_override("normal_font_size", 23)
	_qk_text_lbl.add_theme_color_override("default_color", StorybookTheme.COL_SEPIA)
	text_col.add_child(_qk_text_lbl)

	_qk_hint_lbl = Label.new()
	_qk_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qk_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_qk_hint_lbl.add_theme_font_size_override("font_size", 15)
	_qk_hint_lbl.add_theme_color_override("font_color", StorybookTheme.COL_SEPIA_SOFT)
	text_col.add_child(_qk_hint_lbl)


func _make_portrait_slot(sz: Vector2) -> TextureRect:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_END
	frame.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT_DARK, StorybookTheme.COL_SEPIA, 10, 2, 6))
	frame.visible = false
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(tr)
	return tr


func start_sequence(seq: Dictionary) -> void:
	_sequence = seq
	_lines = seq.get("lines", [])
	_index = 0
	_last_choice = 0
	if _lines.is_empty():
		sequence_finished.emit(seq.get("id", ""), 0)
		return
	is_active = true
	visible = true
	var is_sb: bool = seq.get("mode", "quick") == "storybook"
	_is_cutin = bool(seq.get("cutin", false))
	_cutin_t = 0.0
	_storybook_root.visible = is_sb
	_quick_root.visible = not is_sb
	if is_sb:
		var bd := str(seq.get("backdrop", "res://assets/backdrops/brinewick_dawn.png"))
		_backdrop.texture = LocalizationManager.load_texture_safe(bd)
		_backdrop.modulate = Color(1.0, 1.0, 1.0, 1.0) if _is_cutin else Color(0.95, 0.92, 0.86, 0.55)
		_backdrop.scale = Vector2.ONE
		_sb_dlg_panel.custom_minimum_size = Vector2(0, 178) if _is_cutin else Vector2(0, 215)
		var p_sz := Vector2(180, 180) if _is_cutin else Vector2(240, 240)
		_portrait_left.custom_minimum_size = p_sz
		_portrait_right.custom_minimum_size = p_sz
		if _is_cutin and seq.has("cutin_title") and not str(seq["cutin_title"]).is_empty():
			_cutin_title_lbl.text = LocalizationManager.tr_key(str(seq["cutin_title"]))
			_cutin_title_panel.visible = true
		else:
			_cutin_title_panel.visible = false
		(_portrait_left.get_parent() as Control).visible = false
		(_portrait_right.get_parent() as Control).visible = false
	_show_current_line(true)


func get_current_rendered_text() -> String:
	if _storybook_root.visible:
		return _sb_text_lbl.text
	return _qk_text_lbl.text


func get_current_line_index() -> int:
	return _index


func _format_line_text(line: Dictionary) -> String:
	if line.has("item_card_id"):
		var item_id := str(line["item_card_id"])
		var header := LocalizationManager.tr_key("ui_item_acquired_header")
		var iname := LocalizationManager.tr_key(item_id + "_name")
		var idesc := LocalizationManager.tr_key(item_id + "_desc")
		var prog := LocalizationManager.tr_key("ui_ink_gained_line") % [GameState.memory_ink, GameState.collected_ever.size()]
		return "%s: %s\n%s\n%s" % [header, iname, idesc, prog]
	return LocalizationManager.tr_key(str(line.get("text", "")))


func _show_current_line(fire_event: bool) -> void:
	var line: Dictionary = _lines[_index]
	var spk := LocalizationManager.tr_key(str(line.get("speaker", "spk_narration")))
	_full_text = _format_line_text(line)
	var portrait_path := str(line.get("portrait", ""))
	var side := str(line.get("side", "left"))
	var is_margin := bool(line.get("is_margin", false))
	var text_col := Color(0.42, 0.28, 0.16) if is_margin else StorybookTheme.COL_SEPIA

	if fire_event and line.has("event"):
		line_event_triggered.emit(str(line["event"]))

	var choices: Array = line.get("choices", [])
	_waiting_for_choice = not choices.is_empty()

	if _storybook_root.visible:
		_sb_speaker_lbl.text = spk
		_sb_text_lbl.text = _full_text
		_sb_text_lbl.add_theme_color_override("default_color", text_col)
		_sb_hint_lbl.text = "" if _waiting_for_choice else LocalizationManager.tr_key("ui_continue_prompt")
		_update_storybook_portraits(portrait_path, side)
		_rebuild_choices(_sb_choices_box, choices)
	else:
		_qk_speaker_lbl.text = spk
		_qk_text_lbl.text = _full_text
		_qk_text_lbl.add_theme_color_override("default_color", text_col)
		_qk_hint_lbl.text = "" if _waiting_for_choice else LocalizationManager.tr_key("ui_continue_prompt")
		var p_frame := _qk_portrait.get_parent() as Control
		if portrait_path.is_empty():
			p_frame.visible = false
		else:
			_qk_portrait.texture = LocalizationManager.load_texture_safe(portrait_path)
			p_frame.visible = (_qk_portrait.texture != null)
		_rebuild_choices(_qk_choices_box, choices)

	_start_typing(fire_event)


func _update_storybook_portraits(path: String, side: String) -> void:
	var left_frame := _portrait_left.get_parent() as Control
	var right_frame := _portrait_right.get_parent() as Control
	if path.is_empty():
		if _is_cutin:
			left_frame.visible = false
			right_frame.visible = false
		else:
			left_frame.modulate = Color(1, 1, 1, 0.55)
			right_frame.modulate = Color(1, 1, 1, 0.55)
		return
	var tex := LocalizationManager.load_texture_safe(path)
	if side == "right":
		_portrait_right.texture = tex
		right_frame.visible = (tex != null)
		right_frame.modulate = Color(1, 1, 1, 1.0)
		left_frame.modulate = Color(0.85, 0.82, 0.78, 0.65)
	else:
		_portrait_left.texture = tex
		left_frame.visible = (tex != null)
		left_frame.modulate = Color(1, 1, 1, 1.0)
		right_frame.modulate = Color(0.85, 0.82, 0.78, 0.65)


func _rebuild_choices(box: VBoxContainer, choices: Array) -> void:
	for c in box.get_children():
		c.queue_free()
	for ch in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(380, 52)
		btn.text = LocalizationManager.tr_key(str(ch["label"]))
		var val := int(ch["value"])
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_last_choice = val
			_waiting_for_choice = false
			_advance()
		)
		box.add_child(btn)


func _start_typing(reset_chars: bool) -> void:
	var rtl := _sb_text_lbl if _storybook_root.visible else _qk_text_lbl
	if GameState.text_speed == "instant" or not reset_chars:
		rtl.visible_characters = -1
		_typing = false
	else:
		rtl.visible_characters = 0
		_type_accum = 0.0
		_typing = true


func _process(delta: float) -> void:
	if is_active and _storybook_root.visible and _is_cutin:
		_cutin_t = minf(_cutin_t + delta * 0.012, 1.0)
		_backdrop.pivot_offset = _backdrop.size * 0.5
		_backdrop.scale = Vector2.ONE * lerpf(1.0, 1.045, _cutin_t)
	if not is_active or not _typing:
		return
	var cps := 75.0 if GameState.text_speed == "fast" else 42.0
	_type_accum += delta * cps
	var rtl := _sb_text_lbl if _storybook_root.visible else _qk_text_lbl
	var target_chars := int(_type_accum)
	if target_chars >= _full_text.length():
		rtl.visible_characters = -1
		_typing = false
	else:
		rtl.visible_characters = target_chars


func _gui_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_advance_input()
			accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_advance_input()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event.is_action_pressed("interact"):
		_handle_advance_input()
		get_viewport().set_input_as_handled()


func _handle_advance_input() -> void:
	if _typing:
		var rtl := _sb_text_lbl if _storybook_root.visible else _qk_text_lbl
		rtl.visible_characters = -1
		_typing = false
		return
	if _waiting_for_choice:
		return
	AudioManager.play_sfx("ui_click", 0.04)
	_advance()


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		var sid := str(_sequence.get("id", ""))
		var ch := _last_choice
		is_active = false
		visible = false
		sequence_finished.emit(sid, ch)
		return
	_show_current_line(true)


func _on_locale_changed() -> void:
	if is_active and _index < _lines.size():
		if _is_cutin and _sequence.has("cutin_title") and not str(_sequence["cutin_title"]).is_empty():
			_cutin_title_lbl.text = LocalizationManager.tr_key(str(_sequence["cutin_title"]))
		_show_current_line(false)
