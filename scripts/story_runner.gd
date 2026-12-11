extends Node
## Story runner: one scene, data-driven beats, event triggers, spoken lines.
## Built on the six models' answer: no visible timer, the world advances the story.

const VO_DIR := "res://assets/vo/"
const Places := preload("res://scripts/places.gd")

# The quick-time beat. One window for the whole sequence, taught earlier at no
# cost, a miss that stumbles instead of restarting. Numbers from the six-model
# round: 2.6 s for the three keys, 0.5 s of wind-up in the world before it.
const QTE_KEYS := [KEY_W, KEY_R, KEY_S]
const QTE_LETTERS := ["W", "R", "S"]
const QTE_WINDUP := 0.5
const QTE_WINDOW := 2.6
const QTE_TEACH_WINDOW := 4.0

var game: Node3D
var story: Dictionary = {}
var beats: Array = []
var beat_i: int = 0

var voice: AudioStreamPlayer
var ui: CanvasLayer
var choice_box: VBoxContainer
var _choice_holder: CenterContainer = null
var fade: ColorRect

var companion: Node3D
var _took: int = 0
var _choice_made: String = ""
var _line_index: int = 0
var _playing := false
var _auto := false
var _auto_target: Vector3 = Vector3.ZERO
var _auto_choice: int = 0
var _record := false
var _hold := 1.2
var _auto_t0: float = 0.0
var _auto_pick: float = -1.0
var mission_label: Label
var inspect_prompt: Label
var sub_label: Label
var _speaker_heads: Array = []
var _qte_row: HBoxContainer
var _qte_letters: Array = []
var _pour: Node3D = null
var _heads: Array = []
var _prologue_skip := false
var _skip_btn: Button = null
var _film: VideoStreamPlayer = null
var _pic_mode := false
var _blur_mat: ShaderMaterial = null
var _pic_rect: TextureRect = null
var _pic_in: TextureRect = null
var _pic_gen := 0
var _air_by_beat: Dictionary = {}
var _missing_said: Dictionary = {}
var _tapped := false
var _line_advance := false
var _pic_tween: Tween = null
var _file_to_pic: Dictionary = {}
var _settings_btn: Button = null
var _settings_panel: PanelContainer = null


