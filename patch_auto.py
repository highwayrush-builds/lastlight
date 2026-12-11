import re

p = "/downloads/coop-source/scripts/story_runner.gd"
s = open(p, encoding="utf-8").read()

# flags + auto state
s = s.replace(
    "var _playing := false",
    "var _playing := false\nvar _auto := false\nvar _auto_target: Vector3 = Vector3.ZERO\nvar _auto_t0: float = 0.0\nvar _auto_pick: float = -1.0",
)

# detect --auto and stamp the clock
s = s.replace(
    "\t_build_ui()\n\t_load_story()",
    "\tfor a in OS.get_cmdline_user_args():\n\t\tif a == \"--auto\":\n\t\t\t_auto = true\n\t_auto_t0 = Time.get_ticks_msec() / 1000.0\n\t_build_ui()\n\t_load_story()",
)

# auto-walk toward the current target, and auto-pick the first choice
s = s.replace(
    "\t# Companion follows the player, but keeps to the light.",
    """\tif _auto and not game.humans.is_empty():
\t\tvar p: CharacterBody3D = game.humans[0]
\t\tvar flat := Vector3(_auto_target.x - p.global_position.x, 0.0, _auto_target.z - p.global_position.z)
\t\tif flat.length() > 0.6:
\t\t\tp.global_position += flat.normalized() * minf(4.4 * delta, flat.length())
\t\tif _auto_pick > 0.0:
\t\t\t_auto_pick -= delta
\t\t\tif _auto_pick <= 0.0 and choice_box.visible and choice_box.get_child_count() > 0:
\t\t\t\tvar b: Button = choice_box.get_child(0)
\t\t\t\tb.emit_signal("pressed")
\t\t\t\t_auto_pick = -1.0
\t# Companion follows the player, but keeps to the light.""",
)

# set auto targets per trigger
s = s.replace(
    '\t\t"two_fuel_canisters_collected":\n\t\t\twhile _took < 2:',
    '\t\t"two_fuel_canisters_collected":\n\t\t\twhile _took < 2:\n\t\t\t\tif _auto and game and not game.pickups.is_empty():\n\t\t\t\t\tfor box in game.pickups:\n\t\t\t\t\t\tif not box.get_meta("taken", false):\n\t\t\t\t\t\t\t_auto_target = box.global_position\n\t\t\t\t\t\t\tbreak',
)
s = s.replace(
    '\t\t"player_enters_scent_zone":\n\t\t\twhile true:',
    '\t\t"player_enters_scent_zone":\n\t\t\t_auto_target = Vector3(-2.5, 0, 8.5)\n\t\t\twhile true:',
)
s = s.replace(
    '\t\t"player_reaches_exit":\n\t\t\twhile true:',
    '\t\t"player_reaches_exit":\n\t\t\tif game and game.exit_gate:\n\t\t\t\t_auto_target = game.exit_gate.global_position\n\t\t\twhile true:',
)

# arm the auto-pick whenever a choice appears
s = s.replace(
    "\tchoice_box.visible = true",
    "\tchoice_box.visible = true\n\tif _auto:\n\t\t_auto_pick = 1.2",
)

# log the measured run
s = s.replace(
    "\tawait get_tree().create_timer(1.2).timeout\n\tget_tree().change_scene_to_file",
    "\tprint(\"STORY DONE seconds=\", snapped(Time.get_ticks_msec() / 1000.0 - _auto_t0, 0.1))\n\tawait get_tree().create_timer(1.2).timeout\n\tget_tree().change_scene_to_file",
)

open(p, "w", encoding="utf-8").write(s)
print("auto mode patched")
