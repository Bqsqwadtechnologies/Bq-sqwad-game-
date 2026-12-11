# Character rigging and animation workflow

This is how EP was turned from a static 3D model into a playable, animated hero.
Follow the same steps for Ziking, Goodshina, Star and Ella. EP is the worked example.

Tools: Blender 4.x or 5.x and Godot 4 (the project targets 4.7). In a Linux sandbox both install with Nix:
`nix-shell -p blender` and `nix-shell -p godot_4`. Mixamo was tried first and is not needed: its auto-rigger kept
returning to the marker page for this mesh, and the steps below give a better result.

## 1. Start from the hero's own files
1. Read the hero's entry in `data/characters.json` (role, abilities, health, speed) and in
   `assets/characters/character_asset_pipeline.json` (power, locked design areas).
2. Use the hero's reference photo in `assets/characters/<id>/` as the source of truth. Keep face, costume,
   logos and locked areas exactly as in the photo.
3. Start from the hero's coloured mesh (for EP: `ep_coloured.glb`). In Blender, merge the parts into one mesh,
   reduce it to about 25k vertices, bake the colours into one albedo texture, and export `<id>_static.glb`.
   Describe the model from what you see in a render, not from memory (EP: masked boy, blue vest, black sleeves).

## 2. Measure the body
Run `blender --background --python tools/character_rigging/measure_landmarks.py -- --src <id>_static.glb`.
It prints the size and the body width at 48 heights. Read off the head top, neck, shoulders, waist, crotch,
knees and ankles (narrow and wide points). For EP: height 1.90 m, head top +0.95, neck about +0.63,
shoulders +0.53, crotch -0.17, knees -0.52, ankles -0.86 (centre-origin coordinates, front faces -Y).
Guessing bone positions gave badly bent limbs; measured positions fixed it.

## 3. Build the skeleton and weights
Copy `tools/character_rigging/rig_character.py` and edit only the `bone(...)` lines to the new measurements.
The script then:
1. Moves the mesh so the feet are at height 0 (the game puts the player's origin on the ground).
2. Builds a 23-bone humanoid skeleton (hips, spine, chest, neck, head, shoulders, arms, hands, legs, feet).
3. Makes a closed voxel copy of the mesh, gives it automatic heat-map weights, and copies those weights to the
   real mesh. Automatic weights fail directly on most AI-made meshes because they are not closed.
4. Splits hands from hips: in EP's mesh the hands touch the thighs, which stretched skin between them in every
   arm move. The script cuts the joining faces and gives each side to one bone only. Check this for every hero
   whose hands touch the body.
5. Makes the 14 clips: idle, walk, run, speed_run, talk, jump, attack, blade_shot, speed_burst, electric_surge,
   dodge, hurt, defeat, victory. Rename or retime the power clips to the new hero's powers.
6. Exports `<id>.glb` with the skeleton, the weights and all clips.

Run: `blender --background --python rig_character.py -- --src <id>_static.glb --out <id>.glb`

## 4. Look at every pose before using it
Run `render_poses.py -- --glb <id>.glb --tag test --angle 60`, then `python3 sheet.py test 60` to make one
contact sheet of all clips (in `/tmp/poses`). Open it and check every pose for stretched skin, broken
joints, or limbs going through the body. Fix the bones or weights and render again until clean.

## 5. Put it in the game
1. Copy `<id>.glb` to `assets/characters/<id>/` and set `"model"` in `data/characters.json` and the
   pipeline file. Set `"status": "playable"` only after step 6 passes.
2. No game code changes are needed for a new hero: `scripts/character_presentation.gd` loads the model,
   makes idle/walk/run/speed_run/talk loop, and plays clips from gameplay events:

| Game event | Clip played (first one the model has) |
| --- | --- |
| standing / moving / fast / sprinting | idle / walk / run / speed_run |
| in the air | jump |
| talking to an NPC | talk |
| attack button | attack |
| dash | dodge |
| losing health | hurt |
| health reaches 0 | defeat (held until respawn, then idle) |
| mission complete | victory |
| ability used | clip named in `ABILITY_ACTIONS` (Blade Shot -> blade_shot, Speed Burst -> speed_burst, Electric Surge -> electric_surge) |

   For a new power, add its ability name to `ABILITY_ACTIONS` and its clip list to `ACTION_CLIPS`.
   A hero without a power clip falls back to `attack`.

## 6. Test in Godot
1. Copy `tests/ep_character_test.gd` to `tests/<id>_character_test.gd` and change the hero id and clip list.
2. Run `godot4 --headless --path . --import`, then
   `godot4 --headless --path . --script res://tests/<id>_character_test.gd`. It checks the clips, the loops,
   feet on the ground, human height, and that each event above plays the right clip. It must end `RESULT: 0 failure(s)`.
3. Run the city level: `godot4 --headless --path . res://scenes/main.tscn --quit-after 600` and confirm there are
   no `SCRIPT ERROR` lines.

## 7. Push
Commit only source files: the `.glb`, edited scripts, data and tests. Do not commit `.godot/`, `.import` or
generated texture files. Push to `main` and read the files back from GitHub to confirm.