func _ready() -> void:
	voice = AudioStreamPlayer.new()
	voice.volume_db = -3.0
	add_child(voice)
	for a in OS.get_cmdline_user_args():
		if a == "--auto":
			_auto = true
		if a == "--auto2":
			_auto = true
			_auto_choice = 1
		if a.begins_with("--hold="):
			_hold = float(a.split("=")[1])
		if a == "--record":
			# a demo run: no prologue, and every choice stands long enough to be
			# read on screen before the run picks the first option by itself
			_auto = true
			_record = true
	# a measurement run can be sped up: timers scale, the reported seconds are
	# wall clock, so the real length is the printed number times the factor
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fast="):
			Engine.time_scale = float(a.split("=")[1])
	_auto_t0 = Time.get_ticks_msec() / 1000.0
	_build_ui()
	# the browser build has no command line: it opens on the pictures, because
	# that is the build that goes to a phone
	if "--pictures" in OS.get_cmdline_user_args() or OS.has_feature("web"):
		_pic_mode = true
		_build_picture_layer()
	if "--nopics" in OS.get_cmdline_user_args():
		# a measurement run: the story without the picture layer, so the cost of
		# the pictures can be separated from the cost of the story
		_pic_mode = false
	_mark("ready pic=%s" % str(_pic_mode))
	_load_story()
	if _pic_mode:
		_build_picture_map()
	_spawn_companion()
	if "--choicetest" in OS.get_cmdline_user_args():
		# a still of a real choice sitting on its picture
		var first: Dictionary = (story["beats"][0] if story is Dictionary else {})
		fade.color = Color(0, 0, 0, 0)
		_set_picture_for("03_open_c1.wav")
		_ask(first.get("choice", []))
		return
	if "--subtest" in OS.get_cmdline_user_args():
		# a known string with a number in it: if the run is reversed, the digits
		# land on the wrong side of the name and the still shows it
		_show_line("salma", "سلمى ١٢٣ بتقول: النور رجع الساعة ٩.")
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo="):
			# a still of one spoken line exactly as the game shows it: the real
			# text from the script, the speaker's name, the heads off
			_demo_line(a.split("=")[1])
			return
	if "--freeze" in OS.get_cmdline_user_args():
		# a stills run: the world stands in its story state and the beats wait,
		# so the camera can be put anywhere without a line firing under it
		fade.color = Color(0, 0, 0, 0)
		return
	if "--qte-demo" in OS.get_cmdline_user_args():
		# a still of the prompt for review: letters in, two of three pressed
		fade.color = Color(0, 0, 0, 0)
		_qte_row.visible = true
		for i in _qte_letters.size():
			var lit: bool = i < 2
			(_qte_letters[i] as Label).modulate = Color(1.0, 0.92, 0.70, 1.0) if lit else Color(1.0, 0.80, 0.50, 0.62)
		return
	_run()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)
	# skip control for the prologue: visible from the first frame, no reading needed
	_skip_btn = Button.new()
	_skip_btn.text = "تخطي  ✕"
	_skip_btn.visible = false
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_skip_btn.offset_left = 18.0
	_skip_btn.offset_top = 16.0
	_skip_btn.offset_right = 168.0
	_skip_btn.offset_bottom = 62.0
	_style_top_button(_skip_btn)
	_skip_btn.pressed.connect(func() -> void:
		_prologue_skip = true
		voice.stop()
		if _film:
			_film.stop())
	ui.add_child(_skip_btn)

	# settings: the way out, always reachable
	# the two ways out, labelled and in the corner he will look at: a glyph in a
	# corner is not a control he can find when the game is new to him
	_settings_btn = Button.new()
	_settings_btn.text = "إعدادات"
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings_btn.offset_left = -196.0
	_settings_btn.offset_top = 16.0
	_settings_btn.offset_right = -18.0
	_settings_btn.offset_bottom = 62.0
	_style_top_button(_settings_btn)
	_settings_btn.pressed.connect(_toggle_settings)
	ui.add_child(_settings_btn)

	var quit_top := Button.new()
	quit_top.text = "خروج"
	quit_top.focus_mode = Control.FOCUS_NONE
	quit_top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quit_top.offset_left = -110.0
	quit_top.offset_top = 16.0
	quit_top.offset_right = -18.0
	quit_top.offset_bottom = 62.0
	_style_top_button(quit_top)
	quit_top.pressed.connect(func() -> void: get_tree().quit())
	ui.add_child(quit_top)

	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -190.0
	_settings_panel.offset_right = 190.0
	_settings_panel.offset_top = -120.0
	_settings_panel.offset_bottom = 120.0
	ui.add_child(_settings_panel)
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 14)
	_settings_panel.add_child(sbox)
	var slabel := Label.new()
	slabel.text = "الصوت"
	sbox.add_child(slabel)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 0.85
	slider.custom_minimum_size = Vector2(300, 0)
	slider.value_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001))))
	sbox.add_child(slider)
	var resume := Button.new()
	resume.text = "رجوع"
	resume.pressed.connect(_toggle_settings)
	sbox.add_child(resume)
	var quit_btn := Button.new()
	quit_btn.text = "خروج من اللعبة"
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	sbox.add_child(quit_btn)

	var holder := CenterContainer.new()
	# the bottom third only: the top two thirds of a picture are the face, and the
	# text must never stand on it
	holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -300.0
	holder.offset_bottom = -26.0
	ui.add_child(holder)
	_choice_holder = holder

	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 10)
	choice_box.alignment = BoxContainer.ALIGNMENT_END
	holder.add_child(choice_box)
	choice_box.visible = false

	# quick-time prompt: three letters on one line, dim warm, no panel behind them
	_qte_row = HBoxContainer.new()
	_qte_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_qte_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_qte_row.add_theme_constant_override("separation", 22)
	_qte_row.offset_left = -200.0
	_qte_row.offset_right = 200.0
	_qte_row.offset_top = -190.0
	_qte_row.offset_bottom = -130.0
	_qte_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_qte_row)
	for i in QTE_LETTERS.size():
		var l := Label.new()
		l.text = QTE_LETTERS[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(46, 0)
		l.add_theme_font_size_override("font_size", 46)
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.85))
		l.add_theme_constant_override("outline_size", 8)
		l.modulate = Color(1.0, 0.80, 0.50, 0.0)
		_qte_row.add_child(l)
		_qte_letters.append(l)
	_qte_row.visible = false


	# the one line of printed text in the game: what to do next, Arabic, small,
	# top right, warm and quiet so it never competes with the scene
	mission_label = Label.new()
	mission_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mission_label.offset_left = -430.0
	mission_label.offset_right = -28.0
	mission_label.offset_top = 26.0
	mission_label.offset_bottom = 62.0
	mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mission_label.text_direction = Control.TEXT_DIRECTION_AUTO
	mission_label.add_theme_font_size_override("font_size", 19)
	mission_label.add_theme_color_override("font_color", Color(0.93, 0.86, 0.72, 0.72))
	mission_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.8))
	mission_label.add_theme_constant_override("outline_size", 6)
	mission_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_label.text = ""
	ui.add_child(mission_label)

	# one letter when something is close enough to look at: no frame, no
	# instructions, just the key he already uses to pick things up
	inspect_prompt = Label.new()
	inspect_prompt.set_anchors_preset(Control.PRESET_CENTER)
	inspect_prompt.offset_left = -20.0
	inspect_prompt.offset_right = 20.0
	inspect_prompt.offset_top = 40.0
	inspect_prompt.offset_bottom = 90.0
	inspect_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inspect_prompt.add_theme_font_size_override("font_size", 30)
	inspect_prompt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.70, 0.85))
	inspect_prompt.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	inspect_prompt.add_theme_constant_override("outline_size", 7)
	inspect_prompt.text = "E"
	inspect_prompt.visible = false
	ui.add_child(inspect_prompt)


	# The spoken line, at the bottom centre: one line at a time, Arabic right to
	# left, the speaker named in the line itself, and the words taken from the
	# same script entry that chose the wav so they match it word for word.
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0, 0, 0, 0.78))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 128
	var scrim := TextureRect.new()
	scrim.texture = gt
	scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_top = -170.0
	scrim.offset_bottom = 0.0
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(scrim)

	sub_label = Label.new()
	sub_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sub_label.offset_left = 90.0
	sub_label.offset_right = -90.0
	sub_label.offset_top = -132.0
	sub_label.offset_bottom = -76.0
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_label.text_direction = Control.TEXT_DIRECTION_AUTO
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_label.add_theme_font_override("font", load("res://assets/fonts/Cairo.ttf"))
	sub_label.add_theme_font_size_override("font_size", 27)
	sub_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 0.96))
	sub_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.92))
	sub_label.add_theme_constant_override("outline_size", 9)
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_label.text = ""
	ui.add_child(sub_label)


func _mark(m: String) -> void:
	push_warning("TMARK %s %d" % [m, Time.get_ticks_msec()])


func _demo_line(fname: String) -> void:
	_set_picture_for(fname)
	fade.color = Color(0, 0, 0, 0)
	for b in beats:
		for l in b.get("lines", []):
			if str(l.get("file", "")) == fname:
				_show_line(str(l.get("who", "")), str(l.get("text", "")))
				_set_heads(false)
				return
		for key in ["choice", "choice2"]:
			for c in b.get(key, []):
				var ln: Dictionary = c.get("line", {})
				if str(ln.get("file", "")) == fname:
					_show_line(str(ln.get("who", "")), str(ln.get("text", "")))
					_set_heads(false)
					return
	push_warning("demo line not in the script: " + fname)


func _load_story() -> void:
	var path := "res://assets/vo/story_%s.json" % Session.story_id
	if not FileAccess.file_exists(path):
		push_warning("story file missing: " + path)
		return
	var f := FileAccess.open(path, FileAccess.READ)
	story = JSON.parse_string(f.get_as_text())
	f.close()
	beats = story.get("beats", [])


