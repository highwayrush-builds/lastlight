extends Node2D
## A small room for one question: does a picture change read as a dissolve, with
## no black between the frames? Same fade routine as the story runner, no 3D
## world, so it runs at a real frame rate on a machine without a GPU.

var a: TextureRect
var b: TextureRect
var gen := 0
var shots := [
	"res://assets/pictures/01_open_a__TWO.jpg",
	"res://assets/pictures/b02_air_wide__WIDE.jpg",
	"res://assets/pictures/25_walk_a__OTS-B.jpg",
]
var i := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 1)
	add_child(bg)
	a = _rect()
	b = _rect()
	_show(0)
	_cycle()


func _rect() -> TextureRect:
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(r)
	return r


func _cycle() -> void:
	while true:
		await get_tree().create_timer(2.0).timeout
		i = (i + 1) % shots.size()
		_show(i)


func _show(idx: int) -> void:
	var tex: Texture2D = load(str(shots[idx]))
	gen += 1
	var my := gen
	b.texture = tex
	b.modulate.a = 0.0
	var t0 := Time.get_ticks_msec()
	var ms := 800
	while true:
		var e := Time.get_ticks_msec() - t0
		if gen != my or e >= ms:
			break
		b.modulate.a = float(e) / float(ms)
		await get_tree().process_frame
	if gen != my:
		return
	b.modulate.a = 1.0
	a.texture = tex
	a.modulate.a = 1.0
	b.modulate.a = 0.0
	b.texture = null
	print("XFADE ", idx, " done at ", Time.get_ticks_msec())
