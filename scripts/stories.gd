extends Control
## The library: six short stories, all open from the start. The player picks one.

const MENU_BG := preload("res://shaders/menu_bg.gdshader")

const STORIES := [
	{
		"id": "salma_younes",
		"title": "سلمى ويونس",
		"line": "محطة قطار مقطوعة الكهرباء، وفانوس واحد، ووعد لأمّهما إنها ترجّعه حيّ.",
	},
	{
		"id": "layla_yassin",
		"title": "ليلى وياسين",
		"line": "مخزن تحت الأرض، وممر ضيّق، وممر تاني مفيش فيه نور خالص.",
	},
	{
		"id": "tarek_karim",
		"title": "طارق وكريم",
		"line": "أصحاب من الطفولة، وظلّ واحد بينهم بيطول شبر كل ليلة.",
	},
	{
		"id": "ali_saeed",
		"title": "علي وسعيد",
		"line": "مهندس وصحفي، وآخر شحنة نور فضلت في المدينة.",
	},
	{
		"id": "sayed_youssef",
		"title": "سيد ويوسف",
		"line": "أب وابنه، وبطارية واحدة تكفي واحد بس.",
	},
	{
		"id": "hoda_seif",
		"title": "هدى وسيف",
		"line": "أخ وأخته، وقرية اتحرقت ورا ضهورهم، وفانوس بينهم.",
	},
]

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

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 70)
	margin.add_theme_constant_override("margin_right", 70)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var title := UI.label("آخر نور", 54, UI.WARM_WHITE)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.15, 0.07, 0.02, 0.9))
	col.add_child(title)

	col.add_child(UI.label("ست قصص قصيرة. اختار اللي تحبّه، كلهم مفتوحين من الأول.", 21, UI.MUTED))
	col.add_child(_spacer(18))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)

	for story in STORIES:
		grid.add_child(_card(story))

	col.add_child(_spacer(6))

	var back := UI.button("رجوع", 22, 200)
	back.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	col.add_child(back)


func _card(story: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(360, 172)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", _card_style(Color(0.05, 0.06, 0.09, 0.86), Color(0.30, 0.21, 0.14)))
	b.add_theme_stylebox_override("hover", _card_style(Color(0.13, 0.09, 0.06, 0.94), UI.ORANGE))
	b.add_theme_stylebox_override("pressed", _card_style(Color(0.20, 0.13, 0.08, 1.0), UI.ORANGE))
	b.add_theme_stylebox_override("focus", _card_style(Color(0, 0, 0, 0), UI.ORANGE))
	b.pressed.connect(func() -> void: _open(story["id"]))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 24
	vb.offset_top = 20
	vb.offset_right = -24
	vb.offset_bottom = -20
	vb.add_theme_constant_override("separation", 12)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)

	var t := UI.label(story["title"], 30, UI.WARM_WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)

	var line := UI.label(story["line"], 17, Color(0.68, 0.66, 0.62))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(line)

	return b


func _card_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	return s


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _open(id: String) -> void:
	Session.story_id = id
	Session.mode = Session.Mode.LOCAL
	get_tree().change_scene_to_file("res://scenes/game.tscn")
