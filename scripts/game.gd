extends Node3D

const Places := preload("res://scripts/places.gd")
const Town := preload("res://scripts/town.gd")
const ROUNDS := 4
const GATHER_SECONDS := 45.0
const DECIDE_SECONDS := 20.0
const REVEAL_SECONDS := 9.0
const FINAL_SECONDS := 25.0
const LIGHT_PAD := 2.2

enum Phase { GATHER, DECIDE, REVEAL, FINAL, OVER }

const PRESSURE := ["الوقود", "النور", "الباب", "المخزن"]
const REQUIRED := [3, 4, 4, 5]
const PLAYER_COLORS := [Color(0.86, 0.84, 0.78), Color(0.55, 0.72, 0.92), Color(0.95, 0.72, 0.45), Color(0.75, 0.85, 0.6)]

var phase: int = Phase.GATHER
var phase_timer: float = GATHER_SECONDS
var round_index: int = 0

var fuel: float = 3.0
var fuel_max: float = 6.0
var store: int = 2
var contributed: int = 0
var required: int = 3

var humans: Array = []
var bots: Array = []
var cam: Camera3D
var gen: Node3D
var gen_light: OmniLight3D
var light_ring: MeshInstance3D
var ring_shader: ShaderMaterial
var gnd_mat: ShaderMaterial
var _walk_cam: Camera3D
var _seek_dt := 0.0
var _walk_mon: Node3D
var monsters: Array = []
var pickups: Array = []
var exit_gate: Node3D

var hud_phase: Label
var hud_timer: Label
var hud_fuel: ProgressBar
var hud_players: Label
var hud_hint: Label
var hud_keys: Label
var panel_layer: CanvasLayer
var decision_panel: PanelContainer
var decision_title: Label
var decision_sub: Label
var reveal_panel: PanelContainer
var reveal_text: Label
var end_panel: PanelContainer
var end_text: Label

var _t: float = 0.0
var _decide_queue: Array = []
var _choices: Dictionary = {}

func _ready() -> void:
	randomize()
	# the story flag has to be known before the players are spawned: a story is
	# one woman walking, not a co-op pair, and a second capsule stood in the yard
	# in every story still
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--story="):
			Session.story_id = a.split("=")[1]
	# a build with no flags is the story build: it opens on the one story that is
	# finished, on the browser and on the EXE he double-clicks, so nobody has to
	# pass an argument to hear the first line
	if Session.story_id == "":
		Session.story_id = "salma_younes_s1"
	_build_world()
	_build_grade()
	_build_hud()
	_spawn_players()
	# stills are taken by the Shotter autoload, which is the only node that owns
	# the shot path: a second copy here wrote the same frame twice and made the
	# saved file hard to trust
	if Session.story_id != "":
		# the opening frame is the place, not a wall: she stands in the yard
		# turned to the fuel store, so the first thing he sees is the station
		if not humans.is_empty():
			var to_store: Vector3 = Places.FUEL - humans[0].global_position
			humans[0].yaw = atan2(-to_store.x, -to_store.z)
			humans[0].rotation.y = humans[0].yaw
			if humans[0].head:
				humans[0].head.rotation.x = deg_to_rad(-4.0)
		_start_story()
		_maybe_shot()
		# evidence shots: stand the player at a place and face a direction
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--tp=") and not humans.is_empty():
				var c := a.split("=")[1].split(",")
				humans[0].global_position = Vector3(float(c[0]), 0.0, float(c[1]))
			if a.begins_with("--look=") and not humans.is_empty():
				var deg := float(a.split("=")[1])
				humans[0].yaw = deg_to_rad(deg)
				humans[0].rotation.y = humans[0].yaw
		return
	_start_round()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--yaw=") and humans.size() > 0:
			var deg := float(a.split("=")[1])
			humans[0].yaw = deg_to_rad(deg)
			humans[0].rotation.y = humans[0].yaw
			if humans[0].head:
				humans[0].head.rotation.x = deg_to_rad(-6.0)
	if "--monster" in OS.get_cmdline_user_args():
		_spawn_monster()
		monsters[-1].global_position = Vector3(3.6, 0.0, 1.0)
		_spawn_monster()
		monsters[-1].global_position = Vector3(-2.0, 0.0, -4.5)
	if "--cine" in OS.get_cmdline_user_args():
		_start_cine()

	if "--lineup" in OS.get_cmdline_user_args():
		var line := [
			["res://assets/Minion.glb", Vector3(2.4, 0.0, -6.0)],
			["res://assets/Carnotaurus.glb", Vector3(5.0, 0.0, -6.0)],
			["res://assets/SkullDeer.glb", Vector3(7.6, 0.0, -6.0)],
		]
		for item in line:
			_spawn_monster(item[0])
			var mm = monsters[monsters.size() - 1]
			mm.frozen_pose = true
			mm.global_position = item[1]
	if "--far" in OS.get_cmdline_user_args():
		_spawn_monster()
		monsters[-1].global_position = Vector3(4.8, 0.0, -6.0)
		monsters[-1].frozen_pose = true
	if "--cal" in OS.get_cmdline_user_args():
		# calibration frame: two copies of the same rig at different scales, with
		# a 1.8 m white post between them as a ruler
		_spawn_monster()
		monsters[-1].global_position = Vector3(-3.0, 0.0, -6.0)
		monsters[-1].frozen_pose = true
		monsters[-1].set_model_scale(10.0)
		_spawn_monster()
		monsters[-1].global_position = Vector3(3.0, 0.0, -6.0)
		monsters[-1].frozen_pose = true
		monsters[-1].set_model_scale(24.0)
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 1.8, 0.12)
		post.mesh = bm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(1, 1, 1)
		pm.emission_enabled = true
		pm.emission = Color(1, 1, 1)
		pm.emission_energy_multiplier = 1.6
		post.material_override = pm
		post.position = Vector3(0.0, 0.9, -6.0)
		add_child(post)
	if "--lineup2" in OS.get_cmdline_user_args():
		# candidate rigs for the monster, all normalised to about 1.9 m, with a
		# 1.8 m post at the left and a 2.4 m post at the right as rulers
		var cand := [
			["res://assets/cand/Male_Casual.glb", 5.13, -3.0, 0],
			["res://assets/cand/Male_Casual.glb", 5.13, -1.0, 1],
			["res://assets/cand/Male_Casual.glb", 5.13, 1.0, 2],
			["res://assets/cand/Male_Casual.glb", 5.13, 3.0, 3],
			
		]
		for c in cand:
			_spawn_monster(c[0], int(c[3]))
			var mm = monsters[monsters.size() - 1]
			mm.frozen_pose = true
			mm.global_position = Vector3(c[2], 0.0, -16.0)
			mm.set_model_scale(2.05 / float(c[1]))
			print("ISO x=", c[2], " mode=", c[3], " wrapper=", mm.model_scale, " model_h=", mm._model_height(mm._model), " root_scale=", mm._scale_root.scale)
			if mm._skel != null:
				var bi: int = int(mm._skel.find_bone("UpperLeg.L"))
				print("   UpperLeg.L pose_scale=", mm._skel.get_bone_pose_scale(bi), " rest=", mm._skel.get_bone_global_rest(bi).basis.get_scale())
		var dl := DirectionalLight3D.new()
		dl.light_energy = 3.0
		dl.shadow_enabled = true
		dl.rotation_degrees = Vector3(-40.0, 160.0, 0.0)
		add_child(dl)
		# white = 1.8 m, amber = 2.05 m (the shipping monster height)
		for ruler in [[0.0, 1.8, Color(1, 1, 1)], [-2.85, 2.05, Color(1.0, 0.62, 0.22)]]:
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.1, float(ruler[1]), 0.1)
			post.mesh = bm
			var pm := StandardMaterial3D.new()
			pm.albedo_color = ruler[2]
			pm.emission_enabled = true
			pm.emission = ruler[2]
			pm.emission_energy_multiplier = 1.4
			post.material_override = pm
			post.position = Vector3(float(ruler[0]), float(ruler[1]) * 0.5, -16.0)
			add_child(post)
		if cam:
			cam.current = false
		var lc := Camera3D.new()
		lc.fov = 74.0
		lc.near = 0.05
		lc.far = 200.0
		add_child(lc)
		lc.global_position = Vector3(0.0, 1.35, -10.6)
		lc.look_at(Vector3(0.0, 0.95, -16.0), Vector3.UP)
		lc.current = true
		if panel_layer:
			panel_layer.visible = false
	if "--walk2" in OS.get_cmdline_user_args():
		# the new human rig, 2.05 m, walking in from the ring edge, seen from
		# the player's eye height with the lamp on its right
		_spawn_monster("res://assets/cand/Male_Casual.glb")
		var wm = monsters[monsters.size() - 1]
		wm.set_model_scale(0.3996)
		wm.global_position = Vector3(0.6, 0.0, -(light_radius() + 1.2))
		if cam:
			cam.current = false
		var wc := Camera3D.new()
		wc.fov = 55.0
		wc.near = 0.05
		wc.far = 200.0
		add_child(wc)
		wc.global_position = Vector3(1.3, 1.52, -(light_radius() + 6.6))
		wc.look_at(Vector3(0.5, 0.92, -(light_radius() + 1.2)), Vector3.UP)
		wc.current = true
		_walk_cam = wc
		_walk_mon = wm
		# nobody is on camera: with no target the creature paces the pool edge
		for p in humans:
			p.frozen = true
		if panel_layer:
			panel_layer.visible = false
	if "--charge" in OS.get_cmdline_user_args():
		_spawn_monster()
		monsters[-1].global_position = Vector3(4.7, 0.0, 1.4)
		if humans.size() > 0:
			humans[0].scent = 1.0
	if "--decide" in OS.get_cmdline_user_args():
		_enter_decide()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seekdt="):
			_seek_dt = float(a.split("=")[1])
		if a.begins_with("--seeksteps="):
			_seek_steps(int(a.split("=")[1]))
	# place the walk camera before the first rendered frame, or frame zero of
	# every chunk shows the camera at its default spot and the stitch jumps
	_walk_cam_update()

