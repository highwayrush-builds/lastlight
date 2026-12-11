class_name UI
extends RefCounted

const ORANGE := Color(1.0, 0.62, 0.24)
const WARM_WHITE := Color(0.96, 0.94, 0.89)
const MUTED := Color(0.62, 0.62, 0.66)

static func style(bg: Color, border: Color, radius: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

static func button(text: String, font_size: int = 26, width: int = 420) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 66)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", WARM_WHITE)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", style(Color(0.06, 0.07, 0.10, 0.88), Color(0.34, 0.22, 0.13)))
	b.add_theme_stylebox_override("hover", style(Color(0.15, 0.10, 0.07, 0.95), ORANGE))
	b.add_theme_stylebox_override("pressed", style(Color(0.22, 0.14, 0.08, 1.0), ORANGE))
	b.add_theme_stylebox_override("focus", style(Color(0, 0, 0, 0), ORANGE))
	return b

static func label(text: String, size: int = 22, color: Color = WARM_WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func panel(bg: Color = Color(0.04, 0.05, 0.07, 0.82)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := style(bg, Color(0.28, 0.19, 0.12), 18)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 22
	s.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", s)
	return p
