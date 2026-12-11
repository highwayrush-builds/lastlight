extends Node3D
## One still per character model, neutral light, whole body, face to camera.
## godot --path . scenes/charshot.tscn  ->  /downloads/chars/<name>.png
##
## These rigs cannot be measured from their node data: the mesh box, the bone
## box and the node transforms all disagree, and the first two attempts framed
## heads off the top of the picture. So each model is measured from the picture
## itself: one shot against black with the floor hidden, the silhouette's real
## height worked out from the projection, then a second shot framed on that.

const DIRS := ["res://assets", "res://assets/cand"]
const OUT := "/downloads/chars"
const MEASURE_DIST := 8.0

var cam: Camera3D
var env: Environment
var floor_mesh: MeshInstance3D
var _models: Array = []


func _ready() -> void:
	_build_stage()
	_collect()
	print("CHARS ", _models.size(), " models")
	_run()


func _collect() -> void:
	for d in DIRS:
		var dir := DirAccess.open(d)
		if dir == null:
			continue
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if f.ends_with(".glb"):
				_models.append({"name": f.get_basename(), "path": d + "/" + f})
			f = dir.get_next()
		dir.list_dir_end()
	_models.sort_custom(func(a, b): return str(a["name"]) < str(b["name"]))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			var want := a.split("=")[1]
			var kept: Array = []
			for m in _models:
				if str(m["name"]) == want:
					kept.append(m)
			_models = kept


func _build_stage() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.18, 0.20)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1, 1, 1)
	key.light_energy = 2.0
	key.rotation_degrees = Vector3(-28, -34, 0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.88, 0.92, 1.0)
	fill.light_energy = 0.95
	fill.rotation_degrees = Vector3(-12, 56, 0)
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.97, 0.92)
	rim.light_energy = 1.1
	rim.rotation_degrees = Vector3(-16, 170, 0)
	add_child(rim)

	floor_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.10, 0.105, 0.115)
	fm.roughness = 0.95
	floor_mesh.material_override = fm
	add_child(floor_mesh)

	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.05
	cam.far = 400.0
	add_child(cam)
	cam.current = true


func _shot() -> Image:
	for f in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## top and bottom row of the silhouette, and its horizontal centre, in pixels
func _silhouette(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var top := -1
	var bot := -1
	var xsum := 0.0
	var xcount := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b > 0.09:
				if top < 0:
					top = y
				bot = y
				xsum += float(x)
				xcount += 1
	if top < 0:
		return {}
	return {"top": top, "bot": bot, "cx": xsum / float(maxi(xcount, 1)), "w": w, "h": h}


func _run() -> void:
	for i in 5:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	for m in _models:
		var packed: PackedScene = load(str(m["path"]))
		if packed == null:
			print("CHARS skip ", m["name"])
			continue
		var holder := Node3D.new()
		add_child(holder)
		holder.add_child(packed.instantiate())
		# measure one: black room, no floor, camera far and level
		env.background_color = Color(0, 0, 0)
		env.ambient_light_energy = 0.35
		floor_mesh.visible = false
		cam.global_position = Vector3(0.0, 1.0, MEASURE_DIST)
		cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
		var img := await _shot()
		var sil := _silhouette(img)
		if sil.is_empty():
			print("CHARS empty ", m["name"])
			holder.queue_free()
			continue
		var per_px: float = 2.0 * MEASURE_DIST * tan(deg_to_rad(cam.fov * 0.5)) / float(sil["h"])
		var coarse: float = (float(sil["bot"]) - float(sil["top"])) * per_px
		if coarse < 0.0001:
			print("CHARS flat ", m["name"])
			holder.queue_free()
			continue
		# every rig is authored at its own scale: bring this one to 1.85 m tall,
		# then measure again from the distance the picture will be taken from
		holder.scale = Vector3.ONE * (1.85 / coarse)
		cam.global_position = Vector3(0.0, 0.925, 4.8)
		cam.look_at(Vector3(0.0, 0.925, 0.0), Vector3.UP)
		img = await _shot()
		sil = _silhouette(img)
		if sil.is_empty():
			print("CHARS empty2 ", m["name"])
			holder.queue_free()
			continue
		per_px = 2.0 * 4.8 * tan(deg_to_rad(cam.fov * 0.5)) / float(sil["h"])
		var height: float = (float(sil["bot"]) - float(sil["top"])) * per_px
		var mid_y: float = 0.925 + (float(sil["h"]) * 0.5 - (float(sil["top"]) + float(sil["bot"])) * 0.5) * per_px
		var off_x: float = (float(sil["cx"]) - float(sil["w"]) * 0.5) * per_px
		# stand the model on the floor before the final shot: some rigs hang off
		# their own origin, and the floor plane then cuts the picture in half
		var bottom_y: float = mid_y - height * 0.5
		holder.position.y -= bottom_y
		mid_y -= bottom_y
		# final: neutral room, floor back on, camera framed on the whole body
		env.background_color = Color(0.17, 0.18, 0.20)
		env.ambient_light_energy = 0.85
		floor_mesh.visible = true
		var dist: float = maxf(1.2, height * 1.42 / (2.0 * tan(deg_to_rad(cam.fov * 0.5))))
		cam.global_position = Vector3(off_x, mid_y, dist)
		cam.look_at(Vector3(off_x, mid_y, 0.0), Vector3.UP)
		var final := await _shot()
		var path: String = OUT.path_join(str(m["name"]) + ".png")
		final.save_png(path)
		print("CHAR SAVED ", path, " raw=", snappedf(coarse, 0.01), " h=", snappedf(height, 0.01),
			" mid=", snappedf(mid_y, 0.01), " dist=", snappedf(dist, 0.01))
		holder.queue_free()
		await get_tree().process_frame
	print("CHARS done")
	get_tree().quit()
