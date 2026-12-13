class_name TouchControlsOverlay
extends Control

signal move_vector_changed(vec: Vector2)
signal interact_pressed
signal lantern_pressed
signal atlas_pressed

const STICK_RADIUS := 72.0
const KNOB_RADIUS := 28.0

var _stick_center := Vector2(128.0, 560.0)
var _stick_touch_idx: int = -1
var _stick_vec: Vector2 = Vector2.ZERO
var _mouse_dragging: bool = false

var _btn_interact: Button
var _btn_lantern: Button
var _btn_atlas: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_buttons()
	_refresh_labels()
	LocalizationManager.locale_changed.connect(func(_l): _refresh_labels())
	GameState.touch_override_changed.connect(func(_m): refresh_visibility())
	refresh_visibility()


func refresh_visibility() -> void:
	visible = GameState.should_show_touch_controls() and GameState.phase == GameState.Phase.EXPLORING


func _build_buttons() -> void:
	var anchor_box := VBoxContainer.new()
	add_child(anchor_box)
	anchor_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	anchor_box.offset_left = -280
	anchor_box.offset_top = -220
	anchor_box.offset_right = -28
	anchor_box.offset_bottom = -28
	anchor_box.add_theme_constant_override("separation", 12)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_END
	top_row.add_theme_constant_override("separation", 12)
	anchor_box.add_child(top_row)

	_btn_atlas = _make_round_btn()
	_btn_atlas.pressed.connect(func(): atlas_pressed.emit())
	top_row.add_child(_btn_atlas)

	_btn_lantern = _make_round_btn()
	_btn_lantern.pressed.connect(func(): lantern_pressed.emit())
	top_row.add_child(_btn_lantern)

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_END
	anchor_box.add_child(bot_row)

	_btn_interact = _make_round_btn(Vector2(138, 74))
	_btn_interact.pressed.connect(func(): interact_pressed.emit())
	bot_row.add_child(_btn_interact)


func _make_round_btn(min_sz: Vector2 = Vector2(96, 64)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	return b


func _refresh_labels() -> void:
	_btn_interact.text = LocalizationManager.tr_key("ui_hint_touch_interact")
	_btn_lantern.text = LocalizationManager.tr_key("ui_hint_touch_lantern")
	_btn_atlas.text = LocalizationManager.tr_key("ui_hint_touch_atlas")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_stick_center = Vector2(126.0, maxf(240.0, size.y - 132.0))
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and t.position.x < size.x * 0.45 and _stick_touch_idx == -1:
			_stick_touch_idx = t.index
			_update_stick(t.position)
			accept_event()
		elif not t.pressed and t.index == _stick_touch_idx:
			_reset_stick()
			accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_touch_idx:
			_update_stick(d.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.position.distance_to(_stick_center) <= STICK_RADIUS * 1.45:
				_mouse_dragging = true
				_update_stick(mb.position)
				accept_event()
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				_reset_stick()
				accept_event()
	elif event is InputEventMouseMotion and _mouse_dragging:
		_update_stick((event as InputEventMouseMotion).position)
		accept_event()


func _update_stick(pos: Vector2) -> void:
	var delta := pos - _stick_center
	var dist := delta.length()
	if dist > STICK_RADIUS:
		delta = delta.normalized() * STICK_RADIUS
	_stick_vec = delta / STICK_RADIUS
	move_vector_changed.emit(_stick_vec)
	queue_redraw()


func _reset_stick() -> void:
	_stick_touch_idx = -1
	_stick_vec = Vector2.ZERO
	move_vector_changed.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	_stick_center = Vector2(126.0, maxf(240.0, size.y - 132.0))
	draw_circle(_stick_center, STICK_RADIUS, Color(0.96, 0.93, 0.85, 0.42))
	draw_arc(_stick_center, STICK_RADIUS, 0.0, TAU, 36, Color(0.29, 0.22, 0.16, 0.72), 2.5)
	# Inner 55% tip-toe threshold ring
	draw_arc(_stick_center, STICK_RADIUS * 0.55, 0.0, TAU, 28, Color(0.85, 0.64, 0.26, 0.78), 2.0)
	var knob_pos := _stick_center + _stick_vec * STICK_RADIUS
	draw_circle(knob_pos, KNOB_RADIUS, Color(0.97, 0.94, 0.87, 0.90))
	draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 24, Color(0.29, 0.22, 0.16, 0.85), 2.5)
