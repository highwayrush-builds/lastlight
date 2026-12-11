import re

p = "/downloads/coop-source/scripts/story_runner.gd"
s = open(p, encoding="utf-8").read()

start = s.index("func _say(line: Dictionary) -> void:")
end = s.index("func _ask(options: Array) -> Dictionary:")
new_block = '''func _say(line: Dictionary) -> void:
	var stream := _load_line(str(line.get("file", "")))
	if stream:
		voice.stream = stream
		voice.play()
		await voice.finished
	else:
		# No recording: keep the pacing honest instead of skipping the beat.
		var secs := clampf(0.35 + str(line.get("text", "")).length() * 0.075, 1.2, 6.0)
		await get_tree().create_timer(secs).timeout


func _load_line(fname: String) -> AudioStream:
	if fname == "":
		return null
	var path := ProjectSettings.globalize_path("res://assets/vo/" + Session.story_id + "/" + fname)
	if not FileAccess.file_exists(path):
		return null
	return AudioStreamWAV.load_from_file(path)


'''
s = s[:start] + new_block + s[end:]
open(p, "w", encoding="utf-8").write(s)
print("runner patched")
