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

### Batch 2 (10 photos, uploaded 13 Dec 2026) — owner wants every place THICK 3D, realistic, coloured, busy and moving (lots of NPCs, cars driving, people getting in/out of cars), 2026-style cars, and every place on the map
| # | File | What it shows | Game place |
|---|------|---------------|-----------|
| 9 | `IMG-20261212-WA0032.jpg` | Busy downtown crossing: DAILY MART, "Landly City Transit" bus 42, yellow + light-blue taxis, many 2026 EVs, crosswalks, bike lane, palms, apartment blocks, café umbrellas | Transit Square / Daily Mart Crossing |
| 10 | `IMG-20261212-WA0033.jpg` | Sunset Financial District: glass skyscrapers, cranes, lit "Landly City" monument sign, tree-lined avenue, "Financial District / Central Plaza" sign gantry, heavy traffic | Financial District + Central Plaza |
| 11 | `IMG-20261212-WA0034.jpg` | Clifftop luxury estates over the sea: stone castle, black glass villa, white cube villa, thatched pavilion, terracotta Mediterranean villas, infinity pools, cypress, yachts | Cliffside Estates |
| 12 | `IMG-20261212-WA0035.jpg` | "LANDLY CITY BEACHFRONT DISTRICT" boardwalk: colourful wooden houses with balconies, surfboards, crowd on the boardwalk, marina docks, boats, sailboats | Beachfront District + Marina |
| 13 | `IMG-20261212-WA0037.jpg` | Night neon "LANDLY CITY CASINO & HOTEL", HOTEL TOWERS, CASINO, VALET, wet street, Ferrari/Lambo/McLaren/Rolls/G-wagon line-up | Casino & Hotel Towers |
| 14 | `IMG-20261212-WA0038.jpg` | LANDLY COLLEGE LIBRARY plaza: fountain, lawn, trees, students, DAILY GRIND CAFE, Coffee·Bagels·Pastries, CAMPUS BREW, NORTHGATE BREW, bike racks, bus shelter | College Library Square |
| 15 | `IMG-20261212-WA0039.jpg` | Evening luxury shopping street: LANCEL, CAFE ORIOLE, PATISSERIE ALMONDE, SUSHI & GRILL, GUARDIAN WATCHES, terraced balconies, palms, lanterns, traffic | Landly Avenue (luxury shopping) |
| 16 | `IMG-20261212-WA0040.jpg` | Aerial: hill-top LANDLY CITY arch, highways/interchanges, airport terminal with jets, harbour with cranes + containers, marina | Airport terminal + Cargo Port |
| 17 | `IMG-20261212-WA0041.jpg` | "LANDLY CITY POLICE STATION · POLICE HEADQUARTERS · PRECINCT 12", LCPD badge, police SUVs, police motorbikes, officers, MAIN ST | Police HQ Precinct 12 |
| 18 | `IMG-20261212-WA0042.jpg` | "Landly City General Hospital", rooftop helipad, EMERGENCY bays, ambulances, palms, residential streets | General Hospital |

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
- [PUSHED] Combat: another AI fixed FIRE/auto-aim among the busy city in scripts/ability_system.gd (commit 89686fb). I also raised the melee search limit in scripts/combat_system.gd (~line 52, 32 → 128). hero_combat_test, ziking_store_test, city_interact_test, city_map_test, landly_live_city_test: 0 failures.
- [PUSHED] Airfield DONE (LIVE, photo 1 background): BQPhotoDistricts.build_airfield — runway x 72…148 z 128…140 with edge lights + LANDLY marking, heliport pads H1 (92,122) / H2 (112,122), BQ AIR hangar, control tower, ground crew. 2 helicopters (bq_helicopter.glb) wait, lift off, circle the city at 45 m and land (heli_state, 120 s cycle); BQ jet (private_jet.glb) taxis, takes off west, loops south, lands from the east, taxis back (jet_state, 160 s cycle). All on the shared clock; paths tested smooth. Rotor/engine sound rides on each aircraft (BQCitySounds flyers).

- [PUSHED] Moving camera DONE: `scripts/landly_city_flyover.gd` (BQCityFlyover) — 24 s cinematic flight on first city entry each session: Welcome Home Gate → monorail → Café Row → Grand Arch/waterfront → College → villas → lands behind the hero, then the normal follow camera takes over. Tap/click/key skips. Skipped in headless/test runs. Wired in main.gd _build_live_landly; tested.

