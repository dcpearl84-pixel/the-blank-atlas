class_name SafeAreaMargin
extends MarginContainer

const BASE_PAD := 18


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_margins()
	get_viewport().size_changed.connect(_update_margins)


func _update_margins() -> void:
	var left := BASE_PAD
	var top := BASE_PAD
	var right := BASE_PAD
	var bottom := BASE_PAD

	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x > 0.0 and win_size.y > 0.0:
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var vp_size := get_viewport_rect().size
			var sx := vp_size.x / win_size.x
			var sy := vp_size.y / win_size.y
			left = maxi(BASE_PAD, int(safe.position.x * sx) + 8)
			top = maxi(BASE_PAD, int(safe.position.y * sy) + 8)
			right = maxi(BASE_PAD, int((win_size.x - (safe.position.x + safe.size.x)) * sx) + 8)
			bottom = maxi(BASE_PAD, int((win_size.y - (safe.position.y + safe.size.y)) * sy) + 8)

	add_theme_constant_override("margin_left", left)
	add_theme_constant_override("margin_top", top)
	add_theme_constant_override("margin_right", right)
	add_theme_constant_override("margin_bottom", bottom)
