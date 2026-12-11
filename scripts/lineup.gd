extends Node3D

const MODELS := [
	"res://assets/cand/Male_Casual.glb",
	"res://assets/cand/PeasantMilitia.glb",
	"res://assets/cand/Cashier.glb",
	"res://assets/cand/ItEngineer.glb",
	"res://assets/cand/WardOrderly.glb",
	"res://assets/cand/Paramedic.glb",
	"res://assets/cand/ReconScout.glb",
	"res://assets/cand/Rifleman.glb",
	"res://assets/cand/Minion.glb",
]

func _ready() -> void:
	var i := 0
	for p in MODELS:
		if not ResourceLoader.exists(p):
			print("MISSING ", p)
			continue
		var inst: Node3D = load(p).instantiate()
		add_child(inst)
		# the gobkit packs share one authored rig scale; Male_Casual is a
		# normal-metre rig. hand-set from measured renders.
		var k: float = 0.90 if p.contains("Male_Casual") else 11.1
		inst.scale = Vector3(k, k, k)
		inst.position = Vector3(float(i) * 1.25 - 3.75, 0.0, 0.0)
		var ap := inst.find_child("AnimationPlayer", true, false)
		if ap != null:
			var names: Array = ap.get_animation_list()
			print("ANIMS ", p.get_file(), " ", names)
			for c in names:
				var lc := String(c).to_lower()
				if lc.contains("idle") or lc.contains("stand"):
					ap.play(String(c))
					break
		print("MODEL ", p.get_file(), " k=", snappedf(k, 0.0001))
		i += 1

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.30, 6.6)
	cam.fov = 62.0
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.95, 0.0))

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(24, 12)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.30, 0.29, 0.27)
	floor_mi.material_override = fmat
	add_child(floor_mi)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.4
	sun.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.20)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.44, 0.50)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

	var t := Timer.new()
	t.wait_time = 1.2
	t.one_shot = true
	add_child(t)
	t.timeout.connect(func() -> void:
		var args := OS.get_cmdline_user_args()
		for a in args:
			if a.begins_with("--shot="):
				var img := get_viewport().get_texture().get_image()
				img.save_png(a.split("=")[1])
				print("SHOT SAVED ", a.split("=")[1])
		get_tree().quit())
	t.start()


func _rig_height(n: Node) -> float:
	var sk := n.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return 1.0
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