- [PUSHED] Batch 2 photos 9-18 saved in `reference_photos/` (table in section 1).
- [PUSHED] Batch 2 step A — CITY GROWS TO +-270 m: new Blender script `tools/city_builder/build_expansion.py`
  -> `assets/world/landly_city/models/landly_expansion.glb` (loaded in `scripts/main.gd` next to landly_city.glb).
  It execs build_city.py's materials/helpers (apartment, tower, palm, car...) and builds: new ground band
  150..270 m, roads (Landly Ring Road centre |157| half 5; boulevard east to 270 and west to the beach at -240;
  avenue south to -270; Airport Road x=0 north; Financial Street x=215; Transit Street z=-205), lane markings,
  zebra crossings, palm medians, street + traffic lights, SEA west of x=-240 and a HARBOUR where x<-165 and
  z<-165 (seawall quay edges), outer grass + trees, and the new invisible walls (edge + water). District
  builders go in `tools/city_builder/expansion_districts.py` (register(g) adds functions to g["DISTRICTS"]).
  build_city.py: `EXPANDED` (env LANDLY_EXPANDED, default on) skips the old plain + walls at 150 m, moves
  the hills out by 240 m, opens the west hills onto the sea and moves the LANDLY hill sign to z=560.
  BQLandlyPlaces.WORLD_HALF = 270 (+ SHORE_X, HARBOUR); BQEllaRoads has the new roads (routes/map/convoys use
  them); the map draws the sea + harbour. Day/night uses ACES tone mapping (no more washed-out daylight).
  Rebuild: `python3 tools/city_builder/make_textures.py /tmp/citytex` then Blender 5.1.1 for both scripts.
  Blender in a bare Linux sandbox needs X11 libs (nix: xorg.libX11 libXrender libXxf86vm libXfixes libXi
  libXext libxkbcommon libSM libICE zlib libglvnd fontconfig.lib freetype stdenv.cc.cc.lib) on LD_LIBRARY_PATH.

- [PUSHED] Batch 2 step B — 2026 CARS: `tools/city_builder/vehicles_2026.py` + `build_vehicles_2026.py` model
  ev_sedan, ev_crossover, supercar, luxury_suv, grand_coupe, police_suv, ambulance (LED light bars, flush handles,
  glass roofs, aero wheels; police/ambulance liveries + sirens) -> `models/vehicles/<kind>.glb`. city_life.gd
  traffic mixes them in (FIXED_LIVERY keeps taxi/bus/police/ambulance colours). Visual check:
  `tests/vehicle_showroom_capture.gd`.

## 3. Remaining — CONTINUE FROM HERE (in this order, push after each)
**Batch 2 (photos 9–18) is IN PROGRESS** — see status log for which are pushed.

Everything from batch 1 (8 photos) is built, live, tested and pushed (see status log above).
What is left:
1. **Next photo batches.** The owner will upload ~18 more photos, 10 at a time. For each: save it in
   `assets/world/landly_city/reference_photos/`, add a row to a "Batch 2" table in section 1, register
   the place in `scripts/landly_places.gd` (exact coordinates, free ground; check `tools/city_builder/build_city.py`
   ROADS, apartments, towers, villas before choosing a spot), add a `build_<place>()` in
   `scripts/landly_photo_districts.gd` (people with `K.person`, signs with `K.text_sign`, night glow with
   `K.mat(..., night=true)`/`K.neon`), add a sound spot in `scripts/landly_city_sounds.gd`, add checks
   to `tests/landly_live_city_test.gd`, a screenshot spot in `tests/landly_live_capture.gd`, then push.
2. ~~Moving camera~~ DONE (see status log). Possible extra: replay button in Settings.
3. **Map:** another AI owns `scripts/city_map.gd` / `scripts/city_navigator.gd` (zoomable full map,
   one target, route arrow). It reads `BQLandlyPlaces`, so new places appear automatically. Do not
   rewrite it; only add places to the registry.
4. **Polish found in screenshots:**
   - a tree from the Blender city model stands inside the Landly Auto showroom (110,−134): add an
     exclusion box for x 94…126, z −146…−120 in `scatter_trees_outer()` (build_city.py) and rebuild the
     glb, or hide that mesh at runtime;
   - daytime horizon is still a little washed out (tune `scripts/landly_day_night.gd` keys);
   - sound loops take ~0.5 s to generate at start; could be cached to `user://`.