# ------------------------------------------------------------------ world

func _maybe_shot() -> void:
	var path := ""
	var frames := 600
	var secs := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.split("=")[1]
		elif a.begins_with("--wait="):
			frames = int(a.split("=")[1])
		elif a.begins_with("--waitsecs="):
			secs = float(a.split("=")[1])
	if path == "":
		return
	if secs > 0.0:
		await get_tree().create_timer(secs).timeout
	else:
		for i in frames:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height(), " err=", err)
	get_tree().quit()


func _start_story() -> void:
	# Story mode: no rounds, no timers, no survival HUD. The story runner drives everything.
	for n in [hud_phase, hud_timer, hud_fuel, hud_players, hud_hint, hud_keys]:
		if n:
			n.visible = false
	phase = Phase.FINAL
	# The generator is gone: the light comes from the lantern in his hand.
	if not humans.is_empty():
		humans[0].attach_lantern()
		# the player never walks in a story, so a held hand in the corner is a
		# severed finger and nothing else: the prop goes, the light stays
		if humans[0].hands:
			humans[0].hands.visible = false
		if humans[0].lantern:
			for c in humans[0].lantern.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).visible = false
		# the generator's bulb and halo ride the lantern's position in a story;
		# with the prop gone they would be a glowing ball on the ground
		if gen:
			for c in gen.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).visible = false
		# the additive light ring follows the lamp too; on a still it is a white
		# blob lying on the ground
		if light_ring:
			light_ring.visible = false
		# Story mode is a walk through a town, not a dark room: the lantern has to
		# carry a readable pool down a 60 m road, so it reaches further than the
		# survival version and throws more light than a match.
		if humans[0].lantern_light:
			humans[0].lantern_light.light_energy = 5.4
			humans[0].lantern_light.omni_range = 4.0
			humans[0].lantern_light.omni_attenuation = 3.2
			humans[0].lantern_light.shadow_enabled = true
			humans[0].lantern_light.light_color = Color(1.0, 0.72, 0.42)
	for c in gen.get_children():
		if c is MeshInstance3D or c is GPUParticles3D or c is Sprite3D:
			c.visible = false
	if light_ring:
		light_ring.visible = false
	if gen_light:
		gen_light.position = Vector3.ZERO
		gen_light.light_energy = 3.4
		gen_light.omni_range = 17.0
	fuel = fuel_max
	# Story mode: the yard wall comes down and the town goes up. The night is a
	# walk from the yard to the gate, the station, the underpass, the carriage,
	# the workshop street and the forest, so the places have to be real ground.
	for c in get_children():
		if c is StaticBody3D and c.position.length() > 24.5:
			c.queue_free()
	if exit_gate:
		exit_gate.position = Places.GATE
	Town.build(self)
	# the town is built here, after the ready-time material pass, so it needs its
	# own pass: a blockout is exactly what an undressed surface looks like
	_dress_materials()
	# the station's own lamps are practicals, not lighting: at full strength they
	# wash every wall warm and kill the one thing the frame needs, which is dark
	for n in find_children("*", "OmniLight3D", true, false):
		var ol := n as OmniLight3D
		if ol and ol != humans[0].lantern_light:
			ol.light_energy *= 0.16
	# Story mode lights the town: the night stays dark, but the places have to be
	# readable when he walks into them. Exposure up, fog down, and the moon does
	# more of the work than the lantern so nothing outside the pool is a void.
	for n in get_children():
		if n is WorldEnvironment and n.environment:
			n.environment.ambient_light_energy = 0.18
			n.environment.ambient_light_color = Color(0.20, 0.24, 0.36)
			n.environment.fog_density = 0.030
			n.environment.volumetric_fog_density = 0.020
			n.environment.tonemap_exposure = 1.05
			n.environment.ssao_intensity = 1.1
	for n in get_children():
		if n is DirectionalLight3D:
			n.light_energy = 2.9
			n.light_color = Color(0.50, 0.60, 0.92)
	var r := Node.new()
	r.name = "StoryRunner"
	r.set_script(load("res://scripts/story_runner.gd"))
	r.set("game", self)
	add_child(r)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.05)
	e.ambient_light_color = Color(0.18, 0.20, 0.28)
	e.ambient_light_energy = 0.72
	e.fog_enabled = true
	e.fog_light_color = Color(0.045, 0.055, 0.085)
	e.fog_density = 0.020
	e.fog_aerial_perspective = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.88
	e.ssao_enabled = false
	e.ssao_radius = 1.4
	e.ssao_intensity = 1.6
	e.glow_enabled = true
	e.glow_intensity = 1.0
	e.glow_bloom = 0.30
	e.glow_hdr_threshold = 0.85
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# desktop-only effects: these do nothing in the Compatibility renderer
	e.ssr_enabled = false
	e.ssr_max_steps = 40
	e.volumetric_fog_enabled = false
	e.volumetric_fog_density = 0.014
	e.volumetric_fog_albedo = Color(0.62, 0.66, 0.78)
	e.volumetric_fog_emission = Color(0.02, 0.025, 0.04)
	e.volumetric_fog_length = 40.0
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.16, 0.20, 0.32)
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	ground.mesh = pm
	gnd_mat = ShaderMaterial.new()
	gnd_mat.shader = load("res://shaders/ground.gdshader")
	gnd_mat.set_shader_parameter("tex_color", load("res://assets/gen/asphalt_alb.jpg"))
	gnd_mat.set_shader_parameter("tex_normal", load("res://assets/gen/asphalt_nrm.jpg"))
	gnd_mat.set_shader_parameter("tex_rough", load("res://assets/gen/asphalt_rgh.jpg"))
	gnd_mat.set_shader_parameter("tint", Color(0.30, 0.31, 0.33))
	gnd_mat.set_shader_parameter("scale_a", 0.26)
	gnd_mat.set_shader_parameter("lamp_gain", 1.7)
	ground.material_override = gnd_mat
	add_child(ground)

	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(240, 1, 240)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.40, 0.52, 0.95)
	moon.light_energy = 0.95
	moon.rotation_degrees = Vector3(-38, 148, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	moon.directional_shadow_blend_splits = true
	add_child(moon)

	gen = Node3D.new()
	add_child(gen)

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.4
	cyl.bottom_radius = 1.8
	cyl.height = 2.2
	body.mesh = cyl
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://shaders/rust.gdshader")
	body.material_override = bmat
	gen.add_child(body)

	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.45
	sph.height = 0.9
	bulb.mesh = sph
	var bulb_shader := ShaderMaterial.new()
	bulb_shader.shader = load("res://shaders/lantern_flicker.gdshader")
	bulb.material_override = bulb_shader
	bulb.position = Vector3(0, 1.6, 0)
	gen.add_child(bulb)

	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 3.6)
	halo.mesh = quad
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/bulb_halo.gdshader")
	halo.material_override = hm
	halo.position = Vector3(0, 1.6, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen.add_child(halo)

	gen_light = OmniLight3D.new()
	gen_light.light_color = Color(1.0, 0.74, 0.44)
	gen_light.light_energy = 2.35
	gen_light.omni_range = 18.0
	gen_light.omni_attenuation = 1.6
	gen_light.shadow_enabled = true
	gen_light.shadow_bias = 0.04
	gen_light.position = Vector3(0, 2.0, 0)
	gen.add_child(gen_light)

	light_ring = MeshInstance3D.new()
	var rp := PlaneMesh.new()
	rp.size = Vector2(1.0, 1.0)
	light_ring.mesh = rp
	ring_shader = ShaderMaterial.new()
	ring_shader.shader = load("res://shaders/light_ring.gdshader")
	light_ring.material_override = ring_shader
	light_ring.position = Vector3(0, 0.04, 0)
	add_child(light_ring)

	exit_gate = Node3D.new()
	exit_gate.position = Vector3(0, 0, 26)
	add_child(exit_gate)
	var gmesh := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(6.0, 3.9, 0.16)
	gmesh.mesh = gbox
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.24, 0.23, 0.22)
	gmat.metallic = 0.55
	gmat.roughness = 0.62
	gmesh.material_override = gmat
	gmesh.position = Vector3(3.0, 1.98, 0)
	var hinge := Node3D.new()
	hinge.name = "hinge"
	hinge.position = Vector3(-3.0, 0.0, 0.0)
	# a story walks through this gate early in the night and finds it shut at the
	# end, so the leaf hangs open against the post and the last beat swings it
	hinge.rotation.y = deg_to_rad(-74.0)
	exit_gate.add_child(hinge)
	hinge.add_child(gmesh)
	exit_gate.set_meta("mesh", gmesh)
	# a shut steel gate has to read as shut and as steel: ribs across it, a rail
	# top and bottom, and the bolt the man on the other side works
	var rib := StandardMaterial3D.new()
	rib.albedo_color = Color(0.30, 0.29, 0.27)
	rib.metallic = 0.6
	rib.roughness = 0.55
	for i in 7:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.10, 3.7, 0.10)
		m.mesh = b
		m.material_override = rib
		m.position = Vector3(-2.55 + float(i) * 0.85, 0.0, 0.13)
		gmesh.add_child(m)
	for y: float in [-1.35, 1.35]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(6.0, 0.12, 0.10)
		m.mesh = b
		m.material_override = rib
		m.position = Vector3(0.0, y, 0.13)
		gmesh.add_child(m)
	var bolt := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.55, 0.10, 0.10)
	bolt.mesh = bb
	bolt.material_override = rib
	bolt.position = Vector3(-1.9, -0.35, 0.20)
	gmesh.add_child(bolt)

	cam = Camera3D.new()
	cam.rotation_degrees = Vector3(-49, 0, 0)
	add_child(cam)
	cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	for i in 6:
		_spawn_pickup(Vector3(cos(i * 1.05) * 12.0, 0.6, sin(i * 1.05) * 12.0))

	_build_perimeter()

