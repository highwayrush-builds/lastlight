extends Node3D
## Head close-ups for feature checks, neutral or lantern light.
## godot --path . scenes/headshot.tscn -- --only=Michelle_clean [--lantern]

const OUT := "/downloads/heads"
const Hair := preload("res://scripts/hair.gd")
var cam: Camera3D
var holder: Node3D
var env: Environment

func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.14, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1, 0.96, 0.92)
	key.light_energy = 2.2
	key.rotation_degrees = Vector3(-18, -28, 0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.86, 0.9, 1.0)
	fill.light_energy = 0.8
	fill.rotation_degrees = Vector3(-6, 62, 0)
	add_child(fill)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.02
	cam.far = 100.0
	add_child(cam)
	cam.current = true
	holder = Node3D.new()
	add_child(holder)
	_run()

func _shot() -> Image:
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _lantern_mode() -> void:
	env.background_color = Color(0.035, 0.038, 0.045)
	env.ambient_light_energy = 0.06
	for n in get_children():
		if n is DirectionalLight3D:
			(n as DirectionalLight3D).light_energy = 0.05
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.70, 0.36)
	lamp.light_energy = 5.5
	lamp.omni_range = 4.0
	lamp.omni_attenuation = 1.4
	lamp.position = Vector3(0.34, 1.10, 0.62)
	add_child(lamp)
	var bounce := OmniLight3D.new()
	bounce.light_color = Color(1.0, 0.55, 0.26)
	bounce.light_energy = 1.1
	bounce.omni_range = 3.0
	bounce.position = Vector3(-0.45, 1.42, 0.30)
	add_child(bounce)

func _run() -> void:
	var want: Array = []
	var lantern := false
	var flat := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			want = a.split("=")[1].split(",")
		if a == "--lantern":
			lantern = true
		if a == "--flat":
			flat = true
	if want.is_empty():
		want = ["Michelle_clean"]
	DirAccess.make_dir_recursive_absolute(OUT)
	if lantern:
		_lantern_mode()
	for n in want:
		var path := "res://assets/" + str(n) + ".glb"
		if not ResourceLoader.exists(path):
			path = "res://assets/cand/" + str(n) + ".glb"
		var packed: PackedScene = load(path)
		if packed == null:
			print("HEAD skip ", n)
			continue
		var inst: Node3D = packed.instantiate()
		holder.add_child(inst)
		if flat:
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color(0.55, 0.36, 0.26)
			fm.roughness = 0.6
			for m in inst.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_override = fm
		if str(n).contains("clean"):
			Hair.attach(inst)
		var tag := "_lantern" if lantern else ""
		cam.global_position = Vector3(0.0, 1.505, 0.80)
		cam.look_at(Vector3(0.0, 1.495, 0.0), Vector3.UP)
		var img := await _shot()
		img.save_png(OUT.path_join(str(n) + "_front" + tag + ".png"))
		print("HEAD SAVED ", OUT.path_join(str(n) + "_front" + tag + ".png"))
		if not lantern:
			cam.global_position = Vector3(0.62, 1.565, 0.60)
			cam.look_at(Vector3(0.0, 1.480, 0.0), Vector3.UP)
			img = await _shot()
			img.save_png(OUT.path_join(str(n) + "_34.png"))
			print("HEAD SAVED ", OUT.path_join(str(n) + "_34.png"))
			cam.global_position = Vector3(0.0, 1.470, 1.45)
			cam.look_at(Vector3(0.0, 1.430, 0.0), Vector3.UP)
			img = await _shot()
			img.save_png(OUT.path_join(str(n) + "_bust.png"))
			print("HEAD SAVED ", OUT.path_join(str(n) + "_bust.png"))
		holder.remove_child(inst)
		inst.queue_free()
		await get_tree().process_frame
	print("HEAD done")
	get_tree().quit()
