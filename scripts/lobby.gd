extends Control

const MENU_BG := preload("res://shaders/menu_bg.gdshader")

var _slot_labels: Array = []
var _code_label: Label
var _diff_opt: OptionButton

func _ready() -> void:
	Session.make_room_code()
	_build()

func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = MENU_BG
	mat.set_shader_parameter("flicker", 0.7)
	bg.material = mat
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 60
	root.offset_right = -60
	root.offset_top = 40
	root.offset_bottom = -40
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	root.add_child(UI.label("غرفة الانتظار", 44))
	_code_label = UI.label("كود الغرفة: " + Session.room_code, 26, UI.ORANGE)
	root.add_child(_code_label)
	root.add_child(UI.label("اللعب أونلاين لسه بيتظبط — النسخة دي بتلعب على نفس الجهاز مع بوتات", 18, UI.MUTED))

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 18)
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(slots)

	var names := ["انت", "بوت ١", "بوت ٢", "بوت ٣"]
	for i in 4:
		var p := UI.panel()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(56, 56)
		dot.color = UI.ORANGE if i == 0 else Color(0.25, 0.27, 0.33)
		v.add_child(dot)
		var l := UI.label(names[i], 20)
		v.add_child(l)
		var st := UI.label("جاهز" if i == 0 else "بانتظار", 16, UI.MUTED)
		v.add_child(st)
		_slot_labels.append({"panel": p, "state": st})
		p.add_child(v)
		p.custom_minimum_size = Vector2(190, 180)
		slots.add_child(p)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_diff_opt = OptionButton.new()
	_diff_opt.add_item("سهل", 0)
	_diff_opt.add_item("عادي", 1)
	_diff_opt.add_item("صعب", 2)
	_diff_opt.selected = 1
	_diff_opt.custom_minimum_size = Vector2(200, 56)
	row.add_child(_diff_opt)

	var b2 := UI.button("لاعبين: 2", 22, 150)
	b2.pressed.connect(func(): _set_count(2, b2))
	var b3 := UI.button("3", 22, 100)
	b3.pressed.connect(func(): _set_count(3, b3))
	var b4 := UI.button("4", 22, 100)
	b4.pressed.connect(func(): _set_count(4, b4))
	row.add_child(b2)
	row.add_child(b3)
	row.add_child(b4)
	root.add_child(row)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := UI.button("رجوع", 24, 200)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	var start := UI.button("ابدأ", 26, 240)
	start.pressed.connect(_on_start)
	actions.add_child(back)
	actions.add_child(start)
	root.add_child(actions)

func _set_count(n: int, _btn: Button) -> void:
	Session.players_expected = n
	for i in _slot_labels.size():
		var st: Label = _slot_labels[i]["state"]
		st.text = "جاهز" if i < n else "مقفول"

func _on_start() -> void:
	Session.difficulty = _diff_opt.selected
	get_tree().change_scene_to_file("res://scenes/game.tscn")