func _spawn_companion() -> void:
	if game == null or game.humans.is_empty():
		return
	companion = Node3D.new()
	companion.name = "Younes"
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.20, 0.21, 0.18)
	coat.roughness = 0.92
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.48, 0.37)
	skin.roughness = 0.80
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.14, 0.14, 0.15)
	dark.roughness = 0.6
	dark.metallic = 0.5
	for side: float in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.075
		lc.bottom_radius = 0.07
		lc.height = 0.84
		leg.mesh = lc
		leg.material_override = coat
		leg.position = Vector3(0.10 * side, 0.42, 0.0)
		companion.add_child(leg)
	var body := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.235
	bc.bottom_radius = 0.27
	bc.height = 0.76
	body.mesh = bc
	body.material_override = coat
	body.position = Vector3(0.0, 1.13, 0.0)
	companion.add_child(body)
	for side: float in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var ac := CylinderMesh.new()
		ac.top_radius = 0.058
		ac.bottom_radius = 0.052
		ac.height = 0.60
		arm.mesh = ac
		arm.material_override = coat
		arm.position = Vector3(0.275 * side, 1.10, 0.0)
		arm.rotation_degrees = Vector3(0.0, 0.0, 5.0 * side)
		companion.add_child(arm)
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.115
	hs.height = 0.26
	head.mesh = hs
	head.material_override = skin
	head.position = Vector3(0.0, 1.655, 0.0)
	head.name = "head"
	companion.add_child(head)
	# The two bottles of the evidence beat: the can he pours into, the small
	# bottle he tips, and the thread of fuel between them. All three are hidden
	# until the beat that shows them, so nothing is on him before it happens.
	_pour = Node3D.new()
	_pour.name = "pour"
	_pour.position = Vector3(0.34, 0.0, -0.30)
	companion.add_child(_pour)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.74, 0.10, 0.06)
	red.roughness = 0.35
	var can := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.30, 0.42, 0.20)
	can.mesh = cb
	can.material_override = red
	can.position = Vector3(0.0, 0.98, 0.0)
	can.rotation_degrees = Vector3(0.0, 0.0, -8.0)
	_pour.add_child(can)
	var can_label := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.22, 0.16, 0.012)
	can_label.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.96, 0.94, 0.88)
	lm.emission_enabled = true
	lm.emission = Color(0.96, 0.94, 0.88)
	lm.emission_energy_multiplier = 0.35
	can_label.material_override = lm
	can_label.position = Vector3(0.0, 1.00, -0.108)
	can_label.rotation_degrees = Vector3(0.0, 0.0, -8.0)
	_pour.add_child(can_label)
	var small := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.045
	sc.bottom_radius = 0.055
	sc.height = 0.19
	small.mesh = sc
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.62, 0.24)
	glass.roughness = 0.25
	glass.metallic = 0.1
	small.material_override = glass
	small.position = Vector3(-0.02, 1.30, 0.02)
	small.rotation_degrees = Vector3(0.0, 0.0, 118.0)
	_pour.add_child(small)
	var stream := MeshInstance3D.new()
	var st := CylinderMesh.new()
	st.top_radius = 0.011
	st.bottom_radius = 0.011
	st.height = 0.24
	stream.mesh = st
	var fuel := StandardMaterial3D.new()
	fuel.albedo_color = Color(1.0, 0.78, 0.34)
	fuel.emission_enabled = true
	fuel.emission = Color(1.0, 0.74, 0.28)
	fuel.emission_energy_multiplier = 1.6
	stream.material_override = fuel
	stream.position = Vector3(-0.15, 1.19, 0.02)
	stream.rotation_degrees = Vector3(0.0, 0.0, 16.0)
	_pour.add_child(stream)
	_pour.visible = false
	companion.position = game.humans[0].global_position + Vector3(1.4, 0.0, 0.6)
	companion.position.y = 0.0
	game.add_child(companion)


func _opening_picture() -> void:
	# the game opens on a picture, never on the 3D world: the prologue plays over
	# the first frame of the story, and the film, when it is there, plays over it
	if not _pic_mode:
		return
	for ln in (story.get("prologue", []) if story is Dictionary else []):
		var f := str(ln.get("file", ""))
		if _file_to_pic.has(f):
			_set_picture_for(f)
			return
	for b in beats:
		for l in b.get("lines", []):
			var f2 := str(l.get("file", ""))
			if _file_to_pic.has(f2):
				_set_picture_for(f2)
				return


## The overlay has to read on a phone as well as on this screen: every fixed
## pixel size below is multiplied by this, from the height of the window.
func _ui_scale() -> float:
	return clampf(_vp_size().y / 600.0, 0.62, 1.5)


## The size of the window, from the viewport this node is in. Guarded: the
## runner asks for this before it is inside the tree in some runs.
func _vp_size() -> Vector2:
	if is_inside_tree() and get_viewport() != null:
		return get_viewport().get_visible_rect().size
	return Vector2(960, 600)


## Put the subtitle band and the choice column where they belong for the current
## window, so a narrow screen keeps the words inside the frame.
func _layout_ui() -> void:
	var vp := _vp_size()
	var s := _ui_scale()
	if sub_label:
		var side := maxf(vp.x * 0.07, 18.0)
		var fs := int(clampf(27.0 * s, 17.0, 40.0))
		sub_label.add_theme_font_size_override("font_size", fs)
		sub_label.offset_left = side
		sub_label.offset_right = -side
		sub_label.offset_bottom = -maxf(vp.y * 0.055, 14.0)
		sub_label.offset_top = sub_label.offset_bottom - float(fs) * 3.0
	if _choice_holder:
		_choice_holder.offset_top = -minf(maxf(vp.y * 0.5, 190.0), 320.0)
		_choice_holder.offset_bottom = -maxf(vp.y * 0.04, 10.0)


