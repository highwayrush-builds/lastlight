extends CharacterBody3D

var index: int = 0
var speed: float = 4.4
var run_speed: float = 6.6
var carrying: bool = false
var scent: float = 0.0
var stock: int = 0
var frozen: bool = false
var first_person: bool = false
var head: Node3D
var cam: Camera3D
var hands: Node3D
var yaw: float = 0.0
var pitch: float = 0.0
var bob_t: float = 0.0
var walk_phase: float = 0.0
var lantern: Node3D = null
var lantern_light: OmniLight3D = null
# the head as a visible object, for third person: hidden while anyone talks
var head_visual: MeshInstance3D = null

const EYE_HEIGHT := 1.62
# The collision capsule is 1.7 tall and centred on the node, so its floor sits
# 0.85 below the origin. The eyes are 1.62 above the floor, not above the node:
# at the old value the camera rode at 2.47 m and every place was seen from above.
const CAPSULE_HALF := 0.85
const EYE_LOCAL := EYE_HEIGHT - CAPSULE_HALF
# Procedural forearms read as pipes at eye level, so they stay off until a real
# hand model exists. Youyou's condition was "hands in frame if it sells it".
const HANDS_ENABLED := false

## How much of the carried-lantern arm is drawn. Youyou called the forearm a
## cylinder at eye level: "full" keeps it, "hand" drops just the sleeve so only
## the hand on the bail is left, "none" hides the whole arm.
func arm_mode() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arm="):
			return a.split("=")[1]
	return "full"

func act_key() -> int:
	return KEY_E if index == 0 else KEY_SLASH

func _ready() -> void:
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, EYE_LOCAL, 0)
	add_child(head)

func attach_first_person_camera() -> void:
	first_person = true
	cam = Camera3D.new()
	cam.name = "Eyes"
	cam.fov = 78.0
	cam.near = 0.04
	cam.far = 220.0
	head.add_child(cam)
	cam.current = true
	if HANDS_ENABLED:
		_build_hands()
	yaw = rotation.y
	pitch = -0.06
	head.rotation.x = pitch

func _build_hands() -> void:
	hands = Node3D.new()
	hands.name = "Hands"
	hands.position = Vector3(0.0, -0.02, -0.04)
	cam.add_child(hands)

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.60, 0.445, 0.345)
	skin.emission_enabled = true
	skin.emission = Color(0.105, 0.078, 0.058)
	skin.roughness = 0.80
	skin.metallic = 0.0

	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.205, 0.192, 0.180)
	sleeve.emission_enabled = true
	sleeve.emission = Color(0.050, 0.046, 0.042)
	sleeve.roughness = 0.95

	var cuff := StandardMaterial3D.new()
	cuff.albedo_color = Color(0.24, 0.20, 0.155)
	cuff.roughness = 0.92

	for side in [-1, 1]:
		# forearm rising from the bottom edge of the frame
		var arm := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.040
		cap.height = 0.30
		arm.mesh = cap
		arm.material_override = sleeve
		arm.position = Vector3(0.255 * side, -0.365, -0.44)
		arm.rotation_degrees = Vector3(-38.0, 6.0 * side, 22.0 * side)
		hands.add_child(arm)

		var band := MeshInstance3D.new()
		var band_mesh := CylinderMesh.new()
		band_mesh.top_radius = 0.040
		band_mesh.bottom_radius = 0.042
		band_mesh.height = 0.045
		band.mesh = band_mesh
		band.material_override = cuff
		band.position = Vector3(0.232 * side, -0.300, -0.505)
		band.rotation_degrees = Vector3(-38.0, 6.0 * side, 22.0 * side)
		hands.add_child(band)

		# palm, angled in toward the centre of the view
		var palm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.078, 0.048, 0.115)
		palm.mesh = box
		palm.material_override = skin
		palm.position = Vector3(0.208 * side, -0.245, -0.585)
		palm.rotation_degrees = Vector3(-34.0, 12.0 * side, 16.0 * side)
		hands.add_child(palm)

		var thumb := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.026, 0.030, 0.058)
		thumb.mesh = tb
		thumb.material_override = skin
		thumb.position = Vector3(0.158 * side, -0.258, -0.575)
		thumb.rotation_degrees = Vector3(-40.0, 30.0 * side, 26.0 * side)
		hands.add_child(thumb)

func _build_grip() -> Node3D:
	# A forearm and a hand that actually hold the bail, so the lantern is carried
	# rather than floating in the corner of the frame.
	var grip := Node3D.new()
	grip.name = "Grip"
	cam.add_child(grip)

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.66, 0.50, 0.38)
	skin.emission_enabled = true
	skin.emission = Color(0.30, 0.215, 0.150)
	skin.roughness = 0.78

	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.24, 0.22, 0.20)
	sleeve.emission_enabled = true
	sleeve.emission = Color(0.085, 0.078, 0.068)
	sleeve.roughness = 0.95

	var arm := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.048
	cap.height = 0.34
	arm.mesh = cap
	arm.material_override = sleeve
	arm.position = Vector3(0.360, -0.330, -0.560)
	arm.rotation_degrees = Vector3(-58.0, 4.0, 34.0)
	grip.add_child(arm)

	var wrist := MeshInstance3D.new()
	var wm := CapsuleMesh.new()
	wm.radius = 0.038
	wm.height = 0.12
	wrist.mesh = wm
	wrist.material_override = skin
	wrist.position = Vector3(0.300, -0.215, -0.615)
	wrist.rotation_degrees = Vector3(-46.0, 2.0, 26.0)
	grip.add_child(wrist)

	# fingers curled over the handle
	for i in 3:
		var f := MeshInstance3D.new()
		var fm := CapsuleMesh.new()
		fm.radius = 0.0115
		fm.height = 0.058
		f.mesh = fm
		f.material_override = skin
		f.position = Vector3(0.268 - 0.017 * i, -0.150 - 0.002 * i, -0.616)
		f.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		grip.add_child(f)

	var thumb := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.012
	tm.height = 0.055
	thumb.mesh = tm
	thumb.material_override = skin
	thumb.position = Vector3(0.262, -0.172, -0.660)
	thumb.rotation_degrees = Vector3(-24.0, 0.0, 62.0)
	grip.add_child(thumb)

	# the lantern hangs off the grip, so hiding the arm must hide the arm's
	# meshes and not the grip itself
	var mode := arm_mode()
	if mode == "hand":
		arm.visible = false
	elif mode == "none":
		for c in grip.get_children():
			if c is MeshInstance3D:
				c.visible = false
	return grip


