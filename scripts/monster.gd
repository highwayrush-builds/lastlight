extends CharacterBody3D
class_name Monster

# Design by Claude Haiku 5.5 (duck.ai), Dec 10 2026, in answer to the monster
# round question. The chat hit its length limit mid-answer, so the bodies of the
# small helpers below are mine, written to match the fragments the model did
# send (its _desired_velocity, _update_state and ring rule are reproduced as it
# wrote them). Every API here is checked against Godot 4.7: CharacterBody3D,
# move_and_slide(), CapsuleMesh, SphereMesh, StandardMaterial3D.

# ---------------------------------------------------------------------------
# STATE MACHINE
#   STALK   : target is in the dark but far away. Approach slowly, and the
#             light-ring rule makes it slide along the edge of the light.
#   CHARGE  : target is scented (anywhere) or within CHARGE_RANGE in the dark.
#             Fast approach. Only charge state may enter the lit ring, and only
#             when the target is scented.
#   RECOIL  : timed back-off. Entered when the light catches the monster
#             (inside the ring without permission), when a lantern repels it,
#             or after it touches a player.
#   CIRCLE  : hold a ring just outside the lit disc and slide around it.

enum State { STALK, CHARGE, RECOIL, CIRCLE }

const SPEED := 2.4
const CHARGE_RANGE := 9.0
const LIGHT_MARGIN := 0.9
const CIRCLE_EXTRA := 1.4
const CIRCLE_TIME := 3.5
const LIGHT_RECOIL_TIME := 1.2
const TOUCH_RECOIL_TIME := 1.6
const TOUCH_RANGE := 1.5
# Recoil is an impulse, not a held speed: a hard snap that decays, so the
# creature travels about a metre and a half and settles instead of bolting at
# a constant ten metres a second, which reads as teleporting.
const RECOIL_SNAP := 6.5
const RECOIL_DECAY := 3.0
const RECOIL_RECOVERY := 0.35
const GRAVITY := 18.0

var _state: int = State.STALK
var _timer: float = 0.0
var _spin: float = 1.0
var _light_pos: Vector3 = Vector3.ZERO
var _light_r: float = 10.0
var _recoil_dir: Vector3 = Vector3.FORWARD
var _may_enter_now: bool = false
var _speed_scale: float = 1.0
var _recoil_speed: float = 0.0
var _recoil_age: float = 0.0
var _recoil_lock: float = 0.0
var model_scale: float = 0.3996
var _skel: Skeleton3D
# 0 = the full pass, 1 = head only, 2 = legs only, 3 = rotations only.
# Test hook for isolating which change inflates the figure.
var prop_mode: int = 0
var _scale_root: Node3D
const MODEL_PATH := "res://assets/cand/Male_Casual.glb"
const USE_MODEL := true

var model_path: String = MODEL_PATH
var frozen_pose: bool = false
var _model: Node3D
var _anim: AnimationPlayer
var _eye_mat: StandardMaterial3D
var _body_mat: ShaderMaterial
var _skin_mat: StandardMaterial3D
var _body_mesh: CapsuleMesh
var _eye_mesh: SphereMesh

func _ready() -> void:
	_spin = 1.0 if randf() > 0.5 else -1.0

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = load("res://shaders/monster_body.gdshader")

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.02, 0.03, 0.04)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.50, 0.85, 1.0)
	_eye_mat.emission_energy_multiplier = 2.4

	# wet, tighter specular only on face and hands so the edge catches the lamp
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = Color(0.075, 0.070, 0.066)
	_skin_mat.roughness = 0.30
	_skin_mat.metallic = 0.18

	var rig := Node3D.new()
	rig.name = "Rig"
	rig.rotation_degrees = Vector3(0.0, 180.0, 0.0)  # glb faces +Z, we face -Z
	add_child(rig)

	if USE_MODEL and ResourceLoader.exists(model_path):
		# the gobkit rigs are authored at a scale that fights the node scale, so
		# the model goes inside a wrapper and the wrapper carries the size
		_scale_root = Node3D.new()
		_scale_root.name = "ScaleRoot"
		rig.add_child(_scale_root)
		_model = load(model_path).instantiate()
		_scale_root.add_child(_model)
		# strip it to a silhouette: one dark rim material, no texture, no face
		_strip_materials(_model)
		# every gobkit pack is authored at its own scale. The Cashier glb comes
		# out around a centimetre tall; this is hand-set to about 2.05 m, with a
		# 6% vertical stretch so it stands taller than the player.
		_scale_root.scale = Vector3(model_scale, model_scale * 1.06, model_scale)
		_skel = _model.find_child("Skeleton3D", true, false)
		_apply_proportions()
		_anim = _model.find_child("AnimationPlayer", true, false)
		if _anim != null:
			var pick := ""
			for c in _anim.get_animation_list():
				var lc := String(c).to_lower()
				if lc == "walk":
					pick = String(c)
					break
				if pick == "" and lc.ends_with("walk"):
					pick = String(c)
			if pick != "":
				_anim.play(pick)
	else:
		var torso := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.54, 0.88, 0.40)
		torso.mesh = tbox
		torso.material_override = _body_mat
		torso.position = Vector3(0.0, 1.10, 0.0)
		rig.add_child(torso)
		var head := MeshInstance3D.new()
		var hsphere := SphereMesh.new()
		hsphere.radius = 0.19
		hsphere.height = 0.36
		head.mesh = hsphere
		head.material_override = _skin_mat
		head.position = Vector3(0.0, 1.50, -0.13)
		rig.add_child(head)

	for ex in [-0.034, 0.034]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.020
		es.height = 0.040
		eye.mesh = es
		eye.material_override = _eye_mat
		eye.position = Vector3(ex, 1.88, 0.13)
		rig.add_child(eye)

	# the eyes light their own face: one cheap unshadowed omni, no shadow pass
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.85, 1.0)
	glow.light_energy = 0.9
	glow.omni_range = 2.6
	glow.omni_attenuation = 1.2
	glow.shadow_enabled = false
	glow.position = Vector3(0.0, 1.20, -0.30)
	rig.add_child(glow)

	var shape_node := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.7
	shape_node.shape = cap
	shape_node.position = Vector3(0.0, 0.85, 0.0)
	add_child(shape_node)

