# Goodshina: Mixamo rig + motion capture (Dec 2026)
1. `blender -b --python prep_goodshina_mixamo.py -- 0.15 ../../../assets/characters/goodshina/goodshina.glb goodshina_upload.fbx 50`
   puts her old mesh in its bind pose, raises the arms 50° into an A-pose and cuts the hands free of the hips.
   Zip the FBX with `goodshina_albedo.png` and upload it to Mixamo (markers: chin, wrists, elbows, knees, groin; Standard skeleton).
2. The rigged T-pose is `assets/characters/goodshina/mixamo/goodshina_mixamo_rig.fbx`; 53 clips (no skin, 30 fps) are in
   `mixamo/anims/`. `mixamo/clips_source.json` lists the Mixamo animation each game clip came from.
3. `blender -b --python build_goodshina_mixamo.py -- <rig fbx> <anims dir> goodshina.glb` renames the bones to the game's names,
   locks every clip in place and exports 58 clips (53 + aliases such as war_ready, idle_armed, run_armed, speed_run).
Her signature clips: electric_strike (1H magic attack), thunder_storm (2H area attack), teleport and vanish (spell casts),
plus catwalk_idle and strut for her presence.
