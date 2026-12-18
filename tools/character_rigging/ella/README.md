# Ella (Emmanuella Umogane): Mixamo rig + motion capture (Dec 2026)
1. `blender -b --python prep_ella_mixamo.py -- 0.17 ../../../assets/characters/ella/ella.glb ella_upload.fbx 45`
   puts her old mesh in its bind pose, raises the arms 45° into an A-pose and cuts the hands free of the hips
   (armpit hole-fill limited to 14 sides so no webbing). Zip the FBX with `Image_0.png` and upload it to Mixamo
   (markers: chin, wrists, elbows, knees, groin; Standard skeleton, symmetry on).
2. The rigged T-pose is `assets/characters/ella/mixamo/ella_mixamo_rig.fbx`; 68 clips (no skin, 30 fps) are in
   `mixamo/anims/`. `mixamo/clips_source.json` lists the Mixamo animation (name + description) each game clip came from.
3. `blender -b --python build_ella_mixamo.py -- <rig fbx> <anims dir> ella.glb` renames the bones to the game's names,
   locks every clip in place and exports 77 clips (68 + aliases: fly, fly_forward, power, car_door, war_ready,
   idle_armed, run_armed, sprint, speed_run, idle_variant2).
4. `blender -b --python poses.py -- --glb ella.glb --angle 20 --tag e` renders a pose sheet to check the skin.
Her signature clips: tech_construct (2H area cast), ring_teleport (2H upward cast), systems_override (1H cast),
drone_command (point forward), tech_overdrive (summon cast), hack_loop (texting on her device; Godot imports it as a looping `hack`),
plus car_enter / car_exit / drive, climb_ladder / climb_top / climb / hang, crouch, strafes, rope_descend and heli_exit.
The `mixamo/` folders hold a `.gdignore`: Godot never imports these sources and they stay out of the APK.
