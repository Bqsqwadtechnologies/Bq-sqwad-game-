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
- [x] ✅ Star arrival: flies down, pink laser eyes, one leg up one down, draws two pink swords, kisses them, sheathes, lands, catwalks
- [x] ✅ EP arrival: guns only (no sword) — draws two guns while running fast, slow-motion kiss on them, shoots, holsters, walks
- [x] ✅ Goodshina arrival: lands with yellow/golden electric sword glowing, looks at it, turns, swings twice, sheathes; draws yellow gun, cracks it, holsters; catwalks
- [x] ✅ Ziking arrival: draws one hash-steel sword AND his gun, kisses both, puts them back, starts fighting
- [x] ✅ Bought weapons "join" the hero (sniper for Ziking appears on him); a CHANGE WEAPON button cycles owned weapons
- [x] ✅ Background-sound control moved into Settings / pause menu (today a NOISE button on the HUD)
- [x] ✅ Pause menu: career = pause any time; LIVE = 20-second pause with countdown; inside: reload weapon, buy weapon, change weapon, background sound −/+
- [x] ✅ Auto-pause on phone call / leaving the app (exists in `bq_pause_menu.gd`; live must use the 20 s rule)
- [ ] ❌ Real bullets/tracers from every gun, slow-motion moments (combat_feel exists)
- [ ] ❌ Fix game hanging (find long frames: big GLB loads on main thread, per-frame searches)
- [ ] ❌ Live-server dashboard (prices + mission settings) — owner's unpublished page lives in another Lovable project; find it, don't publish it
- [ ] ❌ Extra professional features chosen by the AI (list them here as you add them)

## Owner's 19 Dec brief #2 — checklist
- [x] ✅ NO refill life anywhere. One life + ONE extra life hidden at 3 spots each game; take it from any spot (others vanish); next death = GAME OVER (career: TRY AGAIN / HOME, live: HOME)
- [x] ✅ Commando ranks: LEVEL 50 Amateur Commando → LEVEL 1 Supreme Commando, from total XP (`data/live_config.json` "ranks")
- [x] ✅ Career and live stats kept apart: games, wins, missions, kills, boss kills, shots, deaths, damage, extra lives (`BQGameState.stats`)
- [x] ✅ Mission tiers per player: each mission replays at the next tier (Street → Hardened → Elite → Warzone → Nightmare), more + stronger enemies, more XP
- [x] 🟡 Game side of the live server: `BQLiveConfig` loads defaults → cache → server RPC `get_live_config` every 5 min (prices, XP, ranks, tiers, lives, missions, tournaments, announcements)
- [ ] ❌ Owner's live-server admin page + PUBLISH TO GAME button — the project/repo is not visible to the AI yet; owner must share it. Do NOT touch `squad-quest` (main website)
- [ ] ❌ Stats / rank screen on the home page + rank badge on HUD and leaderboard
- [x] ✅ Female bodyguards catwalk while escorting (bodyguard_04/05/06 → `BQEllaGuard.catwalks`); in a fight they switch to walk_armed
- [ ] ❌ More citizens (generated faces/models, rigged), well beyond the current 8
- [ ] ❌ Ella's own bodyguard helicopter (not rented): hired guards drive in first in separate cars and secure the landing zone; no guards = heli lands straight away; CALL HELI BACK to leave
- [ ] ❌ Rig the 7 workers in Mixamo