func _build_perimeter() -> void:
	var radius := 26.0
	var segs := 24
	for i in segs:
		var a := TAU * float(i) / float(segs)
		if absf(a - PI * 0.5) < 0.12:
			continue
		var h := 3.1 + 0.55 * sin(float(i) * 2.1)
		var p := Vector3(cos(a) * radius, h * 0.5, sin(a) * radius)
		_make_block(p, Vector3(7.2, h, 0.8), PI * 0.5 - a, Color(0.20, 0.19, 0.175))

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	for i in 16:
		var a := rng.randf() * TAU
		var r := 13.5 + rng.randf() * 8.5
		var sz := Vector3(rng.randf_range(0.9, 2.4), rng.randf_range(0.5, 1.7), rng.randf_range(0.9, 2.4))
		_make_block(Vector3(cos(a) * r, sz.y * 0.5, sin(a) * r), sz, rng.randf() * TAU, Color(0.235, 0.215, 0.185))

func _make_block(pos: Vector3, size: Vector3, rot_y: float, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/concrete.gdshader")
	mesh.material_override = mat
	body.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _spawn_pickup(pos: Vector3) -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.9, 0.9)
	box.mesh = bm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wood.gdshader")
	box.material_override = m
	box.position = pos
	add_child(box)
	pickups.append(box)