func _strip_materials(n: Node) -> void:
	var found := 0
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		if x is MeshInstance3D:
			var mi: MeshInstance3D = x
			found += 1
			mi.material_override = _body_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for c in x.get_children():
			stack.append(c)


func _model_height(n: Node) -> float:
	var lo := 1e9
	var hi := -1e9
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		if x is MeshInstance3D and (x as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = x
			var bb: AABB = mi.get_aabb()
			var g0: Vector3 = mi.global_transform * bb.position
			var g1: Vector3 = mi.global_transform * (bb.position + bb.size)
			lo = minf(lo, minf(g0.y, g1.y))
			hi = maxf(hi, maxf(g0.y, g1.y))
		for c in x.get_children():
			stack.append(c)
	return hi - lo

# Luna's and Haiku's numbers: head down, legs and forearms long. Scaling a
# parent bone carries its children with it, so the thigh and the forearm are
# scaled once each rather than every segment (scaling both compounds).
func _apply_proportions() -> void:
	if _skel == null:
		return
	if prop_mode == 0 or prop_mode == 1:
		_set_bone_scale("Head", 0.87)
	if prop_mode == 0 or prop_mode == 2:
		_set_bone_scale("UpperLeg.L", 1.07)
		_set_bone_scale("UpperLeg.R", 1.07)
		_set_bone_scale("LowerArm.L", 1.07)
		_set_bone_scale("LowerArm.R", 1.07)
	if prop_mode == 0 or prop_mode == 3:
		# the asymmetric stance: one shoulder carried higher, torso turned slightly
		_nudge_bone_rotation("Shoulder.L", Vector3(0.0, 0.0, deg_to_rad(4.0)))
		_nudge_bone_rotation("Torso", Vector3(0.0, deg_to_rad(3.0), 0.0))

func _set_bone_scale(bone: String, k: float) -> void:
	var i := _skel.find_bone(bone)
	if i < 0:
		return
	# multiply, never replace: this rig carries its own pose scale per bone
	_skel.set_bone_pose_scale(i, _skel.get_bone_pose_scale(i) * k)

func _nudge_bone_rotation(bone: String, euler: Vector3) -> void:
	var i := _skel.find_bone(bone)
	if i < 0:
		return
	var q := _skel.get_bone_pose_rotation(i)
	_skel.set_bone_pose_rotation(i, q * Quaternion.from_euler(euler))

func set_model_scale(s: float) -> void:
	model_scale = s
	if _scale_root != null:
		_scale_root.scale = Vector3(s, s * 1.06, s)

func tick(delta: float, humans: Array, light_pos: Vector3, light_r: float, speed_scale: float) -> void:
	_light_pos = light_pos
	_light_r = light_r
	_speed_scale = speed_scale
	if _timer > 0.0:
		_timer = max(0.0, _timer - delta)
	if _recoil_lock > 0.0:
		_recoil_lock = max(0.0, _recoil_lock - delta)
	if _state == State.RECOIL:
		_recoil_age += delta
		_recoil_speed = RECOIL_SNAP * exp(-RECOIL_DECAY * _recoil_age)

	if frozen_pose:
		velocity = Vector3.ZERO
		return
	var target = _pick_target(humans)
	_update_state(target)
	_may_enter_now = _state == State.CHARGE and target != null and target.scent > 0.0

	var v := _desired_velocity(target)
	v = _limit_to_ring(v)
	velocity = v
	move_and_slide()
	_hard_floor()
	_face(v, delta)
	_touch_check(target)
	if _anim != null:
		var spd := Vector2(velocity.x, velocity.z).length()
		_anim.speed_scale = clampf(spd / 1.4, 0.35, 1.8)

func repel(from_pos: Vector3) -> void:
	_recoil_dir = _away(from_pos)
	_enter(State.RECOIL, LIGHT_RECOIL_TIME)

# ------------------------------------------------------------------ decisions

func _pick_target(humans: Array):
	var best = null
	var best_score := 1e9
	for p in humans:
		if p.frozen:
			continue
		var d := _flat(global_position, p.global_position)
		var score: float = d - float(p.scent) * 4.0
		if score < best_score:
			best_score = score
			best = p
	return best

func _update_state(target) -> void:
	# A) Timed states run to the end first.
	if _timer > 0.0:
		if _state == State.RECOIL:
			return
		if _state == State.CIRCLE:
			pass

	# B) Decide what we want this frame.
	var want: int = State.CIRCLE
	if target != null:
		var close: bool = _flat(global_position, target.global_position) < CHARGE_RANGE
		if target.scent > 0.0 or close:
			want = State.CHARGE
		else:
			want = State.STALK

	# C) Light rule: inside the ring without permission means the light caught it.
	var may_enter: bool = want == State.CHARGE and target != null and target.scent > 0.0
	if _dist_light() < _light_r + LIGHT_MARGIN and not may_enter and _recoil_lock <= 0.0:
		_recoil_dir = _away(_light_pos)
		_enter(State.RECOIL, LIGHT_RECOIL_TIME)
		return

	# D) Keep circling for its full time unless a charge is needed right now.
	if _state == State.CIRCLE and want != State.CHARGE and _timer > 0.0:
		return

	# E) Switch state if needed.
	if _state != want:
		_enter(want, CIRCLE_TIME if want == State.CIRCLE else 0.0)

func _enter(s: int, t: float) -> void:
	_state = s
	_timer = t
	if s == State.RECOIL:
		_recoil_age = 0.0
		_recoil_speed = RECOIL_SNAP
		_recoil_lock = RECOIL_RECOVERY

func _desired_velocity(target) -> Vector3:
	var v := Vector3.ZERO
	var speed := SPEED * _speed_scale

	match _state:
		State.RECOIL:
			v = _recoil_dir * _recoil_speed

		State.CIRCLE:
			# Hold a ring just outside the lit disc and slide around it.
			var off := global_position - _light_pos
			off.y = 0.0
			var d := off.length()
			var n := Vector3.FORWARD if d < 0.01 else off / d
			var ring := _light_r + LIGHT_MARGIN + CIRCLE_EXTRA
			var tangent := Vector3(-n.z, 0.0, n.x) * _spin
			var radial := clampf((ring - d) * 1.5, -1.0, 1.0)
			v = n * radial * speed + tangent * speed * 0.6

		State.STALK:
			if target != null:
				var to: Vector3 = target.global_position - global_position
				to.y = 0.0
				if to.length() > 0.05:
					v = to.normalized() * speed * 0.45

		State.CHARGE:
			if target != null:
				var to: Vector3 = target.global_position - global_position
				to.y = 0.0
				if to.length() > 0.05:
					v = to.normalized() * speed * 1.6 * (1.0 + target.scent * 0.25)

	v.y = 0.0
	return v

func _limit_to_ring(v: Vector3) -> Vector3:
	if _may_enter_now:
		return v
	var off := global_position - _light_pos
	off.y = 0.0
	var d := off.length()
	var edge := _light_r + LIGHT_MARGIN
	var out := off / maxf(d, 0.001)
	if d >= edge:
		# Outside: kill any outward push and walk it back to the edge, so no
		# state, recoil included, can leave a monster out in the dark for good.
		var outward: float = v.dot(out)
		if outward > 0.0:
			v -= out * outward
		v -= out * clampf((d - edge) * 3.0, 0.0, 6.0)
		return v
	# Inside the lit disc without permission: strip the inward part of the move.
	var inward: float = v.dot(-out)
	if inward > 0.0:
		v += out * inward
	return v

func _hard_floor() -> void:
	if global_position.y > 0.05:
		velocity.y -= GRAVITY * get_physics_process_delta_time()
	global_position.y = maxf(global_position.y, 0.0)

func _face(v: Vector3, delta: float) -> void:
	var flat_v := Vector3(v.x, 0.0, v.z)
	if flat_v.length() < 0.05:
		return
	var want := atan2(-flat_v.x, -flat_v.z)
	rotation.y = lerp_angle(rotation.y, want, clampf(delta * 6.0, 0.0, 1.0))

func _touch_check(target) -> void:
	if target == null:
		return
	if _flat(global_position, target.global_position) > TOUCH_RANGE:
		return
	if target.carrying:
		target.carrying = false
		if target.has_method("set_hands_carrying"):
			target.set_hands_carrying(false)
	target.scent = maxf(0.0, float(target.scent) - 0.5)
	_recoil_dir = _away(target.global_position)
	_enter(State.RECOIL, TOUCH_RECOIL_TIME)

# ------------------------------------------------------------------ helpers

func _dist_light() -> float:
	return _flat(global_position, _light_pos)

func _away(p: Vector3) -> Vector3:
	var off := global_position - p
	off.y = 0.0
	if off.length() < 0.01:
		return Vector3.FORWARD
	return off.normalized()

func _flat(a: Vector3, b: Vector3) -> float:
	var d := a - b
	d.y = 0.0
	return d.length()
