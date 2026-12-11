#!/bin/bash
# Story-mode smoke shots: same scene, two capture points.
cd /downloads/coop-source || exit 1
pkill Xvfb 2>/dev/null
sleep 1
Xvfb :99 -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
sleep 2
G=/downloads/godot/Godot_v4.7.2-stable_linux.x86_64
for pair in "150:/downloads/story_a.png" "420:/downloads/story_b.png"; do
  W=${pair%%:*}; P=${pair##*:}
  DISPLAY=:99 timeout 90 "$G" --path . scenes/game.tscn --rendering-driver vulkan -- --story=salma_younes --shot=$P --wait=$W 2>&1 | grep -E "SHOT SAVED|SCRIPT ERROR|ERROR|Parse" | head -6
done
ls -l /downloads/story_a.png /downloads/story_b.png 2>/dev/null