func _title_card() -> void:
	# the art opens on a near-black night shot: two seconds of the title tells a
	# player the game loaded, and makes the darkness read as deliberate
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(holder)
	# the card sits on the opening picture, not on a void: a dark scrim keeps the
	# words legible and the picture still reads behind them
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.01, 0.01, 0.015, 0.45)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(scrim)
	var title := Label.new()
	title.text = "آخر نور"
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text_direction = Control.TEXT_DIRECTION_AUTO
	title.add_theme_font_override("font", load("res://assets/fonts/Cairo.ttf"))
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Color(0.97, 0.93, 0.85, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	title.add_theme_constant_override("outline_size", 8)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(title)
	var prompt: Label = null
	var hand: Control = null
	if OS.has_feature("web") and not _auto:
		prompt = Label.new()
		prompt.text = "المس الشاشة للبدء"
		prompt.set_anchors_preset(Control.PRESET_FULL_RECT)
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt.text_direction = Control.TEXT_DIRECTION_AUTO
		prompt.add_theme_font_override("font", load("res://assets/fonts/Cairo.ttf"))
		prompt.add_theme_font_size_override("font_size", int(26 * _ui_scale()))
		prompt.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78, 0.86))
		prompt.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
		prompt.add_theme_constant_override("outline_size", 6)
		prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prompt.offset_top = int(150 * _ui_scale())
		holder.add_child(prompt)
		hand = Control.new()
		hand.set_anchors_preset(Control.PRESET_FULL_RECT)
		hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hand.draw.connect(func() -> void:
			var sc := _ui_scale()
			var cx := hand.size.x * 0.5
			var cy := hand.size.y * 0.5 + 132.0 * sc
			var w := 13.0 * sc
			hand.draw_colored_polygon(
				PackedVector2Array([Vector2(cx - w, cy), Vector2(cx + w, cy), Vector2(cx, cy + w * 1.5)]),
				Color(0.95, 0.9, 0.8, 0.8)))
		holder.add_child(hand)
	# timers, not a tween: a tween bound to a node that is not yet in the tree
	# never runs, and the card then stands on screen for ever
	_mark("title shown")
	if prompt != null:
		# wait for the touch, but never hold the game hostage: after a minute the
		# story starts anyway, silent but moving
		var wt := Time.get_ticks_msec()
		while not _tapped and (Time.get_ticks_msec() - wt) < 60000:
			await get_tree().process_frame
		_mark("gate: tapped=%s after %d ms" % [str(_tapped), Time.get_ticks_msec() - wt])
		prompt.queue_free()
		if hand: hand.queue_free()
	# counted in seconds of real time, not in frames: a fade built out of a chain
	# of timers needs one frame per step, so on a slow machine a two second fade
	# takes minutes. The clock here is Time, not the frame count.
	var t0 := Time.get_ticks_msec()
	var hold_ms := 1300
	var fade_ms := 700
	while true:
		var e := Time.get_ticks_msec() - t0
		if e >= hold_ms + fade_ms:
			break
		holder.modulate.a = 1.0 if e < hold_ms else 1.0 - float(e - hold_ms) / float(fade_ms)
		await get_tree().process_frame
	holder.queue_free()
	_mark("title cleared")


func _run() -> void:
	# the picture is up before the card, so the card fades out onto the story
	# instead of cutting from black
	_opening_picture()
	# a measurement run can show the card again later, once the picture is really
	# on the glass, so the card-over-picture look can be photographed here
	if "--cardtest" in OS.get_cmdline_user_args():
		await get_tree().create_timer(55.0).timeout
	await _title_card()
	await get_tree().create_timer(0.3).timeout
	_fade_from_black(0.6)
	_mark("entering prologue")
	if not _record:
		await _play_prologue()
	_mark("prologue done")
	for i in beats.size():
		beat_i = i
		var beat: Dictionary = beats[i]
		if _auto:
			print("BEAT ", i, " id=", beat.get("id", ""), " trigger=", beat.get("trigger", ""),
				" pickups=", (game.pickups.size() if game else -1),
				" took=", _took, " t=", snapped(Time.get_ticks_msec() / 1000.0 - _auto_t0, 0.1))
		if not await _wait_trigger(str(beat.get("trigger", ""))):
			# a beat whose condition was not met is skipped, not fatal: the other
			# ending beat is the one this path takes
			continue
		_set_mission(str(beat.get("objective", "")))
		# the beat opens on the place, not on a face: the wide holds for a breath
		# and then dissolves into the first line's frame
		for airp in _air_by_beat.get(i, []):
			_mark("air " + str(airp).get_file())
			_show_picture_path(str(airp), 0.8)
			await get_tree().create_timer(1.6).timeout
		_beat_actions(beat)
		for line in beat.get("lines", []):
			await _say(line)
		if beat.get("qte_teach", false):
			# the companion does the motion once, where failing costs nothing
			await _qte(true)
		if beat.get("qte", false):
			var ok := await _qte(false)
			print("  qte result=", ok, " beat=", beat.get("id", ""))
			if not ok and beat.has("qte_miss"):
				await _say(beat["qte_miss"])
		if beat.has("choice"):
			var picked: Dictionary = await _ask(beat["choice"])
			await _say(picked)
			for line in beat.get("after_choice", []):
				await _say(line)
		if beat.has("choice2"):
			var picked2: Dictionary = await _ask(beat["choice2"])
			await _say(picked2)
			for line in beat.get("after_choice2", []):
				await _say(line)
		if beat.get("final", false):
			await _finish()
			return


## What a beat does to the world when it starts. The story is not only words:
## the gate shuts, the fuel comes out of the lantern, the bottle comes out of
## his bag, and the lantern goes down as the night ends.
func _beat_actions(beat: Dictionary) -> void:
	for a in beat.get("do", []):
		match str(a):
			"pour_on":
				if _pour:
					_pour.visible = true
			"pour_off":
				if _pour:
					_pour.visible = false
			"close_gate":
				_close_gate()
			"lantern_low":
				_lantern(1.9, 10.0)
			"lantern_lower":
				_lantern(1.2, 7.5)


func _close_gate() -> void:
	if game == null or game.exit_gate == null:
		return
	var hinge: Node3D = game.exit_gate.get_node_or_null("hinge")
	if hinge == null:
		return
	var tw := create_tween()
	tw.tween_property(hinge, "rotation:y", 0.0, 1.8).set_trans(Tween.TRANS_SINE)


func _lantern(energy: float, reach: float) -> void:
	if game == null or game.humans.is_empty():
		return
	var l = game.humans[0].lantern_light
	if l == null:
		return
	var tw := create_tween()
	tw.tween_property(l, "light_energy", energy, 2.4)
	tw.parallel().tween_property(l, "omni_range", reach, 2.4)


