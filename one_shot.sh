#!/bin/bash
cd /downloads/coop-source || exit 1
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99 2>/dev/null
Xvfb :99 -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 3
G=/downloads/godot/Godot_v4.7.2-stable_linux.x86_64
WAIT="${1:-6}"
OUT="${2:-/downloads/story_a.png}"
DISPLAY=:99 timeout 100 "$G" --path . scenes/game.tscn --rendering-driver vulkan -- --story=salma_younes --shot="$OUT" --wait="$WAIT" 2>&1 | grep -E "SHOT SAVED|SCRIPT ERROR|Parse Error|Invalid call|Nonexistent" | head -6
kill $XPID 2>/dev/null
ls -l "$OUT" 2>/dev/null
