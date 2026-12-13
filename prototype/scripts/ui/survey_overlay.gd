class_name SurveyOverlay
extends Control

signal triangulation_completed

const LOCK_RADIUS := 68.0
const RETICLE_SPEED := 460.0

var is_active: bool = false
var _camera: Camera3D
var _landmarks_world: Dictionary = {}
var _landmark_order: Array[String] = ["landmark_bakery", "landmark_bell", "landmark_pools"]
var _locked: Dictionary = {}
var _reticle_pos: Vector2 = Vector2(640, 360)
var _hovered_key: String = ""
var _dragging: bool = false
var _pulse_t: float = 0.0

var _title_lbl: Label
var _inst_lbl: Label
var _prog_lbl: Label
var _hover_lbl: Label
var _lock_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	LocalizationManager.locale_changed.connect(func(_l): _refresh_texts())


func _build_ui() -> void:
	var margin := SafeAreaMargin.new()
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var top_panel := PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_theme_stylebox_override("panel", StorybookTheme.make_panel_style(StorybookTheme.COL_PARCHMENT, StorybookTheme.COL_SEPIA, 12, 2, 14))
	vbox.add_child(top_panel)

	var tvbox := VBoxContainer.new()
	tvbox.add_theme_constant_override("separation", 4)
	top_panel.add_child(tvbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	tvbox.add_child(_title_lbl)

	_inst_lbl = Label.new()
	_inst_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inst_lbl.add_theme_font_size_override("font_size", 18)
	tvbox.add_child(_inst_lbl)

	_prog_lbl = Label.new()
	_prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_lbl.add_theme_font_size_override("font_size", 18)
	_prog_lbl.add_theme_color_override("font_color", Color(0.55, 0.31, 0.14))
	tvbox.add_child(_prog_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	var bot_center := HBoxContainer.new()
	bot_center.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_center.add_theme_constant_override("separation", 18)
	vbox.add_child(bot_center)

	var hpanel := PanelContainer.new()
	hpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_center.add_child(hpanel)
	_hover_lbl = Label.new()
	_hover_lbl.custom_minimum_size = Vector2(240, 28)
	_hover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hpanel.add_child(_hover_lbl)

	_lock_btn = Button.new()
	_lock_btn.custom_minimum_size = Vector2(180, 52)
	_lock_btn.pressed.connect(func(): _try_lock_current())
	bot_center.add_child(_lock_btn)


func start_survey(cam: Camera3D, landmark_world_positions: Dictionary) -> void:
	_camera = cam
	_landmarks_world = landmark_world_positions
	_locked.clear()
	_hovered_key = ""
	_reticle_pos = get_viewport_rect().size * 0.5
	is_active = true
	visible = true
	_refresh_texts()
	queue_redraw()


func lock_landmark_for_test(key: String) -> bool:
	if not _landmarks_world.has(key) or _locked.get(key, false):
		return false
	_locked[key] = true
	_refresh_texts()
	queue_redraw()
	return _locked.size() == _landmark_order.size()


func _refresh_texts() -> void:
	_title_lbl.text = LocalizationManager.tr_key("survey_title")
	_inst_lbl.text = LocalizationManager.tr_key("survey_instruction")
	_prog_lbl.text = LocalizationManager.tr_key("survey_progress") % _locked.size()
	_lock_btn.text = LocalizationManager.tr_key("ui_prompt_survey")
	if _hovered_key.is_empty():
		_hover_lbl.text = "..."
	else:
		_hover_lbl.text = "◎ " + LocalizationManager.tr_key(_hovered_key)


func _get_landmark_screen_pos(key: String) -> Vector2:
	if _camera == null or not _landmarks_world.has(key):
		return Vector2(-1000, -1000)
	var wp: Vector3 = _landmarks_world[key]
	if _camera.is_position_behind(wp):
		return Vector2(-1000, -1000)
	return _camera.unproject_position(wp)


func _process(delta: float) -> void:
	if not is_active:
		return
	_pulse_t += delta
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if kb.length_squared() > 0.01:
		_reticle_pos += kb * RETICLE_SPEED * delta
		var vp := get_viewport_rect().size
		_reticle_pos.x = clampf(_reticle_pos.x, 48.0, vp.x - 48.0)
		_reticle_pos.y = clampf(_reticle_pos.y, 110.0, vp.y - 90.0)
	_update_hover()
	queue_redraw()


func _update_hover() -> void:
	var best_k := ""
	var best_d := LOCK_RADIUS
	for k in _landmark_order:
		if _locked.get(k, false):
			continue
		var sp := _get_landmark_screen_pos(k)
		var d := _reticle_pos.distance_to(sp)
		if d < best_d:
			best_d = d
			best_k = k
	if best_k != _hovered_key:
		_hovered_key = best_k
		_refresh_texts()
	_lock_btn.disabled = _hovered_key.is_empty()


func _gui_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging or Input.get_mouse_button_mask() == 0:
			_reticle_pos = mm.position
			_update_hover()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_reticle_pos = mb.position
				_dragging = true
				_update_hover()
				if not _hovered_key.is_empty():
					_try_lock_current()
			else:
				_dragging = false
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_reticle_pos = st.position
			_update_hover()
			if not _hovered_key.is_empty():
				_try_lock_current()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_reticle_pos = sd.position
		_update_hover()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event.is_action_pressed("interact"):
		_try_lock_current()
		get_viewport().set_input_as_handled()


func _try_lock_current() -> void:
	if _hovered_key.is_empty():
		return
	_locked[_hovered_key] = true
	_hovered_key = ""
	AudioManager.play_sfx("survey_lock", 0.04)
	_refresh_texts()
	queue_redraw()
	if _locked.size() >= _landmark_order.size():
		is_active = false
		await get_tree().create_timer(0.65).timeout
		visible = false
		triangulation_completed.emit()


func _draw() -> void:
	if not is_active:
		return
	var locked_pts: Array[Vector2] = []
	for k in _landmark_order:
		var sp := _get_landmark_screen_pos(k)
		if sp.x < -500:
			continue
		var is_lck := bool(_locked.get(k, false))
		if is_lck:
			locked_pts.append(sp)
			draw_circle(sp, 16.0, Color(0.96, 0.78, 0.34, 0.85))
			draw_arc(sp, 22.0, 0.0, TAU, 24, Color(0.29, 0.22, 0.16, 0.9), 2.5)
		else:
			var pulse_r := 26.0 + sin(_pulse_t * 3.5) * 4.5
			var col := Color(0.98, 0.86, 0.44, 0.95) if _hovered_key == k else Color(0.98, 0.92, 0.76, 0.82)
			draw_arc(sp, pulse_r + 6.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.35), 2.0)
			draw_arc(sp, pulse_r, 0.0, TAU, 24, col, 2.8)
			draw_circle(sp, 7.5, col)

	# Triangulation lines between locked landmarks
	if locked_pts.size() >= 2:
		for i in locked_pts.size():
			var a := locked_pts[i]
			var b := locked_pts[(i + 1) % locked_pts.size()]
			if i == locked_pts.size() - 1 and locked_pts.size() < 3:
				continue
			draw_dashed_line(a, b, Color(0.98, 0.80, 0.38, 0.92), 3.0, 10.0)

	# Compass Reticle
	var r_col := Color(0.98, 0.82, 0.35, 1.0) if not _hovered_key.is_empty() else Color(0.97, 0.94, 0.86, 0.92)
	draw_arc(_reticle_pos, 34.0, 0.0, TAU, 32, r_col, 2.5)
	draw_arc(_reticle_pos, 52.0, 0.0, TAU, 32, Color(r_col.r, r_col.g, r_col.b, 0.45), 1.5)
	draw_line(_reticle_pos + Vector2(-44, 0), _reticle_pos + Vector2(-14, 0), r_col, 2.0)
	draw_line(_reticle_pos + Vector2(14, 0), _reticle_pos + Vector2(44, 0), r_col, 2.0)
	draw_line(_reticle_pos + Vector2(0, -44), _reticle_pos + Vector2(0, -14), r_col, 2.0)
	draw_line(_reticle_pos + Vector2(0, 14), _reticle_pos + Vector2(0, 44), r_col, 2.0)