func _spawn_players() -> void:
	var n := 1 if Session.story_id != "" else clampi(Session.players_expected, 1, 2)
	var spawns := [Vector3(5, 1.1, 6), Vector3(-5, 1.1, 6)]
	for i in n:
		var p := CharacterBody3D.new()
		p.set_script(load("res://scripts/player.gd"))
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.7
		col.shape = cap
		p.add_child(col)
		var pbody := MeshInstance3D.new()
		var pcap := CapsuleMesh.new()
		pcap.radius = 0.45
		pcap.height = 1.7
		pbody.mesh = pcap
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = PLAYER_COLORS[i].darkened(0.45)
		pmat.roughness = 0.88
		pmat.metallic = 0.0
		pbody.material_override = pmat
		p.add_child(pbody)
		# a head on the body, so a third-person player is a person and not a
		# capsule, and so the story can stop rendering a face while she talks
		var hd := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.125
		hs.height = 0.28
		hd.mesh = hs
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.60, 0.46, 0.35)
		hmat.roughness = 0.8
		hd.material_override = hmat
		hd.position = Vector3(0.0, 0.95, 0.0)
		p.add_child(hd)
		p.head_visual = hd
		p.position = spawns[i]
		p.index = i
		add_child(p)
		humans.append(p)
		if i == 0:
			p.attach_first_person_camera()
			pbody.visible = false
			hd.visible = false
	for i in max(0, Session.players_expected - n):
		var names := ["بوت ١", "بوت ٢"]
		bots.append({"name": names[i % names.size()], "greed": randf_range(0.25, 0.65), "stock": 0})

# Fast-forward the simulation without rendering, so a long take can be rendered
# in pieces: piece k seeks k*CHUNK steps and renders its own CHUNK frames.
func _seek_steps(n: int) -> void:
	var lp0: Vector3 = gen.global_position if gen else Vector3.ZERO
	var d := 1.0 / 12.0
	if _seek_dt > 0.0:
		d = _seek_dt
	for i in n:
		for m in monsters:
			if not is_instance_valid(m):
				continue
			# physics does not step inside _ready, so the seek integrates the
			# same velocity tick() would have produced and moves the body itself
			var target = m._pick_target(humans)
			m._light_pos = lp0
			m._light_r = light_radius()
			m._speed_scale = 1.0
			if m._timer > 0.0:
				m._timer = maxf(0.0, m._timer - d)
			if m._recoil_lock > 0.0:
				m._recoil_lock = maxf(0.0, m._recoil_lock - d)
			if m._state == 2:
				m._recoil_age += d
				m._recoil_speed = 6.5 * exp(-3.0 * m._recoil_age)
			m._update_state(target)
			m._may_enter_now = m._state == 1 and target != null and target.scent > 0.0
			var v: Vector3 = m._limit_to_ring(m._desired_velocity(target))
			m.global_position += v * d
			# the walk cycle must advance with the travel, or every chunk
			# starts with the legs at phase zero while the body has moved
			if m._anim != null:
				m._anim.speed_scale = clampf(v.length() / 1.4, 0.35, 1.8)
				m._anim.advance(d)
	if monsters.size() > 0:
		print("SEEKED ", n, " steps, monster at ", monsters[monsters.size() - 1].global_position)

