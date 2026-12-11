extends SceneTree

func _init():
	get_root().size = Vector2i(640, 360)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	get_root().add_child(env)

	var ps := load("res://assets/Cashier.glb") as PackedScene
	var model: Node3D = ps.instantiate()
	get_root().add_child(model)
	_whiten(model)

	var cam := Camera3D.new()
	cam.fov = 60.0
	get_root().add_child(cam)
	cam.position = Vector3(0, 1.0, 40.0)
	cam.look_at(Vector3(0, 1.0, 0))

	var d := 40.0
	var view_h := 2.0 * d * tan(deg_to_rad(30.0))
	for s in [1.0, 100.0, 500.0, 1000.0, 1583.0, 2000.0]:
		model.scale = Vector3(s, s, s)
		for i in range(4):
			await process_frame
		var img := get_root().get_texture().get_image()
		var r := _px(img)
		print("scale=%.0f px=%d world_h=%.3f m (view_h=%.1f)" % [s, r, float(r) / 360.0 * view_h, view_h])
	quit()

func _whiten(n: Node) -> void:
	if n is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		n.material_override = m
	for c in n.get_children():
		_whiten(c)

func _px(img: Image) -> int:
	var lo := 99999
	var hi := -1
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b > 0.10:
				lo = min(lo, y)
				hi = max(hi, y)
	if hi < 0:
		return 0
	return hi - lo + 1
