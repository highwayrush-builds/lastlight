p = "/downloads/coop-source/scripts/player.gd"
s = open(p, encoding="utf-8").read()

if "var lantern" not in s:
    s = s.replace("var walk_phase: float = 0.0", "var walk_phase: float = 0.0\nvar lantern: Node3D = null\nvar lantern_light: OmniLight3D = null")

lantern_fn = '''func attach_lantern() -> Node3D:
	# A real lantern in the right hand: brass frame, glass, a bail handle, and the
	# light itself as a child, so wherever the hand points the light goes.
	if lantern:
		return lantern
	lantern = Node3D.new()
	lantern.name = "Lantern"
	var anchor: Node3D = hands if hands else cam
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
	lantern_light.light_energy = 3.4
	lantern_light.omni_range = 17.0
	lantern_light.omni_attenuation = 1.55
	lantern_light.shadow_enabled = true
	lantern_light.shadow_bias = 0.04
	lantern.add_child(lantern_light)
	return lantern


'''

if "func attach_lantern" not in s:
    s = s.replace("func set_hands_carrying(on: bool) -> void:", lantern_fn + "func set_hands_carrying(on: bool) -> void:", 1)

anchor = "\t\tif hands:\n\t\t\tvar sway := sin(walk_phase) * 0.012\n\t\t\thands.position.x = sway\n\t\t\thands.rotation.z = sin(walk_phase) * 0.02\n"
add = anchor + "\t\tif lantern:\n\t\t\tlantern.rotation = Vector3(sin(walk_phase) * 0.13, 0.0, cos(walk_phase) * 0.09)\n"
if "lantern.rotation" not in s:
    assert anchor in s
    s = s.replace(anchor, add, 1)

open(p, "w", encoding="utf-8").write(s)
print("player.gd patched with lantern")