func _speed_test() -> void:
	_spawn_monster("res://assets/cand/Male_Casual.glb")
	var m = monsters[monsters.size() - 1]
	var lp: Vector3 = gen.global_position if gen else Vector3.ZERO
	var start := Vector3(0.0, 0.0, -(light_radius() + 4.0))
	for d in [1.0 / 60.0, 1.0 / 12.0, 1.0 / 4.0]:
		# move_and_slide integrates with the physics delta, not the delta we pass
		# in, so the physics rate has to change with the test rate or the test
		# measures nothing but its own constant
		Engine.physics_ticks_per_second = int(round(1.0 / float(d)))
		m.global_position = start
		m.velocity = Vector3.ZERO
		m._state = 0
		m._timer = 0.0
		m._recoil_lock = 0.0
		var n: int = int(round(1.0 / float(d)))
		for i in n:
			m.tick(float(d), humans, lp, light_radius(), 1.0)
		print("SPEEDTEST delta=", snappedf(float(d), 0.0001), " ticks=", n,
			" end=", m.global_position, " dist=", snappedf((m.global_position - start).length(), 0.001),
			" state=", m._state)

func _spawn_monster(path: String = "", pmode: int = 0) -> void:
	var m := CharacterBody3D.new()
	m.set_script(load("res://scripts/monster.gd"))
	if path != "":
		m.model_path = path
	m.prop_mode = pmode
	var ang := randf() * TAU
	var r := light_radius() + 6.0
	m.position = Vector3(cos(ang) * r, 0.0, sin(ang) * r)
	add_child(m)
	monsters.append(m)

# ------------------------------------------------------------------ hud

func _dress_materials() -> void:
	# every untextured surface gets a real PBR set: a flat colour is what makes a
	# blockout read as a student project, whatever the light does. Two shared
	# materials, not one per object: on a CPU rasteriser every unique material is
	# another shader to compile, and that stalls the first frame for minutes.
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.52, 0.51, 0.49)
	concrete.albedo_texture = load("res://assets/gen/concrete_alb.jpg")
	concrete.normal_enabled = true
	concrete.normal_texture = load("res://assets/gen/concrete_nrm.jpg")
	concrete.normal_scale = 0.9
	concrete.roughness_texture = load("res://assets/gen/concrete_rgh.jpg")
	concrete.roughness = 0.92
	concrete.uv1_triplanar = true
	concrete.uv1_scale = Vector3(1.7, 1.7, 1.7)
	concrete.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.34, 0.33, 0.32)
	rust.albedo_texture = load("res://assets/gen/concrete_alb.jpg")
	rust.normal_enabled = true
	rust.normal_texture = load("res://assets/gen/concrete_nrm.jpg")
	rust.normal_scale = 0.6
	rust.roughness_texture = load("res://assets/gen/concrete_rgh.jpg")
	rust.roughness = 0.55
	rust.metallic = 0.45
	rust.uv1_triplanar = true
	rust.uv1_scale = Vector3(2.4, 2.4, 2.4)
	rust.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var variants: Array = []
	for i in 2:
		var v := concrete.duplicate() as StandardMaterial3D
		v.uv1_scale = Vector3(1.7 + float(i) * 0.9, 1.7 + float(i) * 0.9, 1.7 + float(i) * 0.9)
		v.albedo_color = Color(0.52 - float(i) * 0.02, 0.51 - float(i) * 0.02, 0.49 - float(i) * 0.015)
		variants.append(v)
	_dress_children(self, variants, rust)


func _dress_children(n: Node, variants: Array, rust: Material) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var m = mi.material_override
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				var col := sm.albedo_color
				var grey := maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b)) < 0.07
				if sm.albedo_texture == null and grey and not sm.emission_enabled:
					if sm.metallic > 0.25:
						mi.material_override = rust
					else:
						# rotate the scale by position so no two walls tile alike
						var k := int(absf(mi.global_position.x * 3.0 + mi.global_position.z * 7.0 + mi.global_position.y * 11.0)) % 4
						mi.material_override = variants[k]
		_dress_children(c, variants, rust)


func _build_grade() -> void:
	# one full-screen pass: vignette, grain, cool shadows against the warm lantern
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grade.gdshader")
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	rect.material = cm
	layer.add_child(rect)
	add_child(layer)


func _build_hud() -> void:
	panel_layer = CanvasLayer.new()
	add_child(panel_layer)

	var cross := ColorRect.new()
	cross.color = Color(0.92, 0.88, 0.8, 0.7)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -2.0
	cross.offset_top = -2.0
	cross.offset_right = 2.0
	cross.offset_bottom = 2.0
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_layer.add_child(cross)

	var hud_bg := ColorRect.new()
	hud_bg.color = Color(0.03, 0.035, 0.05, 0.62)
	hud_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_bg.offset_bottom = 60.0
	hud_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_layer.add_child(hud_bg)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 18
	top.add_theme_constant_override("separation", 24)
	panel_layer.add_child(top)

	hud_phase = UI.label("", 24, UI.ORANGE)
	hud_phase.custom_minimum_size = Vector2(360, 0)
	hud_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(hud_phase)

	hud_fuel = ProgressBar.new()
	hud_fuel.max_value = fuel_max
	hud_fuel.value = fuel
	hud_fuel.show_percentage = false
	hud_fuel.custom_minimum_size = Vector2(300, 26)
	hud_fuel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.10, 0.09, 0.10, 0.9)
	bar_bg.border_color = Color(0.32, 0.22, 0.13)
	bar_bg.set_border_width_all(2)
	bar_bg.set_corner_radius_all(8)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(1.0, 0.58, 0.20)
	bar_fill.set_corner_radius_all(6)
	hud_fuel.add_theme_stylebox_override("background", bar_bg)
	hud_fuel.add_theme_stylebox_override("fill", bar_fill)
	top.add_child(hud_fuel)

	hud_players = UI.label("", 22)
	hud_players.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_players.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hud_players)

	hud_timer = UI.label("", 30, UI.WARM_WHITE)
	hud_timer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_timer.offset_top = 60
	hud_timer.offset_left = -100
	hud_timer.offset_right = 100
	panel_layer.add_child(hud_timer)

	hud_hint = UI.label("", 19, UI.MUTED)
	hud_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_hint.offset_bottom = -34
	hud_hint.offset_top = -80
	hud_hint.offset_left = -560
	hud_hint.offset_right = 560
	panel_layer.add_child(hud_hint)

	hud_keys = UI.label("", 17, Color(0.45, 0.45, 0.50))
	hud_keys.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_keys.offset_bottom = -10
	hud_keys.offset_top = -34
	hud_keys.offset_left = -560
	hud_keys.offset_right = 560
	hud_keys.text_direction = Control.TEXT_DIRECTION_LTR
	panel_layer.add_child(hud_keys)

	decision_panel = _center_panel()
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 12)
	decision_title = UI.label("قرارك السري", 34)
	decision_sub = UI.label("", 18, UI.MUTED)
	dv.add_child(decision_title)
	dv.add_child(decision_sub)
	var b1 := UI.button("ساهم بالمورد", 24)
	b1.pressed.connect(func(): _on_choose("contribute"))
	var b2 := UI.button("احتفظ بيه لنفسك", 24)
	b2.pressed.connect(func(): _on_choose("keep"))
	var b3 := UI.button("خد من مخزن الفريق", 24)
	b3.pressed.connect(func(): _on_choose("steal"))
	dv.add_child(b1)
	dv.add_child(b2)
	dv.add_child(b3)
	decision_panel.add_child(dv)
	decision_panel.visible = false

	reveal_panel = _center_panel()
	reveal_text = UI.label("", 22)
	reveal_panel.add_child(reveal_text)
	reveal_panel.visible = false

	end_panel = _center_panel()
	end_text = UI.label("", 24)
	end_panel.add_child(end_text)
	end_panel.visible = false

