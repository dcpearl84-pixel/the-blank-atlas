class_name ExplorationHUD
extends Control

signal atlas_button_pressed
signal settings_button_pressed

var _safe_margin: SafeAreaMargin
var _obj_lbl: Label
var _ink_lbl: Label
var _items_lbl: Label
var _lantern_lbl: Label
var _tiptoe_lbl: Label
var _atlas_btn: Button
var _settings_btn: Button
var _hints_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _bravery_panel: PanelContainer
var _bravery_bar: ProgressBar
var _bravery_lbl: Label
var _camera_ref: Camera3D = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_refresh_all()

	LocalizationManager.locale_changed.connect(func(_l): _refresh_all())
	GameState.objective_changed.connect(func(_k): _refresh_all())
	GameState.ink_changed.connect(func(_v): _refresh_all())
	GameState.item_collected.connect(func(_id): _refresh_all())
	GameState.state_changed.connect(func(): _refresh_all())
	GameState.touch_override_changed.connect(func(_m): _refresh_hints_visibility())


func bind_camera(cam: Camera3D) -> void:
	_camera_ref = cam


func _build_ui() -> void:
	_safe_margin = SafeAreaMargin.new()
	add_child(_safe_margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(layout)

	# Top row: Objective (left) + Ink/Lantern/Atlas (right)
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top_row)

	var obj_panel := PanelContainer.new()
	obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(obj_panel)
	_obj_lbl = Label.new()
	_obj_lbl.add_theme_font_size_override("font_size", 18)
	obj_panel.add_child(_obj_lbl)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	var status_hbox := HBoxContainer.new()
	status_hbox.add_theme_constant_override("separation", 10)
	top_row.add_child(status_hbox)

	var ink_panel := PanelContainer.new()
	status_hbox.add_child(ink_panel)
	_ink_lbl = Label.new()
	_ink_lbl.add_theme_font_size_override("font_size", 18)
	ink_panel.add_child(_ink_lbl)

	var items_panel := PanelContainer.new()
	status_hbox.add_child(items_panel)
	_items_lbl = Label.new()
	_items_lbl.add_theme_font_size_override("font_size", 18)
	items_panel.add_child(_items_lbl)

	var lan_panel := PanelContainer.new()
	status_hbox.add_child(lan_panel)
	_lantern_lbl = Label.new()
	_lantern_lbl.add_theme_font_size_override("font_size", 18)
	lan_panel.add_child(_lantern_lbl)

	_tiptoe_lbl = Label.new()
	_tiptoe_lbl.visible = false
	var tt_panel := PanelContainer.new()
	tt_panel.visible = false
	tt_panel.name = "TiptoePanel"
	tt_panel.add_child(_tiptoe_lbl)
	status_hbox.add_child(tt_panel)

	_atlas_btn = Button.new()
	_atlas_btn.custom_minimum_size = Vector2(104, 48)
	_atlas_btn.focus_mode = Control.FOCUS_NONE
	_atlas_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		atlas_button_pressed.emit()
	)
	status_hbox.add_child(_atlas_btn)

	_settings_btn = Button.new()
	_settings_btn.custom_minimum_size = Vector2(104, 48)
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		settings_button_pressed.emit()
	)
	status_hbox.add_child(_settings_btn)

	# Toast Notification
	var toast_center := CenterContainer.new()
	toast_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(toast_center)
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.99, 0.96, 0.87, 0.98), StorybookTheme.COL_GOLD, 12, 2, 12))
	toast_center.add_child(_toast_panel)
	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 20)
	_toast_panel.add_child(_toast_lbl)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(mid_spacer)

	# Bottom Prompt & Hints
	var prompt_center := CenterContainer.new()
	prompt_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(prompt_center)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.98, 0.95, 0.88, 0.96), StorybookTheme.COL_GOLD, 14, 2, 10))
	prompt_center.add_child(_prompt_panel)
	_prompt_lbl = Label.new()
	_prompt_lbl.add_theme_font_size_override("font_size", 20)
	_prompt_panel.add_child(_prompt_lbl)

	var hints_panel := PanelContainer.new()
	hints_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints_panel.name = "HintsPanel"
	hints_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.95, 0.91, 0.82, 0.84), StorybookTheme.COL_SEPIA_SOFT, 8, 1, 8))
	layout.add_child(hints_panel)
	_hints_lbl = Label.new()
	_hints_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hints_lbl.add_theme_font_size_override("font_size", 16)
	hints_panel.add_child(_hints_lbl)

	# Floating 3-second Pocha Bravery Bubble Ring (screen-projected)
	_bravery_panel = PanelContainer.new()
	_bravery_panel.visible = false
	_bravery_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bravery_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(Color(0.90, 0.97, 1.0, 0.94), Color(0.28, 0.62, 0.78), 14, 2, 8))
	add_child(_bravery_panel)
	var bvbox := VBoxContainer.new()
	_bravery_panel.add_child(bvbox)
	_bravery_lbl = Label.new()
	_bravery_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bravery_lbl.add_theme_font_size_override("font_size", 15)
	_bravery_lbl.text = "Pocha 3s"
	bvbox.add_child(_bravery_lbl)
	_bravery_bar = ProgressBar.new()
	_bravery_bar.custom_minimum_size = Vector2(128, 14)
	_bravery_bar.max_value = 1.0
	_bravery_bar.show_percentage = false
	bvbox.add_child(_bravery_bar)


