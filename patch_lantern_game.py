p = "/downloads/coop-source/scripts/game.gd"
s = open(p, encoding="utf-8").read()

old = """	phase = Phase.FINAL
	var r := Node.new()"""
new = """	phase = Phase.FINAL
	# The generator is gone: the light comes from the lantern in his hand.
	if not humans.is_empty():
		humans[0].attach_lantern()
	for c in gen.get_children():
		if c is MeshInstance3D or c is GPUParticles3D or c is Sprite3D:
			c.visible = false
	if light_ring:
		light_ring.visible = false
	if gen_light:
		gen_light.position = Vector3.ZERO
		gen_light.light_energy = 3.4
		gen_light.omni_range = 17.0
	fuel = fuel_max
	var r := Node.new()"""
assert old in s
s = s.replace(old, new, 1)

# every frame in story mode the light proxy rides the lantern, so the ground pool,
# the monster's distance test and the ring all follow the hand for free.
old2 = """		if gnd_mat:
			gnd_mat.set_shader_parameter("lamp_xz", Vector2(gen.position.x, gen.position.z))"""
new2 = """		if gnd_mat:
			if Session.story_id != "" and not humans.is_empty() and humans[0].lantern:
				gen.global_position = humans[0].lantern.global_position
			var lp := gen.global_position
			gnd_mat.set_shader_parameter("lamp_xz", Vector2(lp.x, lp.z))"""
assert old2 in s
s = s.replace(old2, new2, 1)
open(p, "w", encoding="utf-8").write(s)
print("game.gd patched: handheld lantern drives the light")
