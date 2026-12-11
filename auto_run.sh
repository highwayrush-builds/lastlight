#!/bin/bash
cd /downloads/coop-source || exit 1
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99 2>/dev/null
Xvfb :99 -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 3
G=/downloads/godot/Godot_v4.7.2-stable_linux.x86_64
DISPLAY=:99 timeout 300 "$G" --path . scenes/game.tscn --rendering-driver vulkan -- --story=salma_younes --auto 2>&1 | grep -E "STORY DONE|SCRIPT ERROR|Parse Error|Nonexistent|Invalid call" | head -8
kill $XPID 2>/dev/null
