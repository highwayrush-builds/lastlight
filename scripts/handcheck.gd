extends Node3D

var cam: Camera3D
var inst: Node3D

func _ready() -> void:
	inst = load("res://assets/cand/Male_Casual.glb").instantiate()
	add_child(inst)
	inst.scale = Vector3(0.54, 0.54, 0.54)
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk:
		print("SKEL_SCALE ", sk.global_transform.basis.get_scale())
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = Vector3(0.0, 1.6, 8.0)
	cam.look_at(Vector3(0.0, 1.6, 0.0))
	var sun := DirectionalLight3D.new()
	sun.light_energy = 3.0
	sun.rotation_degrees = Vector3(-30.0, 55.0, 0.0)
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.11, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.56, 0.60)
	e.ambient_light_energy = 1.2
	env.environment = e
	add_child(env)
	var t := Timer.new()
	t.wait_time = 1.0
	t.one_shot = true
	add_child(t)
	t.timeout.connect(_far)
	t.start()

func _shot(suffix: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var base: String = a.split("=")[1]
			var img := get_viewport().get_texture().get_image()
			img.save_png(base.replace(".png", "_" + suffix + ".png"))
			print("SHOT ", suffix)

func _far() -> void:
	_shot("far")
	cam.position = Vector3(0.55, 1.45, 1.45)
	cam.look_at(Vector3(0.22, 1.15, 0.0))
	cam.fov = 35.0
	var t := Timer.new()
	t.wait_time = 0.6
	t.one_shot = true
	add_child(t)
	t.timeout.connect(func() -> void:
		_shot("near")
		get_tree().quit())
	t.start()
