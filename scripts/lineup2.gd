extends Node3D

const MODELS := [
	"res://assets/Michelle.glb",
	"res://assets/Soldier.glb",
	"res://assets/Xbot.glb",
]

func _ready() -> void:
	var i := 0
	for p in MODELS:
		if not ResourceLoader.exists(p):
			print("MISSING ", p)
			continue
		var inst: Node3D = load(p).instantiate()
		add_child(inst)
		await get_tree().process_frame
		# normalise every model to a real body height before framing
		var target: float = 1.72 if p.contains("Michelle") else (1.66 if p.contains("Xbot") else 1.83)
		var k: float = 1.0
		var h: float = 0.0
		inst.scale = Vector3(k, k, k)
		inst.position = Vector3(float(i) * 1.55 - 1.55, 0.0, 0.0)
		var ap := inst.find_child("AnimationPlayer", true, false)
		if ap != null:
			var names: Array = ap.get_animation_list()
			print("ANIMS ", p.get_file(), " ", names)
			for c in names:
				var lc := String(c).to_lower()
				if lc.contains("idle") or lc.contains("tpose") or lc.contains("stand"):
					ap.play(String(c))
					break
		print("MODEL ", p.get_file(), " k=", snappedf(k, 0.000001), " rig_h=", snappedf(h, 0.001), " after=", snappedf(_rig_height(inst), 0.01), " aabb_h=", snappedf(_world_aabb(inst).size.y, 0.01))
		i += 1

	var close: bool = "--close" in OS.get_cmdline_user_args()
	var cam := Camera3D.new()
	if close:
		cam.position = Vector3(0.0, 1.22, 1.15)
		cam.fov = 42.0
	else:
		cam.position = Vector3(0.0, 1.35, 4.6)
		cam.fov = 46.0
	add_child(cam)
	if "--hand" in OS.get_cmdline_user_args():
		var mi := 0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--mi="):
				mi = int(a.split("=")[1])
		var sk: Skeleton3D = null
		var idx := 0
		for c in get_children():
			if c is Node3D and c.find_child("Skeleton3D", true, false) != null:
				if idx == mi:
					sk = c.find_child("Skeleton3D", true, false) as Skeleton3D
					break
				idx += 1
		if sk != null:
			var bi := -1
			for b in sk.get_bone_count():
				if sk.get_bone_name(b).contains("RightHand") and not sk.get_bone_name(b).contains("Thumb") and not sk.get_bone_name(b).contains("Index"):
					bi = b
					break
			if bi >= 0:
				var hp: Vector3 = sk.global_transform * (sk.get_bone_global_pose(bi).origin)
				print("HAND AT ", hp)
				var key := OmniLight3D.new()
				key.position = hp + Vector3(0.28, 0.30, 0.34)
				key.light_energy = 3.2
				key.omni_range = 1.4
				key.shadow_enabled = false
				add_child(key)
				cam.position = hp + Vector3(0.05, 0.03, 0.34)
				cam.fov = 34.0
				add_child(cam)
				cam.look_at(hp)
				_finish()
				return
	cam.look_at(Vector3(0.0, 1.05, 0.0))

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(24, 12)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.30, 0.29, 0.27)
	floor_mi.material_override = fmat
	add_child(floor_mi)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.2
	sun.rotation_degrees = Vector3(-34.0, 26.0, 0.0)
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 1.7, 2.2)
	fill.light_energy = 1.4
	fill.omni_range = 6.0
	add_child(fill)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.20)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.44, 0.50)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

	_finish()


func _finish() -> void:
	var t := Timer.new()
	t.wait_time = 1.6
	t.one_shot = true
	add_child(t)
	t.timeout.connect(func() -> void:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				var img := get_viewport().get_texture().get_image()
				img.save_png(a.split("=")[1])
				print("SHOT SAVED ", a.split("=")[1])
		get_tree().quit())
	t.start()


func _rig_height(n: Node) -> float:
	var sk := n.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return 0.0
	var chain := 1.0
	var cur: Node = sk
	while cur != null and cur != n.get_parent():
		if cur is Node3D:
			chain *= (cur as Node3D).scale.y
		cur = cur.get_parent()
	var lo := 1e9
	var hi := -1e9
	for b in sk.get_bone_count():
		var y: float = sk.get_bone_global_rest(b).origin.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return (hi - lo) * absf(chain)


func _world_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var wb: AABB = mi.global_transform * mi.get_aabb()
		out = wb if first else out.merge(wb)
		first = false
	return out


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.mesh.get_aabb()
		var g: Transform3D = _rel(mi, n)
		var wb: AABB = g * b
		out = wb if first else out.merge(wb)
		first = false
	return out


func _rel(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