func _center_panel() -> PanelContainer:
	var p := UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -340
	p.offset_right = 340
	p.offset_top = -220
	p.offset_bottom = 220
	panel_layer.add_child(p)
	return p

# ------------------------------------------------------------------ loop

func _start_round() -> void:
	round_index += 1
	contributed = 0
	required = REQUIRED[min(round_index - 1, REQUIRED.size() - 1)]
	if Session.difficulty == 0:
		required = max(2, required - 1)
	elif Session.difficulty == 2:
		required += 1
	_respawn_pickups()
	phase = Phase.GATHER
	phase_timer = GATHER_SECONDS
	hud_phase.text = "جولة %d من %d — طور %s" % [round_index, ROUNDS, PRESSURE[min(round_index - 1, 3)]]
	hud_hint.text = "المطلوب في الجولة دي: %d" % required
	hud_keys.text = "P1  WASD + E      |      P2  Arrows + /" if humans.size() > 1 else "WASD + E"

func _respawn_pickups() -> void:
	for p in pickups:
		p.visible = true
		p.set_meta("taken", false)

func _walk_cam_update() -> void:
	if _walk_cam == null or not is_instance_valid(_walk_cam):
		return
	if _walk_mon == null or not is_instance_valid(_walk_mon):
		return
	var mp: Vector3 = _walk_mon.global_position
	var outw: Vector3 = Vector3(mp.x, 0.0, mp.z)
	if outw.length() < 0.01:
		outw = Vector3(0.0, 0.0, 1.0)
	outw = outw.normalized()
	var sidev := Vector3(-outw.z, 0.0, outw.x) * 2.2
	_walk_cam.global_position = mp + outw * 4.4 + sidev + Vector3(0.0, 1.72, 0.0)
	_walk_cam.look_at(mp + Vector3(0.0, 1.15, 0.0), Vector3.UP)

var _stat_frames: int = 0

func _process(delta: float) -> void:
	_t += delta
	if _cine != null:
		_cine_tick(delta)
	_walk_cam_update()
	if "--stats" in OS.get_cmdline_user_args():
		_stat_frames += 1
		if _stat_frames == 25:
			_print_stats()
	_animate()
	_update_camera(delta)
	if phase == Phase.OVER:
		return
	phase_timer -= delta
	_update_hud()
	match phase:
		Phase.GATHER:
			_pickup_check()
			_monsters_move(delta, 0.6)
			if phase_timer <= 0.0:
				_enter_decide()
		Phase.DECIDE:
			_monsters_move(delta, 0.35)
			if phase_timer <= 0.0:
				_resolve_round()
		Phase.REVEAL:
			if phase_timer <= 0.0:
				_after_reveal()
		Phase.FINAL:
			_monsters_move(delta, 1.4)
			_check_exit()
			if phase_timer <= 0.0:
				_finish(false, "الوقت خلص والمخرج قفل.")

func _update_camera(delta: float) -> void:
	if humans.size() > 0 and humans[0].first_person:
		return
	var mid := Vector3.ZERO
	for p in humans:
		mid += p.global_position
	if humans.size() > 0:
		mid /= float(humans.size())
	var spread := 0.0
	for p in humans:
		spread = max(spread, mid.distance_to(p.global_position))
	var height := 15.0 + spread * 0.35
	var target := Vector3(mid.x, height, mid.z + 11.0)
	cam.global_position = cam.global_position.lerp(target, clampf(delta * 6.0, 0.0, 1.0))
	cam.rotation_degrees = Vector3(-49, 0, 0)

