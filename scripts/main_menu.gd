extends Control

const MENU_BG := preload("res://shaders/menu_bg.gdshader")

var _mat: ShaderMaterial
var _t := 0.0

func _ready() -> void:
	_build()

func _process(delta: float) -> void:
	_t += delta
	if _mat:
		var f := 0.88 + 0.10 * sin(_t * 6.3) + 0.05 * sin(_t * 21.7 + 1.3)
		_mat.set_shader_parameter("flicker", f)

func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = MENU_BG
	bg.material = _mat
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(col)

	var title := UI.label("آخر نور", 96, UI.WARM_WHITE)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0.15, 0.07, 0.02, 0.9))
	col.add_child(title)

	col.add_child(UI.label("مولّد واحد، موارد قليلة، وقرار سرّي كل جولة", 24, UI.MUTED))
	col.add_child(_spacer(26))

	var b_friends := UI.button("العب مع أصحاب", 28)
	b_friends.pressed.connect(_on_friends)
	col.add_child(b_friends)

	var b_local := UI.button("لعب محلي", 28)
	b_local.pressed.connect(_on_local)
	col.add_child(b_local)

	col.add_child(_spacer(18))
	col.add_child(UI.label("اللعب مجاني بالكامل — من غير إعلانات ومن غير حساب", 18, Color(0.55, 0.52, 0.48)))

	var ver := UI.label("v0.1 — أول نسخة قابلة للعب", 16, Color(0.40, 0.40, 0.44))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(24, 690)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(ver)

func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _on_friends() -> void:
	Session.mode = Session.Mode.HOST
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")

func _on_local() -> void:
	Session.mode = Session.Mode.LOCAL
	get_tree().change_scene_to_file("res://scenes/stories.tscn")
