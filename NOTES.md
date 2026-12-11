# Build notes (toolchain verified Dec 10, 2026)

- Godot editor: /downloads/godot/Godot_v4.7.2-stable_linux.x86_64 (4.7.2.stable.official.ed1daf0bf)
- Export templates installed: ~/.local/share/godot/export_templates/4.7.2.stable (includes web_*, windows_*, linux_*, android_*)
- Import: `$G --headless --path /downloads/coop-source --import`
- Web export: `$G --headless --path /downloads/coop-source --export-release "Web" build/web/index.html` -> works (index.html + .pck)
- Windows export: `... --export-release "Windows" build/windows/LastLight.exe` -> works (109 MB, embed_pck)
- Rendering under a virtual display works: `xvfb-run -a --server-args='-screen 0 1280x720x24' $G --path . --rendering-driver opengl3`
  (printed "Last Light boot OK"; audio falls back to dummy driver, harmless)
- Screenshots of the running build: safest path is in-game capture, e.g. a debug script that after N frames runs
  get_viewport().get_texture().get_image().save_png("user://shot.png") and then quits; copy out of the user data dir.
- APK export: NOT ready. Java 11 present (/usr/bin/java), no Android SDK found on disk. Needs cmdline-tools +
  build-tools + platform + a debug keystore before `--export-release "Android"`.
- Export presets already in export_presets.cfg: preset 0 = Web, preset 1 = Windows.

## State 02:14 (run 12)
- World pass: ground shader `shaders/ground.gdshader` (grid + mottle, fades past 46m), perimeter wall ring r=26 with collision and a gate gap at +z (exit gate moved to z=26), 16 debris blocks r=13.5-22, pickups spin/bob, ambient 0.72.
- HUD: countdown now "الوقت: N".
- Web export + zip: /downloads/last-light-web-v0.4.zip (v0.3 superseded).
- WebRTC facts verified: classes built into HTML5 export (no plugin); native needs webrtc-native GDExtension. Browser test (local Chrome + Xvfb, Google STUN): srflx candidate, ICE connected 143ms, data both ways, no relay.
- Next: online co-op via manual code swap (offer/answer), then light/flicker + HUD polish, then duck.ai model round (wake 02:55).
- HUD top strip added after v0.4 export: RE-EXPORT + rezip before sending any new build (v0.4 zip lacks it).
- Model round 02:51-03:05: six models on the normal bug (5 say view space, Mistral says tangent). Haiku renderer answer: Forward+ desktop, Compatibility web (Forward+ cannot run in browser, WebGL2), Mobile renderer Android.
- OPEN: dark box faces persist after NORMAL_MAP. Suspects: directional shadow from wall ring, or NORMAL_MAP unsupported in Compatibility. Next: test a crate with StandardMaterial3D to isolate shader vs mesh.
- Pending in open duck.ai session (lease L-jrx4m2g7axewnjnm7ibswnyqdqdwcnyz): gpt-oss + Gemma renderer answers queued; Luna/mini/Mistral renderer round not yet asked.

## 2026-12-10 03:30 — monster v3 state (read this before the next pass)
- `scripts/monster.gd`: Claude Haiku 5.5's state machine (STALK/CHARGE/RECOIL/CIRCLE, light-ring rule, scent charge, touch recoil). Its long answer was truncated by duck.ai; the small helper bodies are mine, written to its calls. Compiles clean on 4.7.2.
- Visuals: hunched long-armed humanoid (GPT-5.4 mini + Mistral Small 4 converged on it). `shaders/monster_body.gdshader` gives a fresnel rim in EMISSION - works in Compatibility with no second light and no shadow pass. One unshadowed OmniLight3D at the head so the eyes light their own face.
- Rim tuning: strength 3.2 = glowing white skeleton (too much). 1.9 with rim_power 3.4 and base_color*0.12 floor = thin blue edge, reads correct.
- Known gap: at the lit-ring edge (~13 m, where an unscented monster sits) it is still a small dark shape, not a threat. Needs more mass/proportion work and a proof shot taken from 10-15 m on purpose.
- Cost at frame 25 with a monster: draw_calls=208, primitives=213876, objects=276, mesh_instances=65, shader_materials=57. Triangles light for WebGL; draw calls and the 57 distinct shader materials are the watch items.
- Test hooks: `--monster` (two recoiling), `--charge` (one at 4.6 m with player scent 1.0), `--stats` (prints the cost line at frame 25).
- Props dark-silhouette fix, all four answering models agreed: concrete base 0.185->0.30, dark 0.095->0.16, world ambient energy 0.85->1.15. No new light.
- Open: Luna + Haiku never answered the monster question (chats 13bbcfa0-9c37-4aa9-b6fd-8643c7cb4c2b and b19d1a45-3d21-4a64-aaee-fce2bf59352f). Still to do: send the render to all six and ask if the build is faithful; upload path for a local image into duck.ai is unconfirmed.
- `last-light-web-v0.6.zip` is exported BEFORE the rim shader and mass changes. Re-export before sending anything as the current build.

## 2026-12-10 03:50 — promo cinematic capture
- `--cine` in game.gd runs a scripted Camera3D path over the real scene (player never sees it): hides the HUD layer, hides both player bodies (2nd player is a placeholder capsule), sets fuel 2.2 so the ring is a readable size, spawns the monster at 248 deg just outside the ring and lets the light rule hold it there, then dollies 5 keys over 18 s and blends the look onto the monster from t=0.70.
- Render: `DISPLAY=:99 $G --path . scenes/game.tscn --rendering-driver opengl3 --write-movie /downloads/cine/cine.avi --fixed-fps 12 --quit-after 180 -- --cine` then `ffmpeg -i cine.avi -c:v libx264 -crf 20 -pix_fmt yuv420p -movflags +faststart lastlight_cine.mp4`.
- 180 frames = 15.0 s at 12 fps, 84 s to render in software GL (~2.3 fps). 24 fps would be ~3 min per take.
- Output: /downloads/cine/lastlight_cine.mp4 (2.8 MB), stills still_early.png (4 s), still_late.png (12.5 s).
- Look problems visible in the footage: bulb is a flat unshaded disc with no bloom, generator drum is a black silhouette, ground tiles as a flat orange gradient, monster small at the ring edge.