func _animate() -> void:
	if gen_light:
		var base := 2.2 + 1.6 * (fuel / fuel_max)
		var flick := 0.85 + 0.15 * sin(_t * 7.0) + 0.08 * sin(_t * 23.0)
		gen_light.light_energy = base * flick
		gen_light.omni_range = light_radius()
		var r := light_radius() * 2.0
		light_ring.scale = Vector3(r, 1.0, r)
		var inten := 0.55 + 0.45 * (fuel / fuel_max)
		if ring_shader:
			# the plane keeps only the bloom fringe; the falloff lives on the ground
			ring_shader.set_shader_parameter("flicker", clampf(flick, 0.6, 1.1))
			ring_shader.set_shader_parameter("intensity", inten * 0.35)
		if gnd_mat:
			if Session.story_id != "" and not humans.is_empty() and humans[0].lantern:
				gen.global_position = humans[0].lantern.global_position
				# the survival phase machine is not running in a story, so the
				# canisters have to be picked up on the story's own frame
				_pickup_check()
			var lp := gen.global_position
			gnd_mat.set_shader_parameter("lamp_xz", Vector2(lp.x, lp.z))
			var hand_held: bool = Session.story_id != "" and not humans.is_empty() and humans[0].lantern
			# a lantern in the hand throws a small pool, not a floodlight
			gnd_mat.set_shader_parameter("lamp_r", 2.6 if hand_held else light_radius())
			gnd_mat.set_shader_parameter("lamp_intensity", inten * 0.5 if hand_held else inten)
			gnd_mat.set_shader_parameter("lamp_flicker", clampf(flick, 0.6, 1.1))
	if "--speedtest" in OS.get_cmdline_user_args() and Engine.get_process_frames() == 2:
		_speed_test()
	if ("--moviedbg" in OS.get_cmdline_user_args() or "--dbg0" in OS.get_cmdline_user_args()) and monsters.size() > 0:
		for mv in monsters:
			if Engine.get_process_frames() < 4 or Engine.get_process_frames() % 6 == 0:
				print("MV frame=", Engine.get_process_frames(),
					" pos=", mv.global_position,
					" state=", mv._state,
					" timer=", mv._timer,
					" vel=", mv.velocity,
					" dist_light=", mv._dist_light(),
					" light_r=", mv._light_r,
					" light_pos=", mv._light_pos,
					" delta=", get_process_delta_time())
	for i in pickups.size():
		var box = pickups[i]
		if not is_instance_valid(box):
			continue
		if box.get_meta("taken", false):
			continue
		box.rotate_y(_t * 0.9 + float(i))
		box.position.y = 0.6 + 0.09 * sin(_t * 2.2 + float(i))

func light_radius() -> float:
	return clampf(6.0 + 14.0 * (fuel / fuel_max), 6.0, 20.0)

func _pickup_check() -> void:
	for p in humans:
		# in a story the canisters are props the beat counts, not a carry slot
		if p.carrying and Session.story_id == "":
			continue
		for box in pickups:
			if box.get_meta("taken", false):
				continue
			if p.global_position.distance_to(box.global_position) < 1.6:
				box.set_meta("taken", true)
				box.visible = false
				p.carrying = true
				p.set_hands_carrying(true)
				break

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	if phase != Phase.GATHER:
		return
	for p in humans:
		if event.keycode == p.act_key() and p.carrying:
			if p.global_position.distance_to(gen.global_position) < 4.5:
				p.carrying = false
				p.set_hands_carrying(false)
				contributed += 1
				fuel = min(fuel_max, fuel + 0.5)
				hud_hint.text = "مساهمة علنية وصلت للمولّد. المطلوب: %d" % required

func _enter_decide() -> void:
	phase = Phase.DECIDE
	phase_timer = DECIDE_SECONDS
	_choices.clear()
	_decide_queue.clear()
	for i in humans.size():
		_decide_queue.append(i)
	for p in humans:
		p.frozen = true
	_show_next_choice()

func _show_next_choice() -> void:
	if _decide_queue.is_empty():
		_resolve_round()
		return
	var idx: int = _decide_queue[0]
	decision_panel.visible = true
	if humans.size() > 1:
		decision_title.text = "قرار اللاعب %d — سرّي" % (idx + 1)
		decision_sub.text = "اللاعب التاني يبعد عن الشاشة لحد ما تختار. الكشف في آخر الجولة بيبان للكل."
	else:
		decision_title.text = "قرارك السري"
		decision_sub.text = "محدش هيشوف اختيارك. الكشف في آخر الجولة بيبان للكل."

func _on_choose(choice: String) -> void:
	if _decide_queue.is_empty():
		return
	var idx: int = _decide_queue.pop_front()
	_choices[idx] = choice
	decision_panel.visible = false
	_show_next_choice()

func _resolve_round() -> void:
	decision_panel.visible = false
	var total := contributed
	var someone_stole := false
	var someone_kept := false
	for p in humans:
		var ch: String = _choices.get(p.index, "keep" if p.carrying else "contribute")
		match ch:
			"contribute":
				if p.carrying:
					p.carrying = false
					p.set_hands_carrying(false)
					total += 1
			"keep":
				p.stock += 1
				someone_kept = true
			"steal":
				if store > 0:
					store -= 1
					p.stock += 1
					p.scent += 1.0
					someone_stole = true
	for b in bots:
		var r := randf()
		if r < float(b["greed"]):
			b["stock"] = int(b["stock"]) + 1
			someone_kept = true
			if store > 0 and r < float(b["greed"]) * 0.5:
				store -= 1
				someone_stole = true
		else:
			total += 1
	var lines: Array[String] = []
	lines.append("المطلوب: %d — المساهمة الكلية: %d" % [required, total])
	if someone_stole:
		lines.append("قفل المخزن اتفتح: حد خد من مخزن الفريق الليلة.")
	if someone_kept:
		lines.append("أثر على الأرض: حد مشي بعيد عن المولّد ومعاه جركن.")
	if total < required:
		var short := required - total
		fuel = max(0.0, fuel - float(short) * 0.8)
		lines.append("المولّد وقع %d وقود. النور ضعف والوحوش قربت." % short)
		_spawn_monster()
	else:
		fuel = min(fuel_max, fuel + 1.0)
		lines.append("المولّد اشتغل كويس الليلة. النور اتوسّع.")
	phase = Phase.REVEAL
	phase_timer = REVEAL_SECONDS
	reveal_text.text = "\n".join(lines)
	reveal_panel.visible = true
	for p in humans:
		p.frozen = false

func _after_reveal() -> void:
	reveal_panel.visible = false
	if fuel <= 0.0:
		_finish(false, "المولّد وقف. العتمة خدت المخيم.")
		return
	if round_index >= ROUNDS:
		_enter_final()
	else:
		_start_round()

func _enter_final() -> void:
	phase = Phase.FINAL
	phase_timer = FINAL_SECONDS
	var gm: StandardMaterial3D = exit_gate.get_meta("mesh").material_override
	gm.emission_energy_multiplier = 3.0
	hud_phase.text = "المخرج اتفتح"
	hud_hint.text = "اجري على المخرج. المخرج مش هياخد الكل."

