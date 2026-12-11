p = "/downloads/coop-source/scripts/player.gd"
s = open(p, encoding="utf-8").read()

old = """	var anchor: Node3D = hands if hands else cam
	anchor.add_child(lantern)
	lantern.position = Vector3(0.235, -0.315, -0.62)"""
new = """	var anchor: Node3D = hands if hands else _build_grip()
	anchor.add_child(lantern)
	lantern.position = Vector3(0.235, -0.315, -0.62)"""
assert old in s
s = s.replace(old, new, 1)

grip_fn = '''func _build_grip() -> Node3D:
	# A forearm and a hand that actually hold the bail, so the lantern is carried
	# rather than floating in the corner of the frame.
	var grip := Node3D.new()
	grip.name = "Grip"
	cam.add_child(grip)

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.58, 0.43, 0.33)
	skin.emission_enabled = true
	skin.emission = Color(0.10, 0.072, 0.052)
	skin.roughness = 0.82

	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.19, 0.18, 0.17)
	sleeve.emission_enabled = true
	sleeve.emission = Color(0.045, 0.042, 0.038)
	sleeve.roughness = 0.95

	var arm := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.048
	cap.height = 0.34
	arm.mesh = cap
	arm.material_override = sleeve
	arm.position = Vector3(0.285, -0.40, -0.50)
	arm.rotation_degrees = Vector3(-44.0, 8.0, 26.0)
	grip.add_child(arm)

	var wrist := MeshInstance3D.new()
	var wm := CapsuleMesh.new()
	wm.radius = 0.038
	wm.height = 0.12
	wrist.mesh = wm
	wrist.material_override = skin
	wrist.position = Vector3(0.247, -0.323, -0.615)
	wrist.rotation_degrees = Vector3(-40.0, 6.0, 18.0)
	grip.add_child(wrist)

	# fingers curled over the handle
	for i in 3:
		var f := MeshInstance3D.new()
		var fm := CapsuleMesh.new()
		fm.radius = 0.0115
		fm.height = 0.058
		f.mesh = fm
		f.material_override = skin
		f.position = Vector3(0.246 - 0.004 * i, -0.243 + 0.006 * i, -0.632 - 0.004 * i)
		f.rotation_degrees = Vector3(-8.0, 0.0, 92.0)
		grip.add_child(f)

	var thumb := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.012
	tm.height = 0.055
	thumb.mesh = tm
	thumb.material_override = skin
	thumb.position = Vector3(0.212, -0.262, -0.628)
	thumb.rotation_degrees = Vector3(-20.0, 0.0, 70.0)
	grip.add_child(thumb)
	return grip


'''
if "func _build_grip" not in s:
    s = s.replace("func attach_lantern() -> Node3D:", grip_fn + "func attach_lantern() -> Node3D:", 1)

open(p, "w", encoding="utf-8").write(s)
print("grip added")
