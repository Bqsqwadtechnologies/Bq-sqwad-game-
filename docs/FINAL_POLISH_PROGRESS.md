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

Tests for each: `tests/swimming_test.gd`, `tests/helicopter_flight_test.gd`, `tests/pause_menu_test.gd`,
`tests/home_flow_test.gd`, `tests/bq_wallet_test.gd`, `tests/combat_feel_test.gd`, `tests/hero_aura_test.gd`.
Run one: `godot --headless --path . -s res://tests/<name>.gd`.

## Known open findings (from the screenshot scan)
- Lighting looks flat / over-bright in daytime; the sea is a pale flat plane (a water shader would help — renderer is
  `gl_compatibility`, keep it for older phones).
- Right side of the HUD has 10+ buttons; wallet pills partly cover the level/XP line; objective chevrons oversized.
- Enemies are placeholder shapes; camera can clip into walls.
- Locally flaky in a full batch run (pass when run alone): hero_aura, hero_presence, rooftop, home_flow.
  Still failing locally: `price_list_test` (Frost Edge "paid 0", probably a stale local save) and
  `sound_library_test` (ultimate sound) — not yet investigated.

## Next (in this order)
1. Enter buildings / sit and wait inside (check `scripts/interiors.gd` coverage), cars' doors.
2. Realism: water shader, tonemap/exposure/fog tuning, NPC look.
3. HUD tidy-up; then the feature list (target ~50), each pushed on its own.
