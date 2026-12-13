# Landly City — Live City from Photos (HANDOVER / CONTINUATION GUIDE)

> Read this first if you are an AI continuing this work. It is updated with every push.
> Repo: `Bqsqwadtechnologies/Bq-sqwad-game-`, branch `main`. Godot 4.x (GL Compatibility), main scene `scenes/home_page.tscn`, city scene built in `scripts/main.gd`.
> Spelling is always **Landly City** (never "Landley"/"Landlee").

## 1. Where the owner's source photos are
All design photos for the city live in **`assets/world/landly_city/reference_photos/`**.
Older sorted sources also exist in `assets/world/landly_city/{streets,landmarks,buildings,interiors,vehicles,generated_concepts,reference_videos}` — read them too, do not duplicate.
The owner's pasted prompts are in **`docs/source_prompts/`**:
- `ella_aura_star_goodshina_bq_park_prompt.txt` — Ella's aura arrival (helicopter/jet, escorts, camera, music), Star, Goodshina, BQ Park. Character work: keep each hero separate, do not mix features.
- `ai_handover_prompt.txt` — player wishes (Star pink lasers + double swords + flight, Ella green, Goodshina yellow electric + BQ Park, gold/black BQ cars, every player owns a house).

How to use a photo: open it, read every sign/spelling, identify the place type, then build that exact place in code (procedural meshes via the build kit) at a fixed coordinate registered in the places registry, make it LIVE (people walking/stopping/talking, traffic, vehicles), give it its own ambience sound, add it to the map, and add a test + note it below.

### Batch 1 (8 photos, uploaded 12 Dec 2026)
| # | File | What it shows | Game place |
|---|------|---------------|-----------|
| 1 | `grok_1789481912498.jpg` | Golden-hour boulevard, Landly City electric bus, elevated monorail, cyclists, palms, apartments, airport + helicopters | Monorail Boulevard + bus line + airfield |
| 2 | `grok_1789481907180.jpg` | Landly College glass atrium, lobby seating, staircase, "LANDLY COLLEGE" | Walk-in College Atrium interior |
| 3 | `grok_1789481903780.jpg` | Sunset aerial: hilltop tower + LANDLY sign, waterfront skyline, ornate arch, college | Hill sign, Grand Arch + Heritage Hall, waterfront |
| 4 | `grok_1789481899017.jpg` | Palm boulevard, traffic, sidewalks, apartments, cafés | Café Row |
| 5 | `grok_1789481894997.jpg` | Night lit entrance arch "WELCOME HOME", palms, luxury cars, bus | Landly City Welcome Home Gate |
| 6 | `grok_1789481886855.jpg` | Landly College among glass towers | Landly College exterior / campus |
| 7 | `IMG-20261212-WA0028.jpg` | Villas with pools, palms, Landly City sign | Landly Villas (player houses) |
| 8 | `IMG-20261212-WA0031.jpg` | Neon "LANDLY AUTO" supercar showroom, towers at night | Landly Auto + District One |

Next batches: the owner will upload ~18 more photos, 10 at a time. Put each new photo in `reference_photos/`, add a row to a new batch table, and build it the same way.

