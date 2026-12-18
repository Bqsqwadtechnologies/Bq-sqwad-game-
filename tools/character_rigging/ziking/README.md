# Ziking: model, rig, sword and animations

**Source:** the revised Ziking photo `assets/characters/ziking/ziking_steel_reference.jpg` (masked, blue-and-black outfit,
gloves, boots, blue belt emblem; **no sword on the back and no thigh weapon**). The sword was then made separately in
Blender as his own weapon.

## Current build: Mixamo rig + motion capture (Dec 2026)
His mesh was auto-rigged in Mixamo (`assets/characters/ziking/mixamo/ziking_mixamo_rig.fbx`) and 49 Mixamo motion-capture
clips were exported for that rig (`assets/characters/ziking/mixamo/anims/`). Build the game model with:
`blender -b --python build_ziking_mixamo.py -- ../../../assets/characters/ziking/mixamo/ziking_mixamo_rig.fbx ../../../assets/characters/ziking/mixamo/anims <old ziking.glb with the sword> ziking.glb`
It renames the bones to the game's names, locks every clip in place, keeps the Ash Steel Sword, scabbard and strap,
adds thumb and weapon sockets and exports 55 clips (49 + aliases such as idle_armed, run_armed, speed_run).

## Original pipeline (Blender, replaced by the Mixamo build above)
1. `python trellis_generate.py 1` turns the photo into a textured mesh (TRELLIS, trellis-community Space): `trellis_1.glb`
2. `blender -b --python prep_ziking.py -- --src trellis_1.glb --out ziking_static.glb` centres him and scales him to 1.88 m
3. `blender -b --python rig_ziking.py -- --src ziking_static.glb --out ziking.glb` adds the skeleton, bone-heat skin weights, sword, scabbard, strap and 23 clips
4. `blender -b --python poses.py -- --glb ziking.glb --angle 30 --tag zk --hide Ziking_Sword_Back`, then `python sheet.py zk30 sheet.png` renders every pose

## Rig (29 bones)
hips, spine, spine.001, chest, neck, head. On each side: shoulder, upper_arm, forearm, hand, fingers, thumb, thigh, shin,
foot, toe. Sockets: `weapon.R` (sword in the right fist), `sword_back` (sheathed sword), `muzzle.R` (shots leave the hand).

## Ash Steel Sword
Steel-ash blade with bright honed edges and a glowing BQ-blue fuller, a gunmetal octagon guard (matches his belt buckle)
with a blue core, and a black grip with ash bands and a blue pommel gem. It's carried in a black scabbard on his back,
hilt over the right shoulder. Meshes are `Ziking_Sword_Hand`, `Ziking_Sword_Back`, `Ziking_Scabbard` and `Ziking_Strap`.
The game shows the hand sword while the Ash Steel Sword is the selected weapon, otherwise the sheathed one
(`character_presentation.gd`).

## Clips
Loops: idle, sword_idle, walk, run, sprint, talk.
One-shots: jump, attack (jab, cross), kick, block, sword_draw, sword_sheathe, sword_attack (overhead, horizontal, rising cut),
sword_heavy (spin slash), shoot, control, control_guard, command_wave, rally, dodge, hurt, defeat, victory.

## In the game
| Button | Key | What Ziking does |
| --- | --- | --- |
| ATTACK | F | Jab, cross, front kick |
| FIRE / SLASH | G | Selected weapon. With the sword: cut, cut, then a spin slash hitting everyone within 3.6 m |
| WEAPON | T | Advanced Sidearm, Advanced Heavy Weapon, Ash Steel Sword (draws or sheathes it) |
| CONTROL | Q | Locks the enemy in front for 3 s |
| GUARD | R | Control Guard: 3 s without damage |
| SHOCK | ultimate | Command Shockwave: leap and ground slam, damages and stuns everyone within 8 m |

Test: `godot --headless --path . -s res://tests/ziking_character_test.gd` (66 checks).
