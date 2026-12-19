# CONTINUE HERE — BQ SQWAD handover (read this first)

Any AI picking this repo up: read this file top to bottom, then continue from **"▶ NEXT STEP"**.
Owner chat: https://lovable.dev/chats/b3af5288-c997-4edb-908e-b3842532b406 (owner: Isaac Oshiomole)

## Owner rules (always)
1. **Push every finished piece to `main` straight away** (credits can run out any time). Small commits.
   Push helper: `tools/ai/ghpush.py` (GitHub connector, Git Data API). Other AIs push to `main` at the same
   time — download the files you touch from `main` right before editing, never push a stale tree.
2. Update **this file** in the same push as the work: tick the item and move "▶ NEXT STEP".
3. Do **not** touch the BQ SQWAD logo / splash lettering for this launch.
4. "Aura" = presence/behaviour (how a hero arrives, readies a weapon, walks, sits, drinks). Never "aura power".
   No permanent AURA button — the CONTEXT button pops out only when something can be done (SIT, DRINK…).
5. Spelling: **Goodshina** (G-O-O-D-S-H-I-N-A), **Ziking**, **EP**, **Star**, **Ella**, **Landly City**.
6. Mixamo: signed in with the owner's saved Adobe login in the Lovable cloud browser. If a tool/site is missing,
   use another free one and ask the owner to save its login (don't stop because one site lacks something).

## Where things are
| What | Where |
|---|---|
| Owner's latest full brief (19 Dec, word for word) | `docs/source_prompts/owner_brief_2026-12-19_behaviours_bodyguards_pause.txt` |
| Older owner prompts | `docs/source_prompts/*.txt` |
| Landly City reference photos | `assets/world/landly_city/reference/` (see `docs/LANDLY_LIVE_CITY.md`) |
| Final polish progress log | `docs/FINAL_POLISH_PROGRESS.md` |
| Aura / presence / currencies | `docs/AURA_AND_FEEL.md` |
| Rigging how-to (Mixamo → Blender → GLB) | `docs/CHARACTER_RIGGING_WORKFLOW.md`, `tools/character_rigging/*` |
| Home-page music upload folder | `assets/audio/home_music/` (README inside; also `BQ Squad Music/README.md`) |
| Release signing secrets (GitHub repo secrets) | `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` |
| Run one check | `godot --headless --path . -s res://tests/<name>.gd` (Godot 4.7.x) |

## Rig status (checked on `main` at `de31b39`, 19 Dec 2026)
| Group | Models | Status |
|---|---|---|
| Heroes | Ella, EP, Goodshina, Star, Ziking | Mixamo rigs + clips ✅ |
| Gang enemies | thug_brawler_01-03, thug_gunner_01-02, thug_rifle_01-02, thug_boss_01 | Mixamo ✅ (brawler_01 uses shared `enemies/mixamo/thug_mixamo_rig.fbx`) |
| Ella's bodyguards | bodyguard_01-06 | Mixamo ✅ (`37368c1` and before) |
| Citizens | citizen_01-08 | Mixamo ✅ (`ed56ada`…`29e9a52`) |
| **Workers** | business_01, paramedic_01, pilot_01, police_01, police_02, soldier_01, soldier_02 | ❌ **not rigged yet** (small rigid-part GLBs in `assets/world/landly_city/models/people/`) |

## Owner's 19 Dec brief — checklist
Legend: ✅ done & pushed · 🟡 partly · ❌ not started
- [ ] ❌ Rig the 7 workers in Mixamo (same pipeline as `tools/character_rigging/citizens`)
- [ ] 🟡 Every female character catwalks — heroes Ella/Goodshina (generated, `scripts/bq_catwalk.gd`), Star (mocap). Female NPCs: to do
- [ ] ❌ Ella's bodyguards arrival: step out of heli/car, draw guns (AK-47 + others), crack/check them, "ready for war", escort her
- [ ] ❌ Bodyguards with ballistic shields block bullets aimed at Ella; others shoot back (shooting exists in `ella_entourage.gd`)
- [ ] ❌ Ella fights angry: bursts out of bushes/vegetation and sprays bullets
- [ ] ❌ Star arrival: flies down, pink laser eyes, one leg up one down, draws two pink swords, kisses them, sheathes, lands, catwalks
- [ ] ❌ EP arrival: guns only (no sword) — draws two guns while running fast, slow-motion kiss on them, shoots, holsters, walks
- [ ] ❌ Goodshina arrival: lands with yellow/golden electric sword glowing, looks at it, turns, swings twice, sheathes; draws yellow gun, cracks it, holsters; catwalks
- [ ] ❌ Ziking arrival: draws one hash-steel sword AND his gun, kisses both, puts them back, starts fighting
- [ ] ❌ Bought weapons "join" the hero (sniper for Ziking appears on him); a CHANGE WEAPON button cycles owned weapons
- [ ] ❌ Background-sound control moved into Settings / pause menu (today a NOISE button on the HUD)
- [ ] ❌ Pause menu: career = pause any time; LIVE = 20-second pause with countdown; inside: reload weapon, refill life, buy weapon, change weapon, background sound −/+
- [ ] 🟡 Auto-pause on phone call / leaving the app (exists in `bq_pause_menu.gd`; live must use the 20 s rule)
- [ ] ❌ Real bullets/tracers from every gun, slow-motion moments (combat_feel exists)
- [ ] ❌ Fix game hanging (find long frames: big GLB loads on main thread, per-frame searches)
- [ ] ❌ Live-server dashboard (prices + mission settings) — owner's unpublished page lives in another Lovable project; find it, don't publish it
- [ ] ❌ Extra professional features chosen by the AI (list them here as you add them)

## ▶ NEXT STEP
Start with: pause menu upgrade (career/live rules + new buttons), then CHANGE WEAPON, then the hero arrivals.
