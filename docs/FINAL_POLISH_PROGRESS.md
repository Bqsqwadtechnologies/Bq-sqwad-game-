# BQ SQWAD — final polish pass: progress + where to continue

Owner's request (15 Dec 2026, Lovable chat https://lovable.dev/chats/b3af5288-c997-4edb-908e-b3842532b406):
fix everything that doesn't work, make the 3D as real as possible, every button working, heroes that can
swim / drive / fly a helicopter anywhere, enter and sit inside buildings, movie-like camera, signed release
build from the repo secrets, a home-page-only music folder with a volume switch, and ~50 new features.
**Do not touch the BQ SQWAD logo / splash lettering for this launch** (owner's instruction).
Push every finished piece to `main` straight away (credits can run out at any time).

## Done and pushed (newest last)
| Commit | What |
|---|---|
| `6efeed5` | Release workflow signs with repo secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` |
| `76d6def`, `5583329` | **Music upload folder** `assets/audio/home_music/` (see its README): songs play on splash + home only, fade out on DEPLOY; speaker toggle on home + volume slider in Settings; loading circle while the mission loads |
| `88b76e2` | home-flow test waits for the background scene load |
| `0783c23` | HUD: pause button no longer covers the route banner; long weapon names shrink to fit instead of clipping |
| `94394a9` | **Swimming** (`scripts/swimming.gd`): harbour + west sea, front crawl / tread water clips (made by `tools/aura/presence_clips.py` into all 5 hero GLBs), splash + stroke sounds, ripples, climb out on the quay, sea floor (`BQSeaFloor`) so nothing falls forever; removed the invisible harbour-quay wall |
| `a22b33e` | **Fly a helicopter** (`scripts/flyable_helicopter.gd`): pads at the airfield (102,0,106) and the Defence helipad (55,0.4,-36); ACTION FLY HELICOPTER / LAND / GET OUT; stick = fly, JUMP/UP climb, DOWN (Z) descend, SPRINT full speed; chase camera, bank/tilt, rotor sound, bumps off buildings, lands on roofs |
| `4d56db4` | **Sit and wait inside buildings** (`scripts/landly_interiors.gd` `seats` + `free_seat_near()`, `scripts/city_interact.gd`): every free chair in the 10 interiors offers SIT / STAND UP; hotel lobby got 2 lounge corners (8 chairs); one free seat per casino table; chair stand-up height fixed (`h` on the seat). Test `tests/interior_sit_test.gd` |
| `ab8deac` | **Real water + better daylight**: `shaders/landly_water.gdshader` (moving waves, sky reflection, sun glint, night darkening) put on every sea/harbour/waterfront/pool/fountain mesh by `scripts/water_look.gd` (spawned in `main.gd`); `landly_day_night.gd` ambient now mixes the sky dome, midday exposure 0.92 (less washed-out) |
| `93301d1` | HUD: AURA button follows the mission panel (was hidden under it); clock moved below the wallet (was under the route banner); level/XP line outlined |

Tests for each: `tests/swimming_test.gd`, `tests/helicopter_flight_test.gd`, `tests/pause_menu_test.gd`,
`tests/home_flow_test.gd`, `tests/bq_wallet_test.gd`, `tests/combat_feel_test.gd`, `tests/hero_aura_test.gd`.
Run one: `godot --headless --path . -s res://tests/<name>.gd`.

## Known open findings (from the screenshot scan)
- (Done: water shader, daylight, AURA/clock/level overlaps.) Light-coloured pavements still bright at noon.
- Right side of the HUD has 10+ buttons; objective chevrons oversized.
- Enemies are placeholder shapes; camera can clip into walls.
- Locally flaky in a full batch run (pass when run alone): hero_aura, hero_presence, rooftop, home_flow.
  Still failing locally: `price_list_test` (Frost Edge "paid 0", probably a stale local save) and
  `sound_library_test` (ultimate sound) — not yet investigated.

## Next (in this order)
1. Houses/villas: enterable homes (interiors exist for 10 public buildings only — `scripts/landly_interiors.gd` ROOMS).
2. Right-side HUD button cluster tidy (group SIDEARM/SHOCK/CONTROL under one weapon wheel), smaller chevrons.
3. Enemies: replace placeholder shapes with rigged models; check melee/attack ranges per hero.
4. Realism: NPC look, pavement albedo, camera-into-building cases (buildings are on collision layer 1; the guard in
   `player.gd::_camera_guard` raycasts layer 1).
5. The feature list (target ~50), each pushed on its own.

## 18 Dec 2026 — modern round buttons + pop-out CONTEXT button
Commits `f225fca`, `856ff29` (on top of `2708834`).
- **Look:** every on-foot touch button and the driving GAS/BRAKE/CAMERA/HORN are circles drawn by
  `scripts/bq_round_skin.gd` (shadow, dark glass disc, coloured ring, top sheen, glow while held,
  pulsing ring on the pop-out button). W1/W2 weapon buttons are round too.
- **No always-on AURA button.** The CONTEXT button (`buttons_dict["action"]` in `mobile_controls.gd`)
  is hidden until something can be done right here, then pops out bottom-centre with the right word:
  CityInteract spots (SIT on chairs, DRINK at bars, TALK, DRIVE, TAXI, ENTER/LEAVE, FLY), mission /
  objective spots (group `bq_interact_zone`), and the hero's own moves from `BQHeroPresence.current_moment()`:
  SIT by a bench, LEAN by a wall, STAND while seated, signature move after 2.5 s standing still
  (Ziking READY, EP DRINK, Goodshina ARMS, Star POWER, Ella GUN CHECK). Keyboard: E; old pose menu on G.
  In a car / helicopter it moves back into the arc as EXIT / LAND.
- **Bug fixed:** phone taps on ACTION only called `Input.action_press`, which sends no input event, so
  CityInteract (`_unhandled_input`) never saw them — cars, seats, doors and talking did nothing on phones.
  The button now also sends an `InputEventAction`.
- Tests: `tests/context_button_test.gd` (15/15), `hero_presence_test` 0 fails, `city_interact_test` 0,
  `controls_guide_test` 0, `car_gun_test` 0, `car_window_test` 0. `car_combat_test` "SHOOT held = 7 shots"
  is timing-flaky on a busy machine (passed once, failed twice; untouched code).
- Not done yet: in-game screenshot check of the new buttons (this sandbox has no display libraries);
  Mixamo is signed in (saved Adobe login) but no new rigs were made in this session.

## 18 Dec 2026 — all 8 gang enemies rigged in Mixamo
Every gang model in `assets/world/landly_city/models/enemies/` now has a real Mixamo skeleton (65 bones) and
41 motion-capture clips (idle, walk, run, punches, kicks, slashes, aim, fire, hurt, fall-down…), built by
`tools/character_rigging/enemies/build_enemy_mixamo.py` (weapons stay in the hand they were in, left or right).
| Model | Commit |
|---|---|
| thug_brawler_01 / 02 | `8e59f34`, `f6f2a2c`, `b8a5ff8` |
| thug_brawler_03 (knife in left hand fixed) | `3726a37`, `a2aa53b` |
| thug_gunner_01 / 02 | `95dfec0`, `52fa773` |
| thug_rifle_01 / 02 | `648cc3e`, `c1c4a9c` |
| thug_boss_01 | `72d964d` |
Tests: `tests/enemy_mixamo_rig_test.gd` 0 failures (all 8), `tests/gang_enemy_test.gd` 0 failures.
Raw Mixamo exports + A-pose upload files are kept next to each model under `mixamo/` so they can be redone.
Still to rig: Ella's bodyguards and the citizens (rigid-part animation today), then real power/weapon effects.
