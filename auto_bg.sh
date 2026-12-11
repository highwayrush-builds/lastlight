#!/bin/bash
# Background autoplay measurement; writes a log the next call can read.
cd /downloads/coop-source || exit 1
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99 2>/dev/null
rm -f /tmp/auto_run.log
nohup bash -c '
  Xvfb :99 -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
  sleep 3
  DISPLAY=:99 timeout 400 /downloads/godot/Godot_v4.7.2-stable_linux.x86_64 --path /downloads/coop-source scenes/game.tscn --rendering-driver vulkan -- --story=salma_younes --auto > /tmp/auto_run.log 2>&1
' >/dev/null 2>&1 &
echo "started"