func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2


func set_interact_prompt(interactable: DioramaInteractable) -> void:
	if interactable == null:
		_prompt_panel.visible = false
		return
	var verb := LocalizationManager.tr_key(interactable.prompt_key)
	var prefix := "" if GameState.should_show_touch_controls() else "[E] "
	_prompt_lbl.text = prefix + verb
	_prompt_panel.visible = true


func set_tiptoe_active(active: bool) -> void:
	var tt_panel := _tiptoe_lbl.get_parent() as Control
	if tt_panel != null:
		tt_panel.visible = active
	_tiptoe_lbl.visible = active


func update_pocha_bravery(ratio: float, world_pos: Vector3, is_vis: bool, is_ready: bool) -> void:
	if not is_vis or _camera_ref == null:
		_bravery_panel.visible = false
		return
	if _camera_ref.is_position_behind(world_pos):
		_bravery_panel.visible = false
		return
	var sp := _camera_ref.unproject_position(world_pos)
	_bravery_panel.visible = true
	_bravery_panel.position = sp - Vector2(72, 54)
	_bravery_bar.value = ratio
	if is_ready:
		_bravery_lbl.text = "★ " + LocalizationManager.tr_key("ui_prompt_offer_shell")
	else:
		_bravery_lbl.text = "%s %.1fs / 3.0s" % [LocalizationManager.tr_key("spk_pocha"), ratio * 3.0]


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _refresh_hints_visibility() -> void:
	var hp := _hints_lbl.get_parent() as Control
	if hp != null:
		hp.visible = not GameState.should_show_touch_controls()


func _refresh_all() -> void:
	_obj_lbl.text = LocalizationManager.tr_key(GameState.objective_key)
	_ink_lbl.text = "%s: %d" % [LocalizationManager.tr_key("ui_memory_ink"), GameState.memory_ink]
	_items_lbl.text = LocalizationManager.tr_key("ui_items_progress") % GameState.collected_ever.size()
	_lantern_lbl.text = LocalizationManager.tr_key("ui_lantern_on" if GameState.lantern_lit else "ui_lantern_off")
	_tiptoe_lbl.text = LocalizationManager.tr_key("ui_tiptoe_active")
	_atlas_btn.text = LocalizationManager.tr_key("ui_tab_atlas")
	_settings_btn.text = LocalizationManager.tr_key("ui_hud_settings")
	_hints_lbl.text = LocalizationManager.tr_key("ui_hint_controls")
	_refresh_hints_visibility()