func _wait_trigger(kind: String) -> bool:
	# In picture mode the world behind the frame is never seen, so a beat that
	# waits for the player to walk somewhere or inspect something can never be
	# satisfied: the story would stand still for ever. The picture carries that
	# beat instead, and the only things the player does are the choices and the
	# two letter prompts.
	if _pic_mode:
		return true
	match kind:
		"start":
			return true
		"immediate":
			# this beat follows straight on from the one before it
			return true
		"two_fuel_canisters_collected":
			var _dbg := 0
			while _took < 2:
				_dbg += 1
				if _auto and _dbg % 120 == 0:
					print("  gather took=", _took, " pickups=", game.pickups.size() if game else -1,
						" p=", (game.humans[0].global_position if game and not game.humans.is_empty() else Vector3.ZERO),
						" target=", _auto_target)
				if _auto and game and not game.pickups.is_empty():
					for box in game.pickups:
						if not box.get_meta("taken", false):
							_auto_target = box.global_position
							break
				await get_tree().process_frame
			return true
		"companion_outside_light_ring":
			_send_companion_out()
			while true:
				if companion and game:
					var d := companion.global_position.distance_to(game.gen.global_position)
					if d > game.light_radius() + 1.0:
						break
				await get_tree().process_frame
			return true
		"player_enters_scent_zone":
			_auto_target = Places.SCENT
			while true:
				if game and not game.humans.is_empty():
					var p: Vector3 = game.humans[0].global_position
					if p.distance_to(Places.SCENT) < 3.0:
						break
				await get_tree().process_frame
			return true
		"player_reaches_exit":
			if game and game.exit_gate:
				_auto_target = game.exit_gate.global_position
			while true:
				if game and not game.humans.is_empty() and game.exit_gate:
					if game.humans[0].global_position.distance_to(game.exit_gate.global_position) < 3.5:
						break
				await get_tree().process_frame
			return true
		"player_walks_toward_store":
			# the walk down the yard towards where the fuel is kept: the talk
			# happens on the way, so the beat ends when he is near the spot
			var spot := Places.FUEL
			_auto_target = spot
			return await _wait_zone(spot, 4.5)
		"player_reaches_fuel_spot":
			return await _wait_zone(_fuel_spot(), 2.2)
		"inspect_fuel_spot":
			return await _wait_inspect(_fuel_spot(), 2.6)
		"inspect_scent":
			return await _wait_inspect(Places.SCENT, 2.8)
		"player_reaches_station":
			_auto_target = Places.STATION
			return await _wait_zone(Places.STATION, 3.5)
		"inspect_ticket":
			return await _wait_inspect(Places.TICKET, 2.6)
		"player_reaches_underpass":
			_auto_target = Places.UNDERPASS
			return await _wait_zone(Places.UNDERPASS, 3.5)
		"player_reaches_carriage":
			_auto_target = Places.CARRIAGE
			return await _wait_zone(Places.CARRIAGE, 3.0)
		"inspect_sleeve":
			return await _wait_inspect(Places.CARRIAGE, 2.4)
		"player_reaches_shop":
			_auto_target = Places.SHOP
			return await _wait_zone(Places.SHOP, 3.0)
		"inspect_receipt":
			return await _wait_inspect(Places.SHOP, 2.4)
		"player_reaches_forest":
			_auto_target = Places.FOREST
			return await _wait_zone(Places.FOREST, 3.5)
		"player_near_gate":
			# far enough out that the gate shutting is seen, not walked into
			var gn := Vector3(0, 0, 0)
			if game and game.exit_gate:
				gn = game.exit_gate.global_position
			_auto_target = gn + Vector3(0, 0, -6.0)
			return await _wait_zone(gn + Vector3(0, 0, -1.0), 13.0)
		"inspect_receipt":
			return await _wait_inspect_node("receipt", 2.6)
		"player_reaches_gate":
			var g := Vector3(0, 0, 0)
			if game and game.exit_gate:
				g = game.exit_gate.global_position
			_auto_target = g
			return await _wait_zone(g, 6.0)
		"chose_give":
			return _choice_made == "give"
		"chose_refuse":
			return _choice_made == "refuse"
	return true


func _wait_inspect(spot: Vector3, radius: float) -> bool:
	_auto_target = spot
	var near := false
	while true:
		near = false
		if game and not game.humans.is_empty():
			near = game.humans[0].global_position.distance_to(spot) < radius
		if inspect_prompt:
			inspect_prompt.visible = near
		if near:
			if _auto:
				await get_tree().create_timer(0.35).timeout
				if inspect_prompt:
					inspect_prompt.visible = false
				return true
			if Input.is_key_pressed(KEY_E):
				while Input.is_key_pressed(KEY_E):
					await get_tree().process_frame
				if inspect_prompt:
					inspect_prompt.visible = false
				return true
		await get_tree().process_frame
	return true


func _wait_inspect_node(node_name: String, radius: float) -> bool:
	var n: Node3D = null
	if game:
		n = game.get_node_or_null(node_name) as Node3D
	if n == null:
		push_warning("story prop missing: " + node_name)
		if _auto:
			print("  PROP MISSING ", node_name)
		return true
	return await _wait_inspect(n.global_position, radius)


func _fuel_spot() -> Vector3:
	if game and not game.pickups.is_empty():
		var p: Vector3 = Vector3.ZERO
		var n := 0
		for box in game.pickups:
			p += box.global_position
			n += 1
		if n > 0:
			return p / float(n)
	return Vector3(-2.5, 0, 8.5)


func _wait_zone(spot: Vector3, radius: float) -> bool:
	while true:
		if game and not game.humans.is_empty():
			if game.humans[0].global_position.distance_to(spot) < radius:
				return true
		await get_tree().process_frame
	return true


func _set_mission(text: String) -> void:
	if mission_label == null:
		return
	mission_label.text = text
	if _auto:
		print("  mission ", text)


func _build_picture_layer() -> void:
	# The story as pictures: one full-screen frame per beat, the voices and the
	# subtitles exactly as they are in 3D, and a slow push so the frame breathes.
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	_pic_rect = TextureRect.new()
	_pic_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_pic_rect)
	_pic_rect.resized.connect(func() -> void:
		_pic_rect.pivot_offset = _pic_rect.size * 0.5)
	# the incoming frame fades in on top of the one that is leaving, so a change
	# of picture is a dissolve and never a cut
	_pic_in = TextureRect.new()
	_pic_in.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic_in.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic_in.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic_in.modulate.a = 0.0
	layer.add_child(_pic_in)
	_pic_in.resized.connect(func() -> void:
		_pic_in.pivot_offset = _pic_in.size * 0.5)
	# the world behind the frame is never seen in picture mode, so it does not need
	# to be drawn at all: on a machine without a GPU that is the whole frame rate
	if is_inside_tree() and get_viewport() != null:
		var vp := get_viewport()
		if "disable_3d" in vp:
			vp.set("disable_3d", true)


