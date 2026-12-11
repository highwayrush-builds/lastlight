extends RefCounted
## Salma's hair: one solid sculpted mass in her own polygon language.
## Her model is low-poly with flat facets and a painted atlas, so the hair is
## built the same way: a closed shell of big flat faces that leaves the crown,
## follows the skull down past the jaw, widens to just past the shoulders, and
## breaks into five locks with hard edges and ends cut at an angle. No alpha,
## no cards, no strand texture.
##
## Model space: 1.66 m tall, chin 1.35, crown 1.66, face towards +Z.

const COLS := 30           # columns around the back of the head
const ROWS := 7
const GAP := 50.0          # half-width of the face opening, degrees
const PART := 13.0         # parting, off centre
const THICK := 0.018       # shell thickness
const LOCKS := 5
const LOCK_END := [1.045, 1.175, 1.020, 1.115, 1.070]

const UV_BASE := Vector2(0.046, 0.386)
const UV_SIZE := Vector2(0.028, 0.040)

const SKULL := [
	[1.600, 0.030],
	[1.570, 0.058],
	[1.540, 0.076],
	[1.500, 0.089],
	[1.460, 0.096],
	[1.420, 0.097],
	[1.380, 0.093],
	[1.340, 0.088],
]

static func _skull_r(y: float) -> float:
	if y >= float(SKULL[0][0]):
		return float(SKULL[0][1])
	for i in SKULL.size() - 1:
		var lo: Array = SKULL[i]
		var hi: Array = SKULL[i + 1]
		if y <= float(lo[0]) and y >= float(hi[0]):
			var t: float = (float(lo[0]) - y) / (float(lo[0]) - float(hi[0]))
			return lerpf(float(lo[1]), float(hi[1]), t)
	return float(SKULL[SKULL.size() - 1][1])

static func _rim_y(az: float) -> float:
	var a := absf(az)
	var back := clampf((a - 44.0) / 136.0, 0.0, 1.0)
	return lerpf(1.512, 1.400, back)

## One column of the mass: its azimuth, its lock, the angle its end is cut at.
static func _col_az(i: int) -> float:
	var span := 360.0 - 2.0 * GAP
	return PART + GAP + span * float(i) / float(COLS)

static func _lock_of(i: int) -> int:
	var per := float(COLS) / float(LOCKS)
	return clampi(int(float(i) / per), 0, LOCKS - 1)

static func _lock_frac(i: int) -> float:
	var per := float(COLS) / float(LOCKS)
	return fmod(float(i), per) / per

## radius at a height, with a groove pushed in at each lock boundary
static func _rad(az: float, y: float, lock: int, frac: float) -> float:
	var back := clampf((absf(az) - 44.0) / 136.0, 0.0, 1.0)
	var widen := smoothstep(1.38, 0.98, y) * 0.062
	var p := lerpf(2.0, 4.6, clampf((1.52 - y) / 0.40, 0.0, 1.0))
	var a := deg_to_rad(az)
	var shape: float = 1.0 / pow(pow(absf(sin(a)), p) + pow(absf(cos(a)), p), 1.0 / p)
	var r := (_skull_r(y) * (1.0 + 0.16 * back) + 0.004 + widen) * shape
	r *= 1.0 + 0.10 * sin(a * 0.5 + 1.2)
	r += 0.006 * float(lock % 2)
	var groove := smoothstep(0.10, 0.0, minf(frac, 1.0 - frac))
	r -= 0.017 * groove
	return r

static func _pt(az_deg: float, y: float, r: float) -> Vector3:
	var a := deg_to_rad(az_deg)
	return Vector3(r * sin(a), y, r * cos(a))

static func _uv(az: float, y: float) -> Vector2:
	var u := fmod(absf(az) / 180.0, 1.0)
	var v := clampf((1.60 - y) / 0.60, 0.0, 1.0)
	return UV_BASE + Vector2(u * UV_SIZE.x, v * UV_SIZE.y)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ud); st.add_vertex(d)