## Owner's 19 Dec brief #3 — SQWADS (auto teams)
- [x] ✅ PLAY LIVE places you in a SQWAD automatically: your saved sqwad if it has a seat → else the fullest sqwad that is not full → else a new sqwad (`BQOnline.auto_join`, `pick_squad`)
- [x] ✅ Your sqwad is saved on the phone (`user://online.cfg` [squad] code) and you go back to it next time
- [x] ✅ Any member can INVITE friends (home PLAY LIVE screen + live pause menu): copies the 5-letter sqwad code; refused when the sqwad is 4/4
- [x] ✅ NOBODY can remove anybody: no kick exists (`remove_member` always refuses). Only a network drop takes you out; on reconnect you rejoin the same sqwad, or get auto-placed elsewhere if your seat was taken
- [x] ✅ Every online member lists the sqwad in the lobby (it stays findable when the creator drops); the lobby list now arrives before anything is tracked (`presence.enabled`)
- [x] ✅ "ROOM" → "SQWAD" in the live UI. Test `tests/squad_assign_test.gd`; verified live with two players on the real server (second player auto-joined the first one's sqwad)
- [x] ✅ Test build green again: respawn checks (EP/Star/Ziking) now hold the extra life (no-refill rule); scope check waits for Ella's heli landing and measures from the hero's head
- [ ] ❌ Sqwad seats are held only while members are online (realtime presence). Seats held for offline members need a server table — do it with the live-server project

## Done in this session (19 Dec) — where it lives
- Entrances (`scripts/hero_aura.gd` ENTRANCE_SECONDS / ENTRANCE_WEAPONS / _plan_*): weapons appear in the hands,
  "kiss" = both arms lift the weapons to the lips (`BQPoseModifier.drink` / new `drink_l`) in slow motion,
  gun crack = gun_check clip + metal click; Star flies down with `knee_up` pose (new in `bq_pose_modifier.gd`)
  and pink laser eyes; Goodshina / Star / Ella catwalk forward after (stops before walls). Test `tests/hero_aura_test.gd`.
  Real Mixamo "kiss"/"holster" clips would look better than the procedural arm lift — swap them in later.
- Pause menu (`scripts/bq_pause_menu.gd`): RELOAD WEAPON (REFILL LIFE removed 19 Dec — owner rule),
  CHANGE WEAPON, BUY WEAPON, BACKGROUND SOUND − / NOISE % / +; LIVE pause = 20 s countdown then auto-resume.
  The HUD NOISE button is gone. Tests `tests/pause_menu_test.gd`, `tests/noise_button_test.gd`.
- CHANGE WEAPON: round CHANGE button above W1/W2 (shows when the hero owns 2+ weapons), key T / 6,
  `BQGameState.ar_cycle()`, `BQHeroArsenal.swap_weapon()`. The W2 weapon is carried on the hero's back
  (`BQHeroArsenal._refresh_holster`).

- Bodyguards (`scripts/bq_guard_loadout.gd`, `scripts/ella_guard.gd`, `scripts/ella_entourage.gd`, `scripts/bq_teams.gd`):
  each guard has a real gun (AK-47, pistol, M4 carbine, SMG, shotgun), guards 2 and 4 carry riot shields that are
  raised and form a wall between Ella and the attacker; enemy bullets stop on them (sparks + clang), friendly shots
  pass. Every guard "cracks" the gun after landing from the rope / on hire. Test `tests/bodyguard_loadout_test.gd`.

- Female NPC catwalk (`scripts/landly_human_npc.gd` FEMALE_MODELS → `BQCatwalk.build`): citizens 02/04/06/08
  catwalk on the pavements; men keep the normal walk. Test `tests/npc_catwalk_test.gd`.

- Anti-hang pass 1: `pro_city_asset_injector.gd` loads the industrial district on a background thread and stops
  ticking (it used to load it in one frame + check every frame); `club_verde.gd` lights/lasers only animate within
  90 m; `bq_graphics.gd` material-detail queue capped at 2.5 ms per frame. Headless frame time ~23 ms (CPU only) —
  a real-phone GPU profile is still needed (shadows, light count, 14.6k nodes).

- Lives (`scripts/bq_life_rules.gd`, child "LifeRules" of the player; `scripts/bq_game_over_screen.gd`):
  revive/refill removed from `ep_kit.gd`, `ep_catalog.gd`, `data/price_list.json`, pause menu. Test `tests/life_rules_test.gd`.
- Live settings (`scripts/bq_live_config.gd` autoload `BQLiveConfig`, defaults `data/live_config.json`):
  server prices override `BQPriceList` (`set_override`). Server must expose RPC `get_live_config` on the BQCloud
  backend returning the published JSON (same shape as `data/live_config.json`). Test `tests/live_config_test.gd`.
- Ranks/stats/tiers (`scripts/game_state.gd` bottom: `add_stat`, `stat`, `rank`, `mission_tier`, `clear_mission_tier`;
  `scripts/mission_system.gd` `current_tier`; `scripts/enemy_prototype.gd` tier_health / tier_damage meta).
  Fixed: `progression_total_xp` was never updated from ProgressionSystem.

## ▶ NEXT STEP
Stats/rank screen + rank on HUD; then female guards catwalk, Ella's own heli + guard convoy landing, more citizens. Owner still to share the live-server project. Also: anti-hang pass 2 on a real phone build (GPU: shadows, OmniLights, node count 14.6k); then worker rigs (business, paramedic, pilot, police 1–2, soldier 1–2) in Mixamo.
