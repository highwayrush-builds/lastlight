#!/bin/bash
cd /downloads/coop-source || exit 1
timeout 108 /downloads/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . scenes/game.tscn -- --story=salma_younes --auto 2>&1 | grep -E "STORY DONE|SCRIPT ERROR|Parse Error|Nonexistent|Invalid call" | head -6