static func _model_mat(root: Node3D) -> Material:
	if root == null:
		return null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh != null and m.mesh.get_surface_count() > 0:
			var mat := m.get_active_material(0)
			if mat != null:
				return mat
	return null

static func build(root: Node3D = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out_pts: Array = []
	var in_pts: Array = []
	var uvs: Array = []
	var top: Array = []
	for i in COLS + 1:
		var az := _col_az(i)
		var lock := _lock_of(i)
		var frac := _lock_frac(i)
		var ry := _rim_y(az)
		var endy: float = float(LOCK_END[lock]) + 0.075 * (frac - 0.5)
		top.append([ry, endy, az, lock, frac])
		var col_o: Array = []
		var col_i: Array = []
		var col_uv: Array = []
		for j in ROWS + 1:
			var t := float(j) / float(ROWS)
			var y: float = lerpf(ry, endy, pow(t, 0.92))
			var r := _rad(az, y, lock, frac)
			col_o.append(_pt(az, y, r))
			col_i.append(_pt(az, y, r - THICK))
			col_uv.append(_uv(az, y))
		out_pts.append(col_o)
		in_pts.append(col_i)
		uvs.append(col_uv)
	for i in COLS:
		for j in ROWS:
			var a0: Vector3 = out_pts[i][j]
			var a1: Vector3 = out_pts[i][j + 1]
			var b0: Vector3 = out_pts[i + 1][j]
			var b1: Vector3 = out_pts[i + 1][j + 1]
			var ua: Vector2 = uvs[i][j]
			var ub: Vector2 = uvs[i][j + 1]
			var uc: Vector2 = uvs[i + 1][j + 1]
			var ud: Vector2 = uvs[i + 1][j]
			_quad(st, a0, b0, b1, a1, ua, ud, uc, ub)
			var i0: Vector3 = in_pts[i][j]
			var i1: Vector3 = in_pts[i][j + 1]
			var j0: Vector3 = in_pts[i + 1][j]
			var j1: Vector3 = in_pts[i + 1][j + 1]
			_quad(st, i0, i1, j1, j0, ua, ub, uc, ud)
		# bottom rim, cut at an angle
		var e0: Vector3 = out_pts[i][ROWS]
		var e1: Vector3 = out_pts[i + 1][ROWS]
		var f0: Vector3 = in_pts[i][ROWS]
		var f1: Vector3 = in_pts[i + 1][ROWS]
		_quad(st, e0, f0, f1, e1, uvs[i][ROWS], uvs[i][ROWS], uvs[i + 1][ROWS], uvs[i + 1][ROWS])
	# the two front edges of the opening, closed
	for e in [0, COLS]:
		for j in ROWS:
			var a0: Vector3 = out_pts[e][j]
			var a1: Vector3 = out_pts[e][j + 1]
			var b0: Vector3 = in_pts[e][j]
			var b1: Vector3 = in_pts[e][j + 1]
			_quad(st, a0, a1, b1, b0, uvs[e][j], uvs[e][j + 1], uvs[e][j + 1], uvs[e][j])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Hair"
	mi.mesh = st.commit()
	var mat := _model_mat(root)
	if mat == null:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = Color(0.021, 0.017, 0.014)
		plain.roughness = 0.85
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = plain
	mi.material_override = mat
	return mi

static func attach(root: Node3D) -> void:
	root.add_child(build(root))

static func follow(root: Node3D) -> void:
	var hair: MeshInstance3D = root.get_node_or_null("Hair")
	if hair == null:
		return
	var skel: Skeleton3D = null
	for n in root.find_children("*", "Skeleton3D", true, false):
		skel = n as Skeleton3D
		break
	if skel == null:
		return
	var idx := -1
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i).to_lower()
		if bn.contains("head") and not bn.contains("top"):
			idx = i
			break
	if idx < 0:
		return
	var delta := skel.get_bone_global_pose(idx) * skel.get_bone_global_rest(idx).affine_inverse()
	hair.transform = delta * skel.get_bone_global_rest(idx).affine_inverse() * delta.affine_inverse()
