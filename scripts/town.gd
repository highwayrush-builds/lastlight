extends RefCounted
## The real places of story one, built as geometry: a fuel store, a gate, a
## station platform, an underpass, a railcar, a workshop street and a forest
## with its own dead generator. Places come from Places so nothing drifts.
##
## Every place is built to be read at night: each one has a key light over the
## thing the beat is about and a softer fill so the far side is not a void.

const Places := preload("res://scripts/places.gd")

static func _mat(col: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

static func _glow(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

static func _solid(parent: Node3D, pos: Vector3, size: Vector3, rot_y: float, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	body.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body

static func _prop(parent: Node3D, pos: Vector3, size: Vector3, rot_y: float, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation.y = rot_y
	parent.add_child(mesh)
	return mesh

static func _cyl(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mesh.mesh = cm
	mesh.material_override = mat
	mesh.position = pos
	parent.add_child(mesh)
	return mesh

static func _lamp(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = pos
	parent.add_child(l)
	return l

static func _bulb(parent: Node3D, pos: Vector3, col: Color, size := 0.3) -> void:
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	mesh.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lantern_flicker.gdshader")
	mesh.material_override = m
	mesh.position = pos
	parent.add_child(mesh)

static func _street_lamp(parent: Node3D, pos: Vector3, ang: float) -> void:
	var post := _mat(Color(0.18, 0.18, 0.19), 0.7, 0.6)
	var iron := _mat(Color(0.10, 0.10, 0.11), 0.62, 0.7)
	# a base, so the post stands on the ground instead of floating over it
	_cyl(parent, pos + Vector3(0.0, 0.16, 0.0), 0.30, 0.32, iron)
	_cyl(parent, pos + Vector3(0.0, 0.42, 0.0), 0.20, 0.24, iron)
	_cyl(parent, pos + Vector3(0.0, 2.1, 0.0), 0.09, 4.2, post)
	# the head is a dark hood with a warm lens under it, not a white bar
	_prop(parent, pos + Vector3(0.0, 4.15, 0.0), Vector3(0.62, 0.14, 0.44), ang, iron)
	_prop(parent, pos + Vector3(0.0, 4.05, 0.0), Vector3(0.46, 0.05, 0.30), ang, _glow(Color(1.0, 0.72, 0.40), 1.4))
	_bulb(parent, pos + Vector3(0.0, 3.98, 0.0), Color(1.0, 0.72, 0.42), 0.09)
	_lamp(parent, pos + Vector3(0.0, 3.9, 0.0), Color(1.0, 0.78, 0.50), 3.8, 18.0)

## A standing man, roughly 1.8 m, built from primitives. The head is its own
## node called "head" so the story can stop rendering a face while he talks.
static func _human(parent: Node3D, pos: Vector3, face_deg: float, coat: Color, skin: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(face_deg)
	parent.add_child(root)
	for side: float in [-1.0, 1.0]:
		_cyl(root, Vector3(0.105 * side, 0.42, 0.0), 0.072, 0.84, _mat(coat.darkened(0.35), 0.92))
	var body := _cyl(root, Vector3(0.0, 1.14, 0.0), 0.25, 0.74, _mat(coat, 0.92))
	body.name = "coat"
	for side: float in [-1.0, 1.0]:
		var arm := _cyl(root, Vector3(0.29 * side, 1.10, 0.0), 0.060, 0.62, _mat(coat.darkened(0.18), 0.92))
		arm.rotation_degrees = Vector3(0.0, 0.0, 5.0 * side)
	_cyl(root, Vector3(0.0, 1.52, 0.0), 0.052, 0.10, _mat(skin, 0.8))
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.113
	hs.height = 0.255
	head.mesh = hs
	head.material_override = _mat(skin, 0.75)
	head.position = Vector3(0.0, 1.645, 0.0)
	head.name = "head"
	root.add_child(head)
	_cyl(root, Vector3(0.0, 1.745, 0.0), 0.128, 0.032, _mat(coat.darkened(0.45), 0.85))
	_prop(root, Vector3(0.0, 1.735, -0.10), Vector3(0.19, 0.02, 0.12), 0.0, _mat(coat.darkened(0.45), 0.85))
	return root

static func build(parent: Node3D) -> void:
	_yard(parent)
	_road(parent)
	_fuel_store(parent)
	_gate(parent)
	_station(parent)
	_underpass(parent)
	_carriage(parent)
	_workshop_street(parent)
	_forest(parent)


# --------------------------------------------------------------------- yard
## The yard the night starts in: a walled square with one way out onto the road.
## Without it the first thing the player sees is an empty field, and the road
## out of it is the only cue for where the story goes.
static func _yard(parent: Node3D) -> void:
	var p := Places.YARD
	var wall := _mat(Color(0.29, 0.28, 0.26), 0.93)
	var cap := _mat(Color(0.36, 0.35, 0.32), 0.9)
	var rust := _mat(Color(0.32, 0.20, 0.13), 0.88, 0.2)
	var drum := _mat(Color(0.22, 0.26, 0.24), 0.75, 0.35)
	# three sides closed, the north side open where the road leaves
	_solid(parent, p + Vector3(0.0, 1.2, -6.0), Vector3(12.0, 2.4, 0.4), 0.0, wall)
	_solid(parent, p + Vector3(6.0, 1.2, 0.0), Vector3(0.4, 2.4, 12.0), 0.0, wall)
	_solid(parent, p + Vector3(-6.0, 1.2, 0.0), Vector3(0.4, 2.4, 12.0), 0.0, wall)
	_solid(parent, p + Vector3(-5.25, 1.2, 4.0), Vector3(1.5, 2.4, 0.4), 0.0, wall)
	_solid(parent, p + Vector3(3.25, 1.2, 4.0), Vector3(5.5, 2.4, 0.4), 0.0, wall)
	for seg: Vector3 in [Vector3(0.0, 2.42, -6.0), Vector3(6.0, 2.42, 0.0), Vector3(-6.0, 2.42, 0.0)]:
		_prop(parent, p + seg, Vector3(12.4 if absf(seg.z) > 1.0 else 0.6, 0.12, 0.6 if absf(seg.z) > 1.0 else 12.4), 0.0, cap)
	# a lamp over the gap, so the way out is the brightest thing in the yard
	_cyl(parent, p + Vector3(-2.0, 1.6, 3.5), 0.07, 3.2, _mat(Color(0.18, 0.18, 0.19), 0.7, 0.6))
	_bulb(parent, p + Vector3(-2.0, 3.25, 3.5), Color(1.0, 0.84, 0.58), 0.12)
	_lamp(parent, p + Vector3(-2.0, 3.1, 3.5), Color(1.0, 0.82, 0.55), 3.0, 13.0)
	# the yard's own furniture: drums, a tank, a stack of crates
	for i in 3:
		_cyl(parent, p + Vector3(4.3 + float(i) * 0.75, 0.44, -3.6 - float(i % 2) * 0.7), 0.34, 0.88, drum)
		_cyl(parent, p + Vector3(4.3 + float(i) * 0.75, 0.90, -3.6 - float(i % 2) * 0.7), 0.35, 0.06, rust)
	_cyl(parent, p + Vector3(-4.3, 1.25, -3.9), 1.15, 2.5, _mat(Color(0.25, 0.26, 0.25), 0.8, 0.4))
	_cyl(parent, p + Vector3(-4.3, 2.55, -3.9), 0.45, 0.22, _mat(Color(0.20, 0.21, 0.21), 0.7, 0.5))
	_prop(parent, p + Vector3(1.6, 0.35, -4.6), Vector3(1.1, 0.7, 0.9), 8.0, _mat(Color(0.33, 0.25, 0.17), 0.92))
	_prop(parent, p + Vector3(1.75, 1.02, -4.5), Vector3(0.9, 0.6, 0.8), -12.0, _mat(Color(0.30, 0.23, 0.16), 0.92))
	# the yard lamp's pool, and a soft moon fill so the walls are not black slabs
	_lamp(parent, p + Vector3(0.0, 2.6, -2.0), Color(0.66, 0.74, 0.94), 1.4, 14.0)

# ------------------------------------------------------------------ the road
static func _road(parent: Node3D) -> void:
	var asphalt := _mat(Color(0.10, 0.10, 0.105), 0.95)
	var kerb := _mat(Color(0.34, 0.33, 0.31), 0.9)
	var route: Array = Places.ROUTE
	for i in range(route.size() - 1):
		var a: Vector3 = route[i]
		var b: Vector3 = route[i + 1]
		var mid := (a + b) * 0.5
		var d := b - a
		var len := d.length()
		var ang := atan2(d.x, d.z)
		_prop(parent, Vector3(mid.x, 0.02, mid.z), Vector3(4.6, 0.04, len + 1.6), ang, asphalt)
		# kerbs keep the road readable in the dark
		var side := Vector3(cos(ang), 0.0, -sin(ang)) * 2.5
		_prop(parent, Vector3(mid.x + side.x, 0.09, mid.z + side.z), Vector3(0.3, 0.18, len + 1.6), ang, kerb)
		_prop(parent, Vector3(mid.x - side.x, 0.09, mid.z - side.z), Vector3(0.3, 0.18, len + 1.6), ang, kerb)
	# a lamp every eight metres along the whole walk, not only at the turns: the
	# road is the only thing joining the places, so it has to be a lit path
	var acc := 0.0
	var next_lamp := 5.0
	for i in range(route.size() - 1):
		var a: Vector3 = route[i]
		var b: Vector3 = route[i + 1]
		var seg := b - a
		var len := seg.length()
		if len < 0.01:
			continue
		var ang := atan2(seg.x, seg.z)
		var side := Vector3(cos(ang), 0.0, -sin(ang)) * 2.9
		while next_lamp <= acc + len:
			var t: float = (next_lamp - acc) / len
			var at := a.lerp(b, t)
			_street_lamp(parent, Vector3(at.x + side.x, 0.0, at.z + side.z), ang)
			next_lamp += 8.0
		acc += len

# --------------------------------------------------------------- fuel store
static func _fuel_store(parent: Node3D) -> void:
	var p := Places.FUEL
	var shed := _mat(Color(0.27, 0.25, 0.21), 0.85)
	var roof := _mat(Color(0.26, 0.25, 0.23), 0.8)
	var back := _solid(parent, p + Vector3(0.0, 1.7, -4.2), Vector3(11.0, 3.4, 0.5), 0.0, shed)
	back.name = "fuel_back"
	_solid(parent, p + Vector3(-5.2, 1.7, -1.0), Vector3(0.5, 3.4, 6.4), 0.0, shed)
	_solid(parent, p + Vector3(5.2, 1.7, -1.0), Vector3(0.5, 3.4, 6.4), 0.0, shed)
	_prop(parent, p + Vector3(0.0, 3.5, -1.2), Vector3(11.4, 0.3, 7.0), 0.0, roof)
	# the counter he leans on, and the shelf of cans
	_solid(parent, p + Vector3(-2.4, 0.55, -1.6), Vector3(4.2, 1.1, 0.8), 0.0, _mat(Color(0.40, 0.32, 0.24), 0.85))
	_prop(parent, p + Vector3(2.2, 1.9, -3.4), Vector3(5.0, 0.15, 0.9), 0.0, _mat(Color(0.30, 0.28, 0.25), 0.8))
	for i in 5:
		_cyl(parent, p + Vector3(0.4 + float(i) * 0.9, 2.15, -3.4), 0.32, 0.55, _mat(Color(0.46, 0.22, 0.15), 0.7, 0.3))
	_petrol_bottles(parent, p)
	# the store's own lights: one over the counter, one on the front so the crate
	# outside is not a silhouette
	_bulb(parent, p + Vector3(0.0, 2.9, -1.4), Color(1.0, 0.82, 0.55), 0.16)
	_lamp(parent, p + Vector3(0.0, 2.7, -1.4), Color(1.0, 0.80, 0.52), 2.2, 10.0)
	_lamp(parent, p + Vector3(0.0, 2.5, 2.6), Color(1.0, 0.78, 0.50), 1.5, 9.0)

## The two bottles of petrol on a crate at the front: the thing the whole night
## is about. Bright red plastic cans with a handle, a spout and a label, under
## their own lamp, with the word on the crate so there is nothing to guess.
static func _petrol_bottles(parent: Node3D, p: Vector3) -> void:
	var crate := _solid(parent, p + Vector3(0.0, 0.26, 2.3), Vector3(2.3, 0.52, 1.15), 0.0,
		_mat(Color(0.34, 0.25, 0.16), 0.92))
	crate.name = "fuel_crate"
	# planks on the crate face, so it reads as wood and not a box
	for i in 3:
		_prop(parent, p + Vector3(0.0, 0.10 + float(i) * 0.17, 2.885), Vector3(2.3, 0.02, 0.02), 0.0,
			_mat(Color(0.22, 0.16, 0.10), 0.95))
	var red := _mat(Color(0.78, 0.09, 0.05), 0.30, 0.0)
	var dark := _mat(Color(0.13, 0.13, 0.14), 0.45, 0.7)
	var label := _glow(Color(0.97, 0.94, 0.86), 0.55)
	for i in 2:
		var bx: float = -0.52 + float(i) * 1.04
		var at := p + Vector3(bx, 0.52, 2.3)
		# the can: body, a shoulder, a handle over the top and a spout at the corner
		_prop(parent, at + Vector3(0.0, 0.30, 0.0), Vector3(0.40, 0.60, 0.24), 0.0, red)
		_prop(parent, at + Vector3(0.0, 0.615, 0.0), Vector3(0.34, 0.05, 0.20), 0.0, red)
		_prop(parent, at + Vector3(0.0, 0.66, 0.0), Vector3(0.26, 0.045, 0.055), 0.0, red)
		for sx: float in [-1.0, 1.0]:
			_prop(parent, at + Vector3(0.12 * sx, 0.645, 0.0), Vector3(0.045, 0.055, 0.055), 0.0, red)
		var spout := _cyl(parent, at + Vector3(0.13, 0.70, 0.0), 0.045, 0.10, dark)
		spout.rotation_degrees = Vector3(0.0, 0.0, -18.0)
		_cyl(parent, at + Vector3(-0.14, 0.655, 0.0), 0.05, 0.06, dark)
		# the label on the front face, and a white cap of paper on the shoulder
		_prop(parent, at + Vector3(0.0, 0.34, 0.125), Vector3(0.30, 0.26, 0.012), 0.0, label)
		_prop(parent, at + Vector3(0.0, 0.34, 0.133), Vector3(0.20, 0.045, 0.010), 0.0, _glow(Color(0.78, 0.09, 0.05), 0.8))
	# the word, standing over the crate, lit from below by the lamp
	var sign_post := _cyl(parent, p + Vector3(1.35, 1.05, 2.35), 0.035, 2.1, _mat(Color(0.20, 0.19, 0.18), 0.7, 0.6))
	sign_post.name = "fuel_sign_post"
	var board := _prop(parent, p + Vector3(1.35, 1.95, 2.35), Vector3(0.95, 0.42, 0.05), 0.0, _mat(Color(0.10, 0.10, 0.10), 0.8))
	board.name = "fuel_sign_board"
	var txt := Label3D.new()
	txt.text = "بنزين"
	txt.font = load("res://assets/fonts/Cairo.ttf")
	txt.font_size = 96
	txt.pixel_size = 0.0034
	txt.modulate = Color(1.0, 0.82, 0.42)
	txt.outline_size = 0
	txt.position = p + Vector3(1.35, 1.95, 2.395)
	parent.add_child(txt)
	# one lamp on the bottles themselves: warm, close, and shadowless so both
	# cans and their labels are lit from the front
	_lamp(parent, p + Vector3(0.0, 1.75, 3.5), Color(1.0, 0.80, 0.50), 2.8, 6.0)

# --------------------------------------------------------------------- gate
static func _gate(parent: Node3D) -> void:
	var p := Places.GATE
	var stone := _mat(Color(0.30, 0.29, 0.26), 0.92)
	_solid(parent, p + Vector3(-3.6, 2.1, 0.0), Vector3(0.7, 4.2, 0.9), 0.0, stone)
	_solid(parent, p + Vector3(3.6, 2.1, 0.0), Vector3(0.7, 4.2, 0.9), 0.0, stone)
	_prop(parent, p + Vector3(0.0, 4.25, 0.0), Vector3(8.0, 0.35, 1.1), 0.0, stone)
	# a hand lamp on the right post: the only light between the yard and the station
	_bulb(parent, p + Vector3(3.6, 3.9, 0.5), Color(1.0, 0.86, 0.62), 0.14)
	_lamp(parent, p + Vector3(3.6, 3.8, 0.5), Color(1.0, 0.84, 0.58), 3.0, 14.0)

	# The man who is waiting at the gate all night: the one Younes met at the
	# door, who bought the fuel and came to collect it. He is real geometry in
	# the world from the first frame, and he stands aside of the road.
	var man := _human(parent, p + Vector3(2.75, 0.0, -0.95), 8.0,
		Color(0.20, 0.20, 0.17), Color(0.55, 0.42, 0.32))
	man.name = "stranger"
	# the lamp he waits in, standing on the kerb by his feet
	_cyl(parent, p + Vector3(3.30, 0.13, -1.55), 0.11, 0.26, _mat(Color(0.24, 0.23, 0.21), 0.7, 0.5))
	_bulb(parent, p + Vector3(3.30, 0.33, -1.55), Color(1.0, 0.86, 0.60), 0.075)
	_lamp(parent, p + Vector3(3.30, 0.50, -1.55), Color(1.0, 0.80, 0.52), 2.8, 8.0)

	# The sale receipt, dropped on the step by the post where the two men met.
	# It is on the ground for the whole night; only the last beat asks for it.
	_solid(parent, p + Vector3(1.75, 0.11, -0.85), Vector3(0.75, 0.22, 0.55), 0.0, stone)
	var paper := _prop(parent, p + Vector3(1.75, 0.235, -0.82), Vector3(0.28, 0.006, 0.36), 16.0,
		_mat(Color(0.93, 0.91, 0.85), 0.85))
	paper.name = "receipt"
	_prop(parent, p + Vector3(1.82, 0.230, -0.74), Vector3(0.24, 0.005, 0.30), -13.0,
		_mat(Color(0.87, 0.85, 0.79), 0.9))

# ------------------------------------------------------------------ station
static func _station(parent: Node3D) -> void:
	var p := Places.STATION
	var slab := _mat(Color(0.34, 0.33, 0.30), 0.9)
	var steel := _mat(Color(0.22, 0.23, 0.25), 0.6, 0.7)
	# the platform the train is waited on
	_solid(parent, p + Vector3(0.0, 0.18, 0.0), Vector3(22.0, 0.36, 7.0), 0.0, slab)
	# canopy: four pillars and a flat roof, open to the track
	for x: float in [-8.0, -3.0, 2.0, 7.0]:
		_cyl(parent, p + Vector3(x, 1.7, -2.6), 0.14, 3.4, steel)
	_prop(parent, p + Vector3(0.0, 3.5, -1.6), Vector3(21.0, 0.22, 6.4), 0.0, _mat(Color(0.20, 0.21, 0.23), 0.7, 0.5))
	# bench, the ticket machine, the board that tells you nothing
	_solid(parent, p + Vector3(-5.0, 0.62, -2.0), Vector3(2.6, 0.12, 0.6), 0.0, _mat(Color(0.36, 0.27, 0.19), 0.85))
	_solid(parent, p + Vector3(-5.0, 0.34, -2.0), Vector3(0.3, 0.68, 0.5), 0.0, steel)
	var t := Places.TICKET
	_solid(parent, t + Vector3(0.0, 0.95, 0.0), Vector3(0.9, 1.9, 0.7), 0.0, steel)
	_prop(parent, t + Vector3(0.0, 1.25, -0.37), Vector3(0.6, 0.4, 0.04), 0.0, _glow(Color(0.35, 0.62, 0.85), 1.2))
	_prop(parent, p + Vector3(4.0, 2.35, -2.55), Vector3(3.0, 1.1, 0.12), 0.0, _mat(Color(0.12, 0.13, 0.14), 0.7))
	# the track: two rails and sleepers running past the platform
	var rail := _mat(Color(0.38, 0.38, 0.40), 0.45, 0.9)
	for z: float in [3.6, 4.9]:
		_prop(parent, p + Vector3(0.0, 0.14, z), Vector3(30.0, 0.14, 0.16), 0.0, rail)
	for i in 14:
		_prop(parent, p + Vector3(-14.0 + float(i) * 2.2, 0.06, 4.25), Vector3(0.5, 0.12, 2.4), 0.0, _mat(Color(0.24, 0.21, 0.18), 0.95))
	# one working lamp over the platform, and a second at the far end of the canopy
	_bulb(parent, p + Vector3(-1.0, 3.25, -1.0), Color(1.0, 0.88, 0.66), 0.2)
	_lamp(parent, p + Vector3(-1.0, 3.1, -1.0), Color(1.0, 0.86, 0.62), 3.4, 15.0)
	_lamp(parent, p + Vector3(6.0, 3.1, -1.0), Color(1.0, 0.84, 0.60), 2.4, 13.0)

# ---------------------------------------------------------------- underpass
static func _underpass(parent: Node3D) -> void:
	var p := Places.UNDERPASS
	var con := _mat(Color(0.30, 0.30, 0.29), 0.95)
	# a road that dips under a bridge: walls either side, a lid over the middle
	_solid(parent, p + Vector3(-4.0, 1.5, 0.0), Vector3(0.6, 3.0, 12.0), 0.0, con)
	_solid(parent, p + Vector3(4.0, 1.5, 0.0), Vector3(0.6, 3.0, 12.0), 0.0, con)
	_prop(parent, p + Vector3(0.0, 4.1, 0.0), Vector3(9.0, 0.9, 5.0), 0.0, con)
	for x: float in [-3.4, 3.4]:
		_solid(parent, p + Vector3(x, 2.0, -2.0), Vector3(0.7, 4.0, 0.7), 0.0, con)
		_solid(parent, p + Vector3(x, 2.0, 2.0), Vector3(0.7, 4.0, 0.7), 0.0, con)
	# one failing strip light under the lid: it has to be seen to fail, so the
	# concrete around it is still lit
	_prop(parent, p + Vector3(0.0, 3.6, 0.0), Vector3(3.6, 0.08, 0.3), 0.0, _glow(Color(0.72, 0.80, 0.88), 1.1))
	_lamp(parent, p + Vector3(0.0, 3.4, 0.0), Color(0.74, 0.82, 0.94), 2.6, 11.0)
	_lamp(parent, p + Vector3(0.0, 2.2, 4.5), Color(0.80, 0.86, 0.96), 1.6, 9.0)

# ----------------------------------------------------------------- carriage
static func _carriage(parent: Node3D) -> void:
	var p := Places.CARRIAGE
	var shell := _mat(Color(0.26, 0.29, 0.30), 0.7, 0.4)
	var floor_mat := _mat(Color(0.19, 0.18, 0.17), 0.9)
	var seat := _mat(Color(0.34, 0.19, 0.17), 0.85)
	# a railcar body with the doors open: floor, sides, roof, seats
	_solid(parent, p + Vector3(0.0, 0.06, 0.0), Vector3(5.2, 0.12, 13.0), 0.0, floor_mat)
	for x: float in [-2.5, 2.5]:
		_solid(parent, p + Vector3(x, 1.3, 0.0), Vector3(0.16, 2.6, 13.0), 0.0, shell)
	_prop(parent, p + Vector3(0.0, 2.7, 0.0), Vector3(5.4, 0.18, 13.2), 0.0, shell)
	# ends, with a gap on the near side to walk in through
	_solid(parent, p + Vector3(0.0, 1.3, 6.5), Vector3(5.2, 2.6, 0.16), 0.0, shell)
	_solid(parent, p + Vector3(-1.9, 1.3, -6.5), Vector3(1.4, 2.6, 0.16), 0.0, shell)
	_solid(parent, p + Vector3(1.9, 1.3, -6.5), Vector3(1.4, 2.6, 0.16), 0.0, shell)
	# two facing benches, the length of the car
	for i in 4:
		var z := -4.6 + float(i) * 3.1
		_solid(parent, p + Vector3(-1.85, 0.55, z), Vector3(1.1, 0.35, 2.2), 0.0, seat)
		_solid(parent, p + Vector3(1.85, 0.55, z), Vector3(1.1, 0.35, 2.2), 0.0, seat)
	# hanging handles and a strip light down the middle
	for i in 5:
		_prop(parent, p + Vector3(0.0, 2.35, -5.0 + float(i) * 2.5), Vector3(0.05, 0.5, 0.05), 0.0, _mat(Color(0.5, 0.5, 0.52), 0.5, 0.8))
	_prop(parent, p + Vector3(0.0, 2.58, 0.0), Vector3(0.3, 0.06, 9.0), 0.0, _glow(Color(0.80, 0.86, 0.92), 0.9))
	_lamp(parent, p + Vector3(0.0, 2.4, -3.0), Color(0.82, 0.87, 0.95), 2.6, 12.0)
	_lamp(parent, p + Vector3(0.0, 2.4, 3.5), Color(0.82, 0.87, 0.95), 2.2, 11.0)
	# the wheels and the bogies underneath, seen from the platform
	for z: float in [-4.0, 4.0]:
		for x: float in [-2.6, 2.6]:
			_cyl(parent, p + Vector3(x, 0.45, z), 0.45, 0.3, _mat(Color(0.20, 0.20, 0.21), 0.6, 0.8))

# --------------------------------------------------------- workshop street
static func _workshop_street(parent: Node3D) -> void:
	var p := Places.SHOP
	var wall := _mat(Color(0.31, 0.28, 0.25), 0.92)
	var shutter := _mat(Color(0.27, 0.29, 0.30), 0.7, 0.5)
	# facades both sides of a street that runs east to west
	for side: float in [-1.0, 1.0]:
		var z := p.z + side * 4.6
		_solid(parent, Vector3(p.x, 3.0, z), Vector3(20.0, 6.0, 0.5), 0.0, wall)
		for i in 4:
			var x := p.x - 7.5 + float(i) * 5.0
			# windows, dark and one lit
			var lit: bool = i == 2 and side < 0.0
			_prop(parent, Vector3(x, 3.4, z - side * 0.3), Vector3(1.5, 1.7, 0.08), 0.0,
				_glow(Color(0.95, 0.78, 0.50), 1.4) if lit else _mat(Color(0.08, 0.09, 0.10), 0.6))
	# the workshop itself: a shutter, a sign over it, a bench outside
	var front := p.z - 4.6
	_prop(parent, Vector3(p.x, 1.7, front + 0.3), Vector3(4.4, 3.2, 0.1), 0.0, shutter)
	_prop(parent, Vector3(p.x, 3.7, front + 0.3), Vector3(4.8, 0.9, 0.12), 0.0, _mat(Color(0.18, 0.17, 0.15), 0.8))
	_solid(parent, Vector3(p.x - 3.2, 0.5, front + 0.9), Vector3(1.8, 0.14, 0.6), 0.0, _mat(Color(0.37, 0.28, 0.20), 0.85))
	# lamps: one over the shutter, one down the street so the far end is not black
	_bulb(parent, Vector3(p.x, 4.0, front + 0.6), Color(1.0, 0.84, 0.56), 0.16)
	_lamp(parent, Vector3(p.x, 3.9, front + 0.8), Color(1.0, 0.82, 0.54), 3.2, 14.0)
	_lamp(parent, Vector3(p.x - 6.5, 3.6, p.z), Color(1.0, 0.80, 0.52), 2.4, 13.0)
	_lamp(parent, Vector3(p.x + 6.5, 3.6, p.z), Color(1.0, 0.80, 0.52), 2.4, 13.0)

# ------------------------------------------------------------------ forest
static func _forest(parent: Node3D) -> void:
	var p := Places.FOREST
	var bark := _mat(Color(0.23, 0.19, 0.16), 0.95)
	var leaf := _mat(Color(0.13, 0.20, 0.15), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261211
	for i in 26:
		var a := rng.randf() * TAU
		var r := 4.5 + rng.randf() * 15.0
		var pos := Vector3(p.x + cos(a) * r, 0.0, p.z + sin(a) * r)
		if pos.distance_to(Places.FOREST_GEN) < 4.0:
			continue
		var h := rng.randf_range(4.5, 8.5)
		var trunk := _cyl(parent, pos + Vector3(0.0, h * 0.32, 0.0), rng.randf_range(0.16, 0.26), h * 0.64, bark)
		trunk.name = "tree"
		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(1.6, 2.6)
		sm.height = sm.radius * 2.4
		crown.mesh = sm
		crown.material_override = leaf
		crown.position = pos + Vector3(0.0, h * 0.72, 0.0)
		parent.add_child(crown)
	# the second generator: the one that has been dead for years
	var g := Places.FOREST_GEN
	_cyl(parent, g + Vector3(0.0, 1.1, 0.0), 1.5, 2.2, _mat(Color(0.30, 0.20, 0.15), 0.95))
	_cyl(parent, g + Vector3(0.0, 2.3, 0.0), 0.35, 0.5, _mat(Color(0.22, 0.22, 0.23), 0.7, 0.6))
	_solid(parent, g + Vector3(0.0, 0.08, 0.0), Vector3(4.0, 0.16, 4.0), 0.0, _mat(Color(0.27, 0.25, 0.22), 0.95))
	# the moon's own pool over the dead machine, so the clearing can be read
	_lamp(parent, g + Vector3(0.0, 2.8, 0.0), Color(0.62, 0.74, 0.96), 2.2, 12.0)
	_lamp(parent, p + Vector3(0.0, 3.2, -6.0), Color(0.60, 0.72, 0.95), 1.8, 16.0)
