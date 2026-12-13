class_name StorybookTheme
extends RefCounted

const COL_PARCHMENT := Color(0.965, 0.941, 0.878, 0.96)
const COL_PARCHMENT_DARK := Color(0.910, 0.867, 0.776, 0.97)
const COL_SEPIA := Color(0.286, 0.216, 0.157, 1.0)
const COL_SEPIA_SOFT := Color(0.455, 0.365, 0.282, 1.0)
const COL_GOLD := Color(0.847, 0.643, 0.255, 1.0)
const COL_HOVER := Color(0.992, 0.969, 0.910, 1.0)
const COL_PRESS := Color(0.875, 0.816, 0.698, 1.0)


static func make_panel_style(bg: Color = COL_PARCHMENT, border_col: Color = COL_SEPIA, radius: int = 12, border_w: int = 2, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0.14, 0.10, 0.06, 0.22)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_btn_style(bg: Color, border_col: Color = COL_SEPIA) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func build_theme() -> Theme:
	var th := Theme.new()
	var ui_font := LocalizationManager.get_ui_font()
	if ui_font != null:
		th.default_font = ui_font
	th.default_font_size = 20

	th.set_stylebox("panel", "PanelContainer", make_panel_style())
	th.set_stylebox("normal", "Button", make_btn_style(COL_PARCHMENT_DARK))
	th.set_stylebox("hover", "Button", make_btn_style(COL_HOVER, COL_GOLD))
	th.set_stylebox("pressed", "Button", make_btn_style(COL_PRESS, COL_SEPIA))
	th.set_stylebox("disabled", "Button", make_btn_style(Color(0.88, 0.85, 0.78, 0.6), Color(0.55, 0.48, 0.40, 0.5)))

	th.set_color("font_color", "Button", COL_SEPIA)
	th.set_color("font_hover_color", "Button", COL_SEPIA)
	th.set_color("font_pressed_color", "Button", COL_SEPIA)
	th.set_color("font_disabled_color", "Button", Color(0.52, 0.46, 0.39, 0.7))
	th.set_font_size("font_size", "Button", 20)

	th.set_color("font_color", "Label", COL_SEPIA)
	th.set_font_size("font_size", "Label", 20)
	return th