func _build_picture_map() -> void:
	# The real frames, keyed by line id, generated from the set's story_order.txt.
	# The frames are JPEGs and keep their .jpg names: a renamed file fails a loader
	# that trusts the extension.
	_file_to_pic.clear()
	var map: Dictionary = preload("res://scripts/picture_map.gd").MAP
	for lid in map.keys():
		var f: String = str(map[lid])
		if ResourceLoader.exists("res://assets/pictures/" + f):
			_file_to_pic[str(lid) + ".wav"] = "res://assets/pictures/" + f
	_air_by_beat.clear()
	var allmap: Dictionary = preload("res://scripts/picture_map.gd").MAP
	for k in allmap.keys():
		var ks := str(k)
		if not ks.begins_with("b") or not ("_air_" in ks):
			continue
		var airp := "res://assets/pictures/" + str(allmap[k])
		if not ResourceLoader.exists(airp):
			continue
		var bnum := int(ks.substr(1, 2)) - 1
		if bnum < 0:
			continue
		if not _air_by_beat.has(bnum):
			_air_by_beat[bnum] = []
		_air_by_beat[bnum].append(airp)
	if story is Dictionary:
		var beats: Array = story.get("beats", [])
		for i in beats.size():
			var b: Dictionary = beats[i]
			var files: Array = []
			for l in b.get("lines", []):
				files.append(str(l.get("file", "")))
			for o in b.get("choice", []):
				files.append(str(o.get("line", {}).get("file", "")))
			for o in b.get("options", []):
				files.append(str(o.get("line", {}).get("file", "")))
				for r in o.get("replies", []):
					files.append(str(r.get("file", "")))
			for f2 in files:
				if f2 != "" and not _file_to_pic.has(f2):
					# no frame built yet for this beat: hold the last one rather
					# than showing a hole
					_file_to_pic[f2] = ""


func _set_picture_for(fname: String, fade := 0.7) -> void:
	if not _pic_mode or _pic_rect == null:
		return
	var path: String = str(_file_to_pic.get(fname, ""))
	if path == "" or not ResourceLoader.exists(path):
		# the frames stop at beat 8: keep the last picture up and let the line play
		if not _missing_said.has(fname):
			_missing_said[fname] = true
			push_warning("no frame for %s: holding the last picture" % fname)
		return
	_show_picture_path(path, fade)


## The one place a picture goes up: the new frame fades in over the old one. The
## fade is counted by the clock, so a slow machine gets a slow dissolve rather
## than a frozen one.
func _show_picture_path(path: String, fade := 0.7) -> void:
	if not _pic_mode or _pic_rect == null or _pic_in == null:
		return
	var tex: Texture2D = load(path)
	if tex == null or _pic_rect.texture == tex:
		return
	_pic_gen += 1
	var gen := _pic_gen
	# one push at a time: a tween left running on the back rect would fight the
	# new one for the same scale property
	if _pic_tween and _pic_tween.is_valid():
		_pic_tween.kill()
	_pic_in.texture = tex
	_pic_in.modulate.a = 0.0
	_pic_in.scale = Vector2.ONE
	_pic_in.pivot_offset = _pic_in.size * 0.5
	# a slow push in, restarted per picture, so no two frames sit dead still
	var push := create_tween()
	push.tween_property(_pic_in, "scale", Vector2(1.055, 1.055), 11.0)
	var t0 := Time.get_ticks_msec()
	var ms := int(maxf(fade, 0.0) * 1000.0)
	while ms > 0:
		var e := Time.get_ticks_msec() - t0
		if gen != _pic_gen or e >= ms:
			break
		_pic_in.modulate.a = float(e) / float(ms)
		await get_tree().process_frame
	if gen != _pic_gen:
		return
	_pic_in.modulate.a = 1.0
	# hand the frame to the front rect; both show the same picture at this
	# instant, so the hand-over cannot be seen
	_pic_rect.texture = tex
	_pic_rect.modulate.a = 1.0
	_pic_rect.scale = _pic_in.scale
	if _pic_tween and _pic_tween.is_valid():
		_pic_tween.kill()
	_pic_tween = push
	_pic_in.modulate.a = 0.0
	_pic_in.texture = null


func _say(line: Dictionary) -> void:
	_set_picture_for(str(line.get("file", "")))
	var who := str(line.get("who", ""))
	_show_line(who, str(line.get("text", "")))
	_set_heads(false)
	var stream := _load_line(str(line.get("file", "")))
	if stream:
		voice.stream = stream
		voice.play()
		var length: float = stream.get_length()
		if _auto:
			# A dummy audio device keeps reporting "playing" long past the line, so
			# the measured run paces on the file's own length instead of the clock.
			print("  line ", str(line.get("file", "")), " len=", snappedf(length, 0.01),
				" t=", snappedf(Time.get_ticks_msec() / 1000.0 - _auto_t0, 0.1))
			await get_tree().create_timer(maxf(length, 0.25)).timeout
		else:
			# Wait for the line, but never hang on a stream that stops reporting: a real
			# playthrough must not stall because the audio device is a dummy.
			var limit_ms := int(length * 1000.0) + 900
			var t0 := Time.get_ticks_msec()
			_line_advance = false
			while voice.playing and not _line_advance and (Time.get_ticks_msec() - t0) < limit_ms:
				await get_tree().process_frame
			if _line_advance:
				# he touched the picture: the line ends here, the next one starts
				voice.stop()
	else:
		# No recording: keep the pacing honest instead of skipping the beat.
		if _auto:
			print("  line MISSING ", str(line.get("file", "")))
		var secs := clampf(0.35 + str(line.get("text", "")).length() * 0.075, 1.2, 6.0)
		await get_tree().create_timer(secs).timeout
	_clear_line()
	_set_heads(true)


## A corner control has to read over a night picture: warm text on a dark plate,
## in the same face as the story.
func _style_top_button(b: Button) -> void:
	b.add_theme_font_override("font", load("res://assets/fonts/Cairo.ttf"))
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 0.96))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.02, 0.02, 0.03, 0.66)
	plate.set_corner_radius_all(9)
	plate.content_margin_left = 14
	plate.content_margin_right = 14
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, plate)


func _show_line(who: String, text: String) -> void:
	if sub_label == null:
		return
	var name := ""
	var verb := ""
	match who:
		"salma":
			name = "سلمى"
			verb = "بتقول"
		"younes":
			name = "يونس"
			verb = "بيقول"
	if name == "":
		sub_label.text = text
	else:
		sub_label.text = "%s %s: %s" % [name, verb, text]
	if _auto:
		print("  sub [", sub_label.text, "]")


func _clear_line() -> void:
	if sub_label:
		sub_label.text = ""