## 5. How to work on this repo (tools the previous AI used)
- Download: GitHub connector → `GET /repos/Bqsqwadtechnologies/Bq-sqwad-game-/tarball/main`, extract.
- Godot 4.7.2 headless: `godot --headless --path . --import` (needed after adding a new `class_name`),
  then tests: `godot --headless --path . -s tests/landly_live_city_test.gd` (also run
  `tests/hero_combat_test.gd`, `tests/city_interact_test.gd`, `tests/city_map_test.gd`, `tests/ziking_store_test.gd`).
- Screenshots: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/landly_live_capture.gd -- <spot,spot>`
  (spots listed at the top of that file; output `/tmp/live_shots/*.jpg`).
- Push: `tools/ai/ghpush.py "message" file1 file2 ...` (Git Data API through the Lovable GitHub
  connector, `GH_CONNECTION=<connection id>`). It refuses to push a file another AI changed since your
  last push — download theirs, merge, then push. Other AIs push to `main` at the same time (map, Ziking store, combat).

## 4. Known facts
- `tests/online_play_test.gd` has 2 failures already on the original game (commit 7296810): "the friend's hero appeared in the city", "the room shows 2 heroes". Not caused by city work.
- Hill LANDLY sign true position z=300 (outside the ±150 m map) — map marker clamps to north edge.
- Remote players are `OnlinePlayers/Online_<pid>` (see `scripts/online_session.gd`).

## Batch 2 status (Dec 13 2026)

- `7c5fbfd`: the 10 batch-2 photos are built in `tools/city_builder/expansion_districts.py` (11 district builders) and exported by
  `build_expansion.py` as **two** files: `landly_expansion.glb` (west half + parked cars) and `landly_expansion_east.glb`
  (east half). They are split to stay under the push size limit. `scripts/main.gd` loads both.
  Rebuild: `blender --background --factory-startup --python tools/city_builder/build_expansion.py -- assets/world/landly_city/models/landly_expansion.glb`
- Colours in `_materials()` are written as on-screen sRGB and converted with `_lin()`. Use `mkc()` for new solid colours, or they look washed out.
- `550d975`: 11 new places in `scripts/landly_places.gd`, which the map, routes and missions pick up.
- `731ac6e`: `scripts/city_life.gd` `_build_expansion_routes()` (traffic on all EROADS) and `_init_expansion_people()`.
  New routes are appended **after** the core ones because `landly_photo_districts.gd` uses route indices 2 and 3 for its buses.
- Done since: district ambient sounds (`5f6769c`), car driving mode + pictogram buttons (`e68e42a`),
  visible "Ziking" spelling + password-protected admin dashboard (`1e49c62`).

## Batch 3 status (Dec 13 2026)

- Photos WA0043–WA0050 (WA0048 = duplicate of WA0047) are in `assets/world/landly_city/reference_photos/`.
- Built at runtime in `scripts/landly_batch3.gd` (`BQLandlyBatch3`, created in `main.gd` `_build_live_landly()`).
  The city grew: **east strip x 270..430** (z -430..270) and **south strip z -270..-430** (x -165..430).
  `BQLandlyPlaces.WORLD_HALF` = 430; `city_car.gd` / `ella_vehicle.gd` clamp to x -266..426, z -426..266.
- `open_old_edge()` cuts the old invisible walls at x = 270 and z = -270 out of the GLB collision at load time;
  new edge walls are in `build_walls()`. Roads: Boulevard + Transit Street extended east, Avenue extended south,
  East Parkway x=290, Harbour Road z=-290, Stadium Drive z=130, Neon Strip z=-100 (also in `ella_roads.gd` for directions).
- Places (ids): `intl_airport` (WA0043), `stadium` (WA0044), `city_hall` + `fire_station` (WA0045), `harbour` (WA0046),
  `central_park` (WA0047), `rail_yard` (WA0049), `nightlife` (WA0050).
- Motion on the shared Unix clock (same for every player): airliner take-off / circuit / landing / taxi (`airliner_state`),
  fire engine call-outs with flashing lights (`fire_call_state`), supercars on the Neon Strip, port trucks, 3 freight trains,
  crane trolleys, bobbing marina boats, boats in the bay, paddle boats, swings, roundabout, flags, fountain.
  ~170 people (fans, diners, travellers with suitcases, shoppers with bags, yard workers in vests, bouncers and queues), ~100 cars.
- Sounds: `BQCitySounds.build_batch3()`. Test: `tests/landly_batch3_test.gd`. Screenshot spots `b3_*` in `tests/landly_live_capture.gd`.
- Next ideas: through-traffic on the new roads in `city_life.gd`, a swimming pool with swimmers when a photo shows one.
