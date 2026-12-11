#!/bin/bash
# usage: capture_chunk.sh <chunk_index> <frames_per_chunk>
# Chunk k covers take frames [k*F, (k+1)*F). The first rendered frame of a
# process is never settled (temporal effects have no history yet), so each
# chunk seeks one step early and renders F+1 frames; the stitch drops f00000000000.
set -u
K=$1; F=${2:-30}
G=/downloads/godot/Godot_v4.7.2-stable_linux.x86_64
OUT=/downloads/cine/promo/p$(printf %03d $K)
mkdir -p "$OUT"; rm -f "$OUT"/*.png
SEEK=$((150 + K * F - 1))
cd /downloads/coop-source
DISPLAY=:99 $G --path . scenes/game.tscn --rendering-driver vulkan \
  --write-movie "$OUT/f.png" --fixed-fps 30 --quit-after $((F + 1)) \
  -- --walk2 --seekdt=0.0333333 --seeksteps=$SEEK > /tmp/chunk_$K.log 2>&1 &
PID=$!
for i in $(seq 1 115); do
  n=$(ls "$OUT"/f*.png 2>/dev/null | wc -l)
  [ "$n" -ge $((F + 1)) ] && break
  kill -0 $PID 2>/dev/null || break
  sleep 1
done
kill -9 $PID 2>/dev/null
echo "chunk $K frames=$(ls "$OUT"/f*.png 2>/dev/null | wc -l)/$((F+1))"
