import io

p = '/downloads/coop-source/scripts/game.gd'
s = open(p, encoding='utf-8').read()

old = "\t_spawn_players()\n\t_start_round()"
new = """\t_spawn_players()
\tfor a in OS.get_cmdline_user_args():
\t\tif a.begins_with("--story="):
\t\t\tSession.story_id = a.split("=")[1]
\tif Session.story_id != "":
\t\t_start_story()
\t\treturn
\t_start_round()"""
assert old in s, "anchor not found"
s = s.replace(old, new, 1)

marker = "func _build_world() -> void:"
story_fn = '''func _start_story() -> void:
	# Story mode: no rounds, no timers, no survival HUD. The story runner drives everything.
	for n in [hud_phase, hud_timer, hud_fuel, hud_players, hud_hint, hud_keys]:
		if n:
			n.visible = false
	phase = Phase.FINAL
	var r := Node.new()
	r.name = "StoryRunner"
	r.set_script(load("res://scripts/story_runner.gd"))
	r.set("game", self)
	add_child(r)


'''
assert marker in s
s = s.replace(marker, story_fn + marker, 1)
open(p, 'w', encoding='utf-8').write(s)
print("patched game.gd")
