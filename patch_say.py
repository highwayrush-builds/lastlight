p = "/downloads/coop-source/scripts/story_runner.gd"
s = open(p, encoding="utf-8").read()
old = """	if stream:
		voice.stream = stream
		voice.play()
		await voice.finished"""
new = """	if stream:
		voice.stream = stream
		voice.play()
		# Wait for the line, but never hang on a stream that stops reporting: a real
		# playthrough must not stall because the audio device is a dummy.
		var limit_ms := int(stream.get_length() * 1000.0) + 900
		var t0 := Time.get_ticks_msec()
		while voice.playing and (Time.get_ticks_msec() - t0) < limit_ms:
			await get_tree().process_frame"""
assert old in s
s = s.replace(old, new, 1)
open(p, "w", encoding="utf-8").write(s)
print("say() now time-bounded")