## 2. Status log (newest last) — what is PUSHED
- [PUSHED] Photos 5,7,8 copied into `reference_photos/`; prompts in `docs/source_prompts/`; this guide.
- [PUSHED] Step 1: build kit `scripts/landly_build_kit.gd` (BQBuildKit: box/cyl/sphere/text_sign/palm/lamp/person) + places registry `scripts/landly_places.gd` (BQLandlyPlaces: 25 places, exact coordinates, photo per place, distances/directions). Not wired into the game yet.
- [PUSHED] Step 2: device-clock day/night `scripts/landly_day_night.gd` (BQDayNight) + `shaders/landly_sky.gdshader` (sky gradient, sun, clouds, stars, moon). Morning/afternoon/evening/night from the player's clock; Settings Night Mode forces night; hero night light; 6 lamp lights follow the hero at night; neon/window materials glow brighter at night. Wired in `scripts/main.gd` `_build_live_landly()`. Test `tests/landly_live_city_test.gd` 10/10 pass.
- [PUSHED] Photo 1 DONE (LIVE): Monorail Boulevard in `scripts/landly_photo_districts.gd` (BQPhotoDistricts.build_monorail_boulevard): elevated guideway over the boulevard median x −140…140 at 9 m, stations LANDLY CENTRAL (x=−40) and DOWNTOWN (x=100) with lifts, platforms, waiting people; 3-car LANDLY CITY monorail train on a shared-clock timetable (same position for every online player); 3 sky-blue LANDLY CITY ELECTRIC buses inside CityLifeManager traffic; 6 cyclists (shared clock); palms + lamps both sidewalks. Screenshot harness `tests/landly_live_capture.gd`.
- [PUSHED] Photo 4 DONE (LIVE): Café Row (BQPhotoDistricts.build_cafe_row) north boulevard sidewalk x 22…56: 4 cafés (CAFÉ LANDLY, PALM BREW, SUNSET BAKERY, BLUE TIDE JUICE) with striped awnings, glowing windows, tables/umbrellas, people sitting + chatting, waiter + jogger walking.
- [PUSHED] Photo 5 DONE (LIVE): Welcome Home Gate (BQPhotoDistricts.build_welcome_gate) at z=−94 on the existing Blender arch: LANDLY CITY letters on top, gold light strips (glow at night), lamps, 8 palms, 3 luxury cars (ella_fleet models), visitors photographing, 2 police guards, walkers.
- [PUSHED] NOTE: another AI is working on the MAP (`scripts/city_map.gd`, `scripts/city_navigator.gd`, `tests/city_map_test.gd`, commit 1447dfe) using BQLandlyPlaces. Do not rewrite their map; keep BQLandlyPlaces API (PLACES, WORLD_HALF, map_pos, get_place, distance_m) stable.
- [PUSHED] Photo 3 DONE (LIVE): Grand Arch (−112,−112) with LANDLY CITY / MMXXVI inscription, gold reliefs, floodlights, fountain; Heritage Hall (−136,−112) domed colonnade; Waterfront Promenade z −138…−131 with water, railing, lamps, benches, palms, 3 boats on the shared clock, people strolling/photographing (BQPhotoDistricts.build_grand_arch_waterfront). Hilltop tower + LANDLY sign come from the existing city model.
- [PUSHED] Photo 2 DONE (LIVE): walk-in Landly College glass atrium `scripts/landly_college_atrium.gd` (BQCollegeAtrium, interior at y=−200 like Club Verde). ENTER COLLEGE at the east glass doors (−76.5,0,−40), LEAVE COLLEGE inside by the doors; wired in `scripts/city_interact.gd` (enter_atrium/leave_atrium). 3 white balcony floors, skylight, planters, benches, reception (greets the hero), 16 students. Tests: atrium checks in tests/landly_live_city_test.gd; city_interact_test still 0 failures.
- [PUSHED] Photos 6, 7, 8 DONE (LIVE) in BQPhotoDistricts: build_college_towers (2 glass towers at (−138,−52) 46 m and (−138,−27) 62 m, campus walk, palms, students); build_villa_life (9 villas from the city model get glowing pools, loungers, umbrellas, sunbathers, families, driveway cars, garden lamps; VILLAS + villa_point()); build_landly_auto (walk-in neon showroom at (110,−134), LANDLY AUTO sign, 4 supercars on rotating glowing turntables, forecourt cars, salespeople/customers).
- [PUSHED] Sounds DONE (LIVE): `scripts/landly_city_sounds.gd` (BQCitySounds, wired in main.gd _build_live_landly). Generated loops (no audio files, ~0.5 s at start): traffic along boulevard/avenue, monorail hum riding the train, café chatter + cup clinks, college murmur, gate crowd, waterfront water + arch fountain, villa birds (day only), night crickets (follow BQDayNight.night), neon buzz + beat at Landly Auto. 3D attenuation so each place sounds like itself.
- [PUSHED] Combat: another AI fixed FIRE/auto-aim among the busy city in scripts/ability_system.gd (commit 89686fb). I also raised the melee search limit in scripts/combat_system.gd (~line 52, 32 → 128). hero_combat_test, zking_store_test, city_interact_test, city_map_test, landly_live_city_test: 0 failures.
- [PUSHED] Airfield DONE (LIVE, photo 1 background): BQPhotoDistricts.build_airfield — runway x 72…148 z 128…140 with edge lights + LANDLY marking, heliport pads H1 (92,122) / H2 (112,122), BQ AIR hangar, control tower, ground crew. 2 helicopters (bq_helicopter.glb) wait, lift off, circle the city at 45 m and land (heli_state, 120 s cycle); BQ jet (private_jet.glb) taxis, takes off west, loops south, lands from the east, taxis back (jet_state, 160 s cycle). All on the shared clock; paths tested smooth. Rotor/engine sound rides on each aircraft (BQCitySounds flyers).

## 3. Remaining (do in this order, push after each)
1. Build kit + places registry (`scripts/landly_build_kit.gd`, `scripts/landly_places.gd`).
2. Device-clock day/night: morning/afternoon/night, sky shader, stars/moon, lamps lit at night, hero light (`scripts/landly_day_night.gd`, `shaders/landly_sky.gdshader`).
3. Photo districts, live (`scripts/landly_photo_districts.gd`): monorail + moving train, Landly City electric buses, cyclists, Welcome Home gate, Grand Arch + Heritage Hall, Café Row, heliport/airfield with helicopter + jet loops (shared clock so all online players see the same motion), Landly Auto + District One, villas.
4. College atrium walk-in interior (`scripts/landly_college_atrium.gd`, hook in `city_interact.gd`).
5. Location sounds (`tools/audio/make_landly_ambience.py` → `assets/audio/landly_ambience/*.ogg`, `scripts/landly_soundscape.gd`).
6. Full map (`scripts/city_map.gd`): every place, distances, tap to zoom/pan/pinch, waypoint, online players.
7. Wire into `scripts/main.gd` (`_build_live_landly()`), tests `tests/landly_live_city_test.gd`.
8. Combat fix: extra colliders crowd out auto-aim → raise query result caps in `scripts/ability_system.gd` (48→256 radius, others 128) and `scripts/combat_system.gd` (melee 128).

## 4. Known facts
- `tests/online_play_test.gd` has 2 failures already on the original game (commit 7296810): "the friend's hero appeared in the city", "the room shows 2 heroes". Not caused by city work.
- Hill LANDLY sign true position z=300 (outside the ±150 m map) — map marker clamps to north edge.
- Remote players are `OnlinePlayers/Online_<pid>` (see `scripts/online_session.gd`).
