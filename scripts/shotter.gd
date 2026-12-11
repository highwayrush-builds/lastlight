extends Node
## Stills for review. One shot, or a tour of several viewpoints in one run.
##
##   --shot=/path/a.png --wait=60          one still after N frames
##   --tour=/path/tour.csv --outdir=/dir   many stills, one run
##
## A tour line is: name,tp_x,tp_z,look_degrees,pitch_degrees,frames
## (a # at the start of a line is a comment). The player is stood at tp_x,tp_z
## and turned to look_degrees before the frames are counted, so the camera is
## always where the line says it is. Nothing is claimed about a still that the
## file itself does not show: the path is only printed after save_png returns.

var _enabled := false
var _single_path := "/downloads/shot.png"
var _wait := 60
var _tour: Array = []
var _outdir := "/downloads/stills"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_single_path = a.split("=")[1]
			_enabled = true
		elif a.begins_with("--wait="):
			_wait = int(a.split("=")[1])
		elif a.begins_with("--tour="):
			_load_tour(a.split("=")[1])
			_enabled = true
		elif a.begins_with("--outdir="):
			_outdir = a.split("=")[1]
	if _enabled:
		print("SHOTTER on, single=", _single_path, " tour=", _tour.size(), " outdir=", _outdir)
		_run()


func _load_tour(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("tour file missing: " + path)
		return
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var c := line.split(",")
		if c.size() < 4:
			continue
		_tour.append({
			"name": c[0].strip_edges(),
			"x": float(c[1]),
			"z": float(c[2]),
			"look": float(c[3]),
			"pitch": float(c[4]) if c.size() > 4 and c[4].strip_edges() != "" else -6.0,
			"frames": int(c[5]) if c.size() > 5 and c[5].strip_edges() != "" else 45,
		})
	f.close()


func _player() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	if not ("humans" in scene):
		return null
	var hs: Array = scene.humans
	if hs.is_empty():
		return null
	return hs[0]


func _stand(step: Dictionary) -> void:
	var p := _player()
	if p == null:
		return
	p.global_position = Vector3(float(step["x"]), 0.0, float(step["z"]))
	p.velocity = Vector3.ZERO
	if "yaw" in p:
		p.yaw = deg_to_rad(float(step["look"]))
	p.rotation.y = deg_to_rad(float(step["look"]))
	if "head" in p and p.head != null:
		p.head.rotation.x = deg_to_rad(float(step["pitch"]))
	# the companion walks in behind her: put him at her side in the same frame,
	# or he is still standing where the run started and fills the corner
	var runner := get_tree().current_scene.get_node_or_null("StoryRunner")
	if runner != null and "companion" in runner and runner.companion != null:
		runner.companion.global_position = p.global_position + Vector3(-1.3, 0.0, 0.9)


func _run() -> void:
	# let the scene build and settle before the first frame is counted
	for i in 6:
		await get_tree().process_frame
	var t_all := Time.get_ticks_msec()
	if _tour.is_empty():
		await _shoot(_single_path, _wait)
		print("SHOTTER done in ", snappedf((Time.get_ticks_msec() - t_all) / 1000.0, 0.1), " s")
		get_tree().quit()
		return
	for step in _tour:
		_stand(step)
		var path: String = _outdir.path_join(str(step["name"]) + ".png")
		await _shoot(path, int(step["frames"]))
	print("SHOTTER tour done, ", _tour.size(), " stills in ",
		snappedf((Time.get_ticks_msec() - t_all) / 1000.0, 0.1), " s")
	get_tree().quit()


func _shoot(path: String, frames: int) -> void:
	var t0 := Time.get_ticks_msec()
	for i in maxi(frames, 2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("SHOT FAILED no image for " + path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("SHOT FAILED save_png " + path + " err=" + str(err))
		return
	print("SHOT SAVED ", path, " ", img.get_width(), "x", img.get_height(),
		" frames=", frames, " in ", snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1), " s")