## The face is not rendered while anyone is talking, the body is: a moving mouth
## on a shape this simple reads as a fault. The heads come back when the line ends.
func _set_heads(shown: bool) -> void:
	if _heads.is_empty():
		if companion:
			var ch := companion.get_node_or_null("head")
			if ch:
				_heads.append(ch)
		if game:
			var stranger := game.get_node_or_null("stranger")
			if stranger:
				var sh := stranger.get_node_or_null("head")
				if sh:
					_heads.append(sh)
			if not game.humans.is_empty() and "head_visual" in game.humans[0] and game.humans[0].head_visual:
				_heads.append(game.humans[0].head_visual)
	for h in _heads:
		if is_instance_valid(h):
			h.visible = shown


func _qte(teach: bool = false) -> bool:
	# Three letters inside the lantern's light, a wind-up, then one window for the
	# whole sequence. Returns true when the player got all three in order.
	_qte_row.visible = true
	for i in _qte_letters.size():
		(_qte_letters[i] as Label).modulate = Color(1.0, 0.80, 0.50, 0.0)
	var t := create_tween()
	for i in _qte_letters.size():
		t.tween_property(_qte_letters[i], "modulate:a", 0.72, QTE_WINDUP)
	await t.finished

	if _auto:
		await get_tree().create_timer(1.0).timeout
		for i in _qte_letters.size():
			(_qte_letters[i] as Label).modulate = Color(1.0, 0.92, 0.70, 1.0)
		await get_tree().create_timer(0.25).timeout
		_qte_row.visible = false
		print("  qte auto-pass teach=", teach)
		return true

	var window: float = QTE_TEACH_WINDOW if teach else QTE_WINDOW
	var idx := 0
	var held := {KEY_W: false, KEY_R: false, KEY_S: false}
	var t0 := Time.get_ticks_msec()
	var result := false
	while true:
		for k in QTE_KEYS:
			var now := Input.is_physical_key_pressed(k)
			if now and not bool(held[k]):
				if k == int(QTE_KEYS[idx]):
					(_qte_letters[idx] as Label).modulate = Color(1.0, 0.92, 0.70, 1.0)
					idx += 1
					if idx >= QTE_KEYS.size():
						result = true
						break
				elif not teach:
					result = false
					break
			held[k] = now
		if result:
			break
		if (Time.get_ticks_msec() - t0) > int(window * 1000.0):
			result = false
			break
		await get_tree().process_frame
	await get_tree().create_timer(0.22).timeout
	_qte_row.visible = false
	return result


func _load_line(fname: String) -> AudioStream:
	if fname == "":
		return null
	var res_path := "res://assets/vo/" + Session.story_id + "/" + fname
	# In an exported build res:// lives inside the pack, so globalize_path points at a
	# file that does not exist on disk. Load the imported resource first; that is the
	# only path that works inside a PCK.
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is AudioStream:
			return res
	var path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(path):
		return AudioStreamWAV.load_from_file(path)
	return null


func _toggle_settings() -> void:
	if _settings_panel:
		_settings_panel.visible = not _settings_panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _settings_panel and _settings_panel.visible:
				_settings_panel.visible = false
			else:
				get_tree().quit()


func _play_prologue() -> void:
	var lines: Array = story.get("prologue", []) if story is Dictionary else []
	var film_path := "res://assets/video/prologue.ogv"
	# a stills/recording run can ask for the prologue on pictures alone
	var has_film := ResourceLoader.exists(film_path) and not ("--nofilm" in OS.get_cmdline_user_args())
	if lines.is_empty() and not has_film:
		return
	_prologue_skip = false
	if _skip_btn:
		_skip_btn.visible = true
	if has_film:
		# the opening film: its own bed of wind and lantern hiss, the narrator
		# mixed above it, both starting on the same frame
		_film = VideoStreamPlayer.new()
		_film.stream = load(film_path)
		_film.expand = true
		_film.volume_db = -5.0
		_film.set_anchors_preset(Control.PRESET_FULL_RECT)
		_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(_film)
		ui.move_child(_film, 1)
		voice.volume_db = 3.0
		_film.play()
		print("LLFILM start stream=", _film.stream, " playing=", _film.is_playing())
		# the texture takes a moment to come up on a weak machine: the voice waits
		# for the picture, never the other way round
		# wait for the first decoded frame, by the clock, never a fixed number of
		# frames: four frames on a slow box is forty seconds of nothing
		var wt0 := Time.get_ticks_msec()
		while _film.get_video_texture() == null and (Time.get_ticks_msec() - wt0) < 2000:
			await get_tree().process_frame
		print("LLFILM after4 playing=", _film.is_playing(), " tex=", _film.get_video_texture(), " len=", _film.get_stream_length())
	for ln in lines:
		if _prologue_skip:
			break
		var st := _load_line(str(ln.get("file", "")))
		# the prologue is written on the screen too: he cannot follow a voice and a
		# moving picture at the same time without the words under it
		_show_line(str(ln.get("who", "")), str(ln.get("text", "")))
		_mark("prologue line %s" % str(ln.get("file", "")))
		if st:
			voice.stream = st
			voice.play()
			var limit_ms := int(st.get_length() * 1000.0) + 500
			var t0 := Time.get_ticks_msec()
			_line_advance = false
			while voice.playing and not _prologue_skip and not _line_advance \
					and (Time.get_ticks_msec() - t0) < limit_ms:
				await get_tree().process_frame
			if _line_advance:
				voice.stop()
		else:
			await get_tree().create_timer(2.0).timeout
		if _prologue_skip:
			break
		await get_tree().create_timer(0.45).timeout
	_clear_line()
	voice.stop()
	voice.volume_db = 0.0
	if has_film and not _prologue_skip and _film and _film.is_playing():
		var fcap := Time.get_ticks_msec() + int((_film.get_stream_length() + 5.0) * 1000.0)
		while _film.is_playing() and Time.get_ticks_msec() < fcap:
			await get_tree().process_frame
	if _film:
		_film.stop()
		_film.queue_free()
		_film = null
	if _skip_btn:
		_skip_btn.visible = false