func attach_lantern() -> Node3D:
	# A real lantern in the right hand: brass frame, glass, a bail handle, and the
	# light itself as a child, so wherever the hand points the light goes.
	if lantern:
		return lantern
	lantern = Node3D.new()
	lantern.name = "Lantern"
	var anchor: Node3D = hands if hands else _build_grip()
	anchor.add_child(lantern)
	lantern.position = Vector3(0.235, -0.315, -0.62)

	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.36, 0.25, 0.12)
	brass.metallic = 0.85
	brass.roughness = 0.42

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.86, 0.55)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.78, 0.42)
	glass.emission_energy_multiplier = 4.2
	glass.roughness = 0.15

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.062
	bm.bottom_radius = 0.070
	bm.height = 0.035
	base.mesh = bm
	base.material_override = brass
	base.position = Vector3(0, -0.075, 0)
	lantern.add_child(base)

	var globe := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.052
	gm.bottom_radius = 0.056
	gm.height = 0.125
	globe.mesh = gm
	globe.material_override = glass
	lantern.add_child(globe)

	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.040
	cm.bottom_radius = 0.062
	cm.height = 0.040
	cap.mesh = cm
	cap.material_override = brass
	cap.position = Vector3(0, 0.082, 0)
	lantern.add_child(cap)

	for side in [-1, 1]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.010, 0.135, 0.010)
		post.mesh = pm
		post.material_override = brass
		post.position = Vector3(0.058 * side, 0.004, 0)
		lantern.add_child(post)

	var bail := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.048
	hm.outer_radius = 0.058
	bail.mesh = hm
	bail.material_override = brass
	bail.position = Vector3(0, 0.118, 0)
	bail.rotation_degrees = Vector3(90, 0, 0)
	lantern.add_child(bail)

	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.76, 0.46)
	lantern_light.light_energy = 2.0
	lantern_light.omni_range = 7.5
	lantern_light.omni_attenuation = 2.1
	lantern_light.shadow_enabled = true
	lantern_light.shadow_bias = 0.04
	lantern.add_child(lantern_light)
	return lantern


func set_hands_carrying(on: bool) -> void:
	if hands == null:
		return
	hands.position = Vector3(0.0, -0.02, 0.06) if on else Vector3(0.0, -0.02, -0.04)

func _unhandled_input(event: InputEvent) -> void:
	if not first_person:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0021
		pitch = clampf(pitch - event.relative.y * 0.0021, -1.30, 1.30)
		rotation.y = yaw
		head.rotation.x = pitch

func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	var moving := false
	if not frozen:
		var f := 0.0
		var s := 0.0
		if index == 0:
			if Input.is_key_pressed(KEY_W): f -= 1.0
			if Input.is_key_pressed(KEY_S): f += 1.0
			if Input.is_key_pressed(KEY_A): s -= 1.0
			if Input.is_key_pressed(KEY_D): s += 1.0
		else:
			if Input.is_key_pressed(KEY_UP): f -= 1.0
			if Input.is_key_pressed(KEY_DOWN): f += 1.0
			if Input.is_key_pressed(KEY_LEFT): s -= 1.0
			if Input.is_key_pressed(KEY_RIGHT): s += 1.0
		dir = Vector3(s, 0, f)
		if first_person:
			dir = Basis(Vector3.UP, rotation.y) * dir
		moving = dir.length() > 0.01
	dir = dir.normalized()

	var spd := speed
	if first_person and Input.is_key_pressed(KEY_SHIFT):
		spd = run_speed
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= 25.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()

	if not first_person and moving:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.2)

	if first_person and head:
		var target_bob := 0.0
		if moving and is_on_floor():
			walk_phase += delta * (7.0 if spd < run_speed else 10.0)
			target_bob = sin(walk_phase) * 0.035
		else:
			walk_phase = lerp(walk_phase, 0.0, delta * 4.0)
			target_bob = sin(walk_phase) * 0.02
		head.position.y = lerp(head.position.y, EYE_LOCAL + target_bob, clampf(delta * 12.0, 0.0, 1.0))
		if hands:
			var sway := sin(walk_phase) * 0.012
			hands.position.x = sway
			hands.rotation.z = sin(walk_phase) * 0.02
		if lantern:
			lantern.rotation = Vector3(sin(walk_phase) * 0.13, 0.0, cos(walk_phase) * 0.09)
