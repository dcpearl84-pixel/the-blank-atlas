class_name PageTurnTransition
extends ColorRect

var _mat: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/page_turn.gdshader")
	_mat.set_shader_parameter("progress", 0.0)
	material = _mat
	visible = false


func wipe_in() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	AudioManager.play_sfx("page_turn", 0.04)
	var tw := create_tween()
	tw.tween_method(func(v: float): _mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE)
	await tw.finished


func wipe_out() -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float): _mat.set_shader_parameter("progress", v), 1.0, 0.0, 0.40).set_trans(Tween.TRANS_SINE)
	await tw.finished
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