func _blur_material() -> ShaderMaterial:
	if _blur_mat != null:
		return _blur_mat
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float blur_px = 2.2;
uniform float darken = 0.18;
void fragment() {
	vec2 t = SCREEN_PIXEL_SIZE * blur_px;
	vec4 c = texture(screen_texture, SCREEN_UV) * 0.28;
	c += texture(screen_texture, SCREEN_UV + vec2(t.x, 0.0)) * 0.09;
	c += texture(screen_texture, SCREEN_UV + vec2(-t.x, 0.0)) * 0.09;
	c += texture(screen_texture, SCREEN_UV + vec2(0.0, t.y)) * 0.09;
	c += texture(screen_texture, SCREEN_UV + vec2(0.0, -t.y)) * 0.09;
	c += texture(screen_texture, SCREEN_UV + t) * 0.09;
	c += texture(screen_texture, SCREEN_UV - t) * 0.09;
	c += texture(screen_texture, SCREEN_UV + vec2(t.x, -t.y)) * 0.09;
	c += texture(screen_texture, SCREEN_UV + vec2(-t.x, t.y)) * 0.09;
	COLOR = vec4(c.rgb * (1.0 - darken), 1.0);
}
"""
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = sh
	return _blur_mat


func _ask(options: Array) -> Dictionary:
	choice_box.visible = true
	if _pic_mode and not options.is_empty():
		# the choice sits on its own frame: the player picks on that picture
		_set_picture_for(str(options[0].get("line", {}).get("file", "")))
	if _auto:
		_auto_pick = 5.0 if _record else _hold
	for c in choice_box.get_children():
		c.queue_free()
	var result: Dictionary = {}
	var picked := -1
	for i in options.size():
		# The option IS the line he says: no label, no hint of what follows.
		var vpw := _vp_size().x
		var s := _ui_scale()
		var b := UI.button(str(options[i].get("line", {}).get("text", "")), int(clampf(22.0 * s, 15.0, 30.0)), 0)
		# never wider than the window it has to fit in: a fixed width is a clipped
		# option on a phone
		b.custom_minimum_size = Vector2(minf(640.0 * s, vpw * 0.86), maxf(56.0 * s, 40.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.02, 0.02, 0.03, 0.72)
		plate.set_corner_radius_all(10)
		plate.content_margin_left = 18
		plate.content_margin_right = 18
		plate.content_margin_top = 10
		plate.content_margin_bottom = 10
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, plate)
		var idx := i
		b.pressed.connect(func() -> void: picked = idx)
		# a little blur under the plate, so the words do not sit on the wet
		# reflections at phone size; the plate still does the darkening
		var wrap := MarginContainer.new()
		var blur := ColorRect.new()
		blur.set_anchors_preset(Control.PRESET_FULL_RECT)
		blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blur.material = _blur_material()
		wrap.add_child(blur)
		wrap.add_child(b)
		choice_box.add_child(wrap)
	if _auto:
		# a measured run picks the first option on its own after a short beat; it
		# must not depend on the input path or on the player node existing
		await get_tree().create_timer(5.0 if _record else _hold).timeout
		picked = _auto_choice
	while picked < 0:
		await get_tree().process_frame
	for c in choice_box.get_children():
		c.queue_free()
	choice_box.visible = false

	# quick-time prompt: three letters on one line, dim warm, no panel behind them
	_qte_row = HBoxContainer.new()
	_qte_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_qte_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_qte_row.add_theme_constant_override("separation", 22)
	_qte_row.offset_left = -200.0
	_qte_row.offset_right = 200.0
	_qte_row.offset_top = -190.0
	_qte_row.offset_bottom = -130.0
	_qte_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_qte_row)
	for i in QTE_LETTERS.size():
		var l := Label.new()
		l.text = QTE_LETTERS[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(46, 0)
		l.add_theme_font_size_override("font_size", 46)
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.85))
		l.add_theme_constant_override("outline_size", 8)
		l.modulate = Color(1.0, 0.80, 0.50, 0.0)
		_qte_row.add_child(l)
		_qte_letters.append(l)
	_qte_row.visible = false
	result = options[picked]["line"]
	_choice_made = "give" if picked == 0 else "refuse"
	return result


func _finish() -> void:
	await get_tree().create_timer(2.6).timeout
	var t := create_tween()
	t.tween_property(fade, "color:a", 1.0, 2.0)
	await t.finished
	print("STORY DONE seconds=", snapped(Time.get_ticks_msec() / 1000.0 - _auto_t0, 0.1))
	await get_tree().create_timer(1.2).timeout
	get_tree().change_scene_to_file("res://scenes/stories.tscn")


func _fade_from_black(secs: float) -> void:
	var t := create_tween()
	t.tween_property(fade, "color:a", 0.0, secs)


func _send_companion_out() -> void:
	if companion == null or game == null:
		return
	var away: Vector3 = (companion.global_position - game.gen.global_position).normalized()
	companion.global_position = game.gen.global_position + away * (game.light_radius() + 2.5)


## The browser will not let a page make a sound until the page has been touched
## once, and the game starts talking on its own: everything the narrator says
## before that touch is dropped without a word of complaint. So the first thing
## the game does is ask for the touch.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton \
			or (event is InputEventKey and event.pressed):
		_tapped = true
		# a touch on the picture moves the story on by one line: the frame answers
		# him instead of sitting there until the voice runs out
		_line_advance = true


func _process(delta: float) -> void:
	if game == null:
		return
	# Count pickups the player has taken, so the gather beat ends on the world.
	_took = 0
	for box in game.pickups:
		if box.get_meta("taken", false):
			_took += 1
	if _auto and not game.humans.is_empty():
		var p: CharacterBody3D = game.humans[0]
		var flat := Vector3(_auto_target.x - p.global_position.x, 0.0, _auto_target.z - p.global_position.z)
		if flat.length() > 0.15:
			p.global_position += flat.normalized() * minf(4.4 * delta, flat.length())
		if _auto_pick > 0.0:
			_auto_pick -= delta
			if _auto_pick <= 0.0 and choice_box.visible and choice_box.get_child_count() > 0:
				var b: Button = choice_box.get_child(0)
				b.emit_signal("pressed")
				_auto_pick = -1.0
	# the man he is stands where he is: keep his facing with hers
	if companion and not game.humans.is_empty():
		companion.rotation.y = game.humans[0].rotation.y
	# Companion follows the player, but keeps to the light.
	if companion and not game.humans.is_empty():
		var target: Vector3 = game.humans[0].global_position + Vector3(-1.3, 0, 0.9)
		target.y = 0.0
		var here := companion.global_position
		here.y = 0.0
		companion.global_position = here.lerp(target, clampf(delta * 1.1, 0.0, 1.0))