func _check_exit() -> void:
	for p in humans:
		if p.global_position.distance_to(exit_gate.global_position) < 3.5:
			_finish(true, "حد طلع من المخرج. الجولة خلصت.")
			return

func _finish(won: bool, msg: String) -> void:
	phase = Phase.OVER
	for p in humans:
		p.frozen = true
	end_panel.visible = true
	var summary := ""
	for p in humans:
		summary += "\nاللاعب %d: %d مورد" % [p.index + 1, p.stock]
	end_text.text = ("نجاة" if won else "نهاية") + "\n\n" + msg + "\n" + summary + "\n\nاضغط R للعب من جديد"

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and phase == Phase.OVER:
			get_tree().reload_current_scene()

func _print_stats() -> void:
	var shaders := 0
	var meshes := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			meshes += 1
			var mi: MeshInstance3D = n
			if mi.material_override is ShaderMaterial:
				shaders += 1
		for c in n.get_children():
			stack.append(c)
	print("STATS draw_calls=%d primitives=%d objects=%d mesh_instances=%d shader_materials=%d" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		meshes, shaders])

func _update_hud() -> void:
	hud_fuel.value = fuel
	hud_timer.text = "الوقت: %d" % int(max(0.0, ceil(phase_timer)))
	var parts: Array[String] = []
	for p in humans:
		var st := "شايل" if p.carrying else "فاضي"
		parts.append("لاعب %d: %d · %s" % [p.index + 1, p.stock, st])
	hud_players.text = "  ·  ".join(parts) + "  ·  المخزن: %d" % store
	hud_players.text_direction = Control.TEXT_DIRECTION_AUTO

func _monsters_move(delta: float, speed: float) -> void:
	var lp := gen.global_position if gen else Vector3.ZERO
	var lr := light_radius()
	for m in monsters:
		if is_instance_valid(m):
			m.tick(delta, humans, lp, lr, speed)


# ------------------------------------------------------------------ cinematic
# Temporary scripted camera for the promo capture. The player never sees this;
# it drives a Camera3D along a fixed path over the real scene and real light ring.

var _cine: Camera3D
var _cine_t: float = 0.0
var _cine_len: float = 15.0
var _cine_keys: Array = []
var _cine_monster: Node3D

func _start_cine() -> void:
	if panel_layer:
		panel_layer.visible = false
	if cam:
		cam.current = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fuel = 2.2
	for p in humans:
		p.visible = false

	_spawn_monster()
	_cine_monster = monsters[monsters.size() - 1]
	var ang := deg_to_rad(188.0)
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var ring := light_radius() + LIGHT_PAD
	_cine_monster.global_position = dir * ring
	_cine_monster.frozen_pose = false

	_cine = Camera3D.new()
	_cine.fov = 58.0
	_cine.near = 0.05
	_cine.far = 260.0
	add_child(_cine)
	_cine.current = true

	var lamp := Vector3(0.0, 1.30, 0.0)
	# beat 1 wide: lamp, lit ring, the dark past it
	# beat 2 close: 6-7 m from the figure, still outside the light
	var mpos: Vector3 = _cine_monster.global_position
	var back: Vector3 = mpos.normalized()
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * 1.1
	var near: Vector3 = mpos - back * 5.2 + side + Vector3(0.0, 1.66, 0.0)
	_cine_keys = [
		{"t": 0.00, "pos": Vector3(7.9, 1.70, 8.6), "look": lamp + Vector3(0.7, 0.1, 0.7)},
		{"t": 0.22, "pos": Vector3(5.2, 1.68, 6.4), "look": lamp + Vector3(0.3, 0.05, 0.3)},
		{"t": 0.42, "pos": Vector3(2.0, 1.66, 4.8), "look": lamp},
		{"t": 0.55, "pos": Vector3(-1.6, 1.64, 3.6), "look": mpos + Vector3(0.0, 1.4, 0.0)},
		{"t": 0.74, "pos": near, "look": mpos + Vector3(0.0, 1.5, 0.0)},
		{"t": 1.00, "pos": near + back * 0.5, "look": mpos + Vector3(0.0, 1.5, 0.0)},
	]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cinet0="):
			_cine_t = float(a.split("=")[1])
	_apply_cine(clampf(_cine_t / _cine_len, 0.0, 1.0))

func _apply_cine(t: float) -> void:
	if _cine_keys.is_empty():
		return
	var a: Dictionary = _cine_keys[0]
	var b: Dictionary = _cine_keys[_cine_keys.size() - 1]
	for i in _cine_keys.size() - 1:
		if t >= float(_cine_keys[i]["t"]) and t <= float(_cine_keys[i + 1]["t"]):
			a = _cine_keys[i]
			b = _cine_keys[i + 1]
			break
	var span: float = maxf(0.0001, float(b["t"]) - float(a["t"]))
	var k: float = clampf((t - float(a["t"])) / span, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var pos: Vector3 = (a["pos"] as Vector3).lerp(b["pos"], k)
	var look: Vector3 = (a["look"] as Vector3).lerp(b["look"], k)
	if _cine_monster != null and is_instance_valid(_cine_monster):
		var w: float = clampf((t - 0.70) / 0.30, 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		look = look.lerp(_cine_monster.global_position + Vector3(0.0, 1.05, 0.0), w)
	_cine.global_position = pos
	if pos.distance_to(look) > 0.05:
		_cine.look_at(look, Vector3.UP)

func _cine_tick(delta: float) -> void:
	_cine_t += delta
	if _cine_monster != null and is_instance_valid(_cine_monster):
		if int(_cine_t * 12.0) % 30 == 0:
			print("CINE t=%.1f cam=%s mon=%s dist=%.2f" % [_cine_t, str(_cine.global_position.round()), str(_cine_monster.global_position.round()), _cine.global_position.distance_to(_cine_monster.global_position)])
		var d: Vector3 = _cine_monster.global_position
		d.y = 0.0
		if d.length() > light_radius() + LIGHT_PAD + 0.8:
			_cine_monster.global_position = d.normalized() * (light_radius() + LIGHT_PAD + 0.8)
	var t: float = clampf(_cine_t / _cine_len, 0.0, 1.0)
	_apply_cine(t)
