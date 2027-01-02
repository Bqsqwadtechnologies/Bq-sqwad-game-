# CONTINUE HERE — BQ SQWAD handover (read this first)

## ▶ 2 Jan 2027 (d) (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — WEAK PHONES + START BUTTON

- Home page: every "DEPLOY" label now says **START** / **START MISSION** (owner asked).
- `scripts/bq_graphics.gd`: `weak_gpu()` — entry-level Android GPUs (Mali-G31/G51/G52/G57/T/4xx, Adreno 3xx-5xx and
  610/612/613/619, PowerVR/GE8xxx, IMG BXM) start on **LOW** on first run (Compatibility renderer, no shadows, short draw distance).
  Checked in `tests/graphics_test.gd` (strong GPUs such as Adreno 660/740 and Mali-G710 keep their quality).
- `scripts/game_settings.gd`: phones that start on LOW default to **30 FPS** (less heat/throttling). Player can still change it.
- `export_presets.cfg`: **64-bit only** (armeabi-v7a off) → smaller download. Google Play requires 64-bit anyway; very old
  32-bit-only phones can no longer install it.
- Tests passed: graphics, home_flow, settings, phone_pass.
- OPEN (not solved): headless, the first frame after the mission appears still takes ~300-450 ms. Roads are ~85 ms of it.
  Timing every GDScript function, the rest is NOT in game scripts: it happens inside the engine between the deferred calls and
  drawing, and only while the hero (Player) and its kits exist (freeing all Player children → 2 ms; no single child is the cause).
  Not nodes count (~1.5k), not skeletons/animation caches, not text, not threaded texture loads, not material variants.
  Next AI: use Godot's remote profiler (Visual Profiler) or a real phone trace to find it. Covered by the loading ring meanwhile.

## ▶ 2 Jan 2027 (c) (Lovable chat a7404d28, owner Isaac) — FASTER LOADING
- OWNER ORDER: "make loading fast", then keep improving the game.
- MEASURE FIRST: `tools/ai/flow_time.gd` runs the real path splash -> home -> DEPLOY -> streamed city and prints
  every frame > 50 ms per stage. Before (headless desktop): splash 544 ms, home 335 ms, DEPLOY 1066 ms freezes.
- DEPLOY: BQPreloader now also loads (3 at a time, background threads) every file the mission used to load on the
  main thread: cars, gang + citizen GLBs, animation libraries, city photos, props (data/mission_preload.txt,
  re-record with `GODOT=... sh tools/ai/record_preload.sh`) + the chosen hero's GLB/anims.
- city_interact `_setup`: parked cars + taxis + drivers spawn 2 per frame nearest the hero first (was ~215 ms in
  one frame). `cars_ready` / signal `cars_spawned` when all are in.
- SPLASH -> HOME: `BQPreloader.warm_home()` decodes the ~20 home photos (data/home_preload.txt) behind the splash
  bar; home_page builds the MISSION list and CHARACTER window (3D showcase) the first time they open
  (`_keep_notice_on_top()` keeps the notice banner above them). Home setup 435+380 ms -> 152+27 ms.
- mission_hud `_update_distance_tracker` no longer errors every frame when there is no current_scene.
- After: splash ~230 ms, DEPLOY ~160-290 ms worst frame. Tests: home_flow, hero_arsenal, car_seats,
  car_gun, ella_store_ops, hero_advanced pass. car_combat_test / car_window_test fail the SAME way with the
  old one-frame car spawn (not caused by this) - look at them next.
- STREAMED CITY: store signs now `_flush_tail_async` (nearest first, SIGNS_PER_FRAME 20 - a Label3D shapes its text
  later in the frame, so the ms clock alone missed it: 133 ms -> gone). Island horizon `build_async()` one part per
  frame on phones (signal horizon_built); PC/tests still `build()`. phone_pass, horizon, weather, city_v2,
  city_walkin, mission_sites, traffic_enter, home_flow pass.
- NEXT (measured after d0fba18): the first 2 frames of the mission are still ~330 + ~340 ms (desktop headless).
  Frame 1 = city `_build_roads` 66 ms + ~260 ms NOT explained by node counts (script work in some deferred
  `_setup`/`_hook` - candidates hero_aura, hero_arsenal, gameplay_hud, city traffic, minimap). Time each deferred
  call to find it. Also horizon skyline part ~66 ms, car_combat/car_window test failures.

## ▶ 2 Jan 2027 (b) (Lovable chat a7404d28, owner Isaac) — ENEMY TACTICS, MOBILE AIM, MISSION 13
- ENEMY AI: NEW `scripts/bq_tactics.gd` (class BQTactics, static). Difficulty Easy/Normal/Hard (Settings >
  "Enemy difficulty", saved `gameplay/difficulty`) x mission tier (`tier_health` meta) -> `skill()`; reaction time,
  cover chance, flank share, aim spread (wider vs a running hero). Cover search = ring of ray-tested spots the hero
  can't see, max 2 searches per physics frame for the whole city. Flanking: engaged enemies (group `bq_engaged`) get
  slots round the hero (`flank_angle`), run round him with `flank_step()`, then strike/shoot from the side or back.
  enemy_prototype.gd: hurt/reloading gunmen take cover, peek out, shoot, go back; spread + reaction delay.
- BIG BUG FIXED: enemy `_has_line_of_sight()` did `query.exclude.append()` (exclude is a COPY) so the ray always hit
  the hero and gunmen never had "line of sight". Gunmen now really shoot when they see you.
- MOBILE AIM: NEW `scripts/bq_aim.gd` (class BQAim). Settings > Aim sensitivity (while holding FIRE/weapon or
  scoped), Responsive look (quick swipes accelerate up to x1.7), Aim assist Off/Light/Strong (auto-aim cone +
  gentle camera pull while FIRE is held, never scoped, never through walls: `BQAim.has_los` now gates
  ability_system `_auto_aim_target`). mobile_controls `_apply_camera_drag(relative, aiming)` + `_aim_assist_tick`.
- NEW STORY MISSION 13 "Break the Jam" (Chapter 4, type "uplink", Central Park (36,40)): ACTION plants the BQ uplink
  (`scripts/uplink_set_piece.gd`, BQUplinkSetPiece), 75 s upload only while the hero stays in the 12 m blue ring
  (pauses outside), 3 waves from different sides at 0/35/70 %, sky beam brightens, at 100 % the EMP shock ring
  sweeps 70 m and drops every attacker. 1100 XP + 260 BQ credits (tier scaled).
- FIX: career missions now PAY the BQ credits their card promised (mission_system complete_current_mission).
- FIX: BQCatwalk crashed (infinite loop, exit 134) on compressed walk clips -> builds on `_editable_copy()` now.
- Tests: enemy_tactics_test, aim_assist_test, uplink_mission_test, story_missions_test (13 missions / 4 chapters),
  t50_escort_test and ~25 more pass (pushed 9efbb69).
- TEST FIXES (2 Jan, later): car_combat_test now drives from the Central Park lawn (36,40) and clears stray world
  enemies (city blocks stood between the car park and the test enemies). hero_weapons100_test turns BQCloud off
  (the test device's CLOUD save handed back all 100 weapons, so W2 stayed empty) and fires from the park (the
  Portal Gun correctly stopped at a building at the origin). Both: 0 failures. Game code unchanged.
- LOADING HITCH FIXED: the 230-370 ms frozen frame while the streamed city appeared was a NEW SHADER VARIANT
  built on first draw of an untextured material ("paint", then "lamp"). Fix in bq_city.gd: every untextured
  material gets a 4x4 white albedo texture (`_white()`; lamp also uses it as emission texture) so it shares the
  photo materials' shader, and `_warm_materials()` shows each material on a 2 cm quad under the ground, 2 per
  frame, before chunk meshes attach. Headless longest frame now 55-83 ms (was 206-370); phone_pass_test now
  also checks the WHOLE frame (< 150 ms), not only the city's own slice. RULE: never add a city material
  without a texture - give it _white().

## ▶ 2 Jan 2027 (a) (Lovable chat a7404d28, owner Isaac) — PHONE PERFORMANCE PASS
- OWNER ORDER: stop the hangs + long loading, shrink the game MB, low-end phone mode, FPS counter, stream the city.
- TEXTURES: `tools/ai/phone_textures.py` rewrites .import files: 3D textures (city photos, skins) = VRAM compressed
  (ETC2/ASTC on phones) + mipmaps, skins capped 1024; UI/reference photos = lossy 0.82, max 1280. Re-run it after
  adding new images. (Before: every image was imported lossless/uncompressed = huge GPU memory.)
- ANIMATIONS: 34 animated GLB .import files now `compression/enabled` on their AnimationPlayer (Ziking imported
  scene 4.27 MB -> 2.64 MB). `tools/ai/compress_retarget.gd` compresses assets/animations/retarget/*.res
  (8.4 MB -> 2.5 MB) but KEEPS `walk` uncompressed because BQCatwalk reads/rewrites walk keys.
- Removed duplicate star_coloured.glb / goodshina_coloured.glb; `ella_ops.call_teammate()` uses the main hero GLB.
- LOW quality (BQGraphics): Compatibility renderer (restart), NO sun shadows (`shadows_allowed()`, honoured by
  landly_day_night), city draw distance x0.65 (`view_scale()`, used by BQCity._flush + BQHorizon skyline).
  First launch on a weak phone (no Vulkan, <4.5 GB RAM or <=4 cores) auto-picks LOW (`_auto_pick_first_run`).
- CITY STREAMING: on phones/web (`BQCity.wants_stream()`, tests can set `BQCity.force_stream`) main.gd calls
  `city.build_async(player pos)`: same RNG order = identical city, ~7 ms of work per frame, chunks nearest the hero
  turned into meshes first, waits for facade textures without blocking; emits `built`, then the horizon is built.
  "Building Landly City NN %" label meanwhile. PC + tests still use the one-shot `build()`.
  Known: one ~110 ms physics step when the first big collision chunk arrives (desktop numbers).
- FPS overlay (Settings > Show FPS counter): FPS, slowest frame, draw calls, triangles, quality + renderer,
  RAM, VRAM, hitches — colour green/yellow/red. Ask the owner for these numbers from his phone.
- `tools/ai/startup_time.gd` prints scene load / _ready / worst-frame timings. tests/phone_pass_test.gd RESULT OK.
- NOT DONE: real-phone measurement, APK size measurement (needs an export), Android 32-bit ABI still on.

## ▶ 31 Dec 2026 (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — LIVE WEATHER
- NEW `scripts/bq_weather.gd` (class BQWeather, created in main.gd `_build_live()` right after DayNight).
  Shared schedule: every 600 s slot of unix time -> clear 45% / cloudy 25% / rain 20% / storm 10%
  (`state_for_slot`, same on every phone), 40 s blend. `force("storm")` / `force_now()` / `force("")` for tests/missions.
- BQDayNight.refresh() now calls `weather.apply_lighting()` (cloud_cover, sky `storm`, fog add, sun dim, no shadows
  in storms); clock label shows ☁ CLOUDY / 🌧 RAIN / ⛈ STORM.
- Rain = ONE mesh of 2400 streaks animated in shaders/landly_rain.gdshader (box follows the camera, no particles);
  half the drops on LOW quality. An upward ray twice a second hides rain under roofs / indoors (and DayNight.indoors).
- Wet streets: BQCity `_mat` road/asphalt/sidewalk/cobble/paint/dirt get darker + glossy (soak ~40 s, dry ~4 min).
- Lightning: random strike 7-22 s apart in storms, jagged additive bolt 450-1600 m away, sky `flash` + ambient flash,
  thunder (existing sfx thunder_0/1) delayed distance/343. Rain loop assets/audio/sfx/rain_loop.ogg (ffmpeg pink noise).
- Sky shader: new uniforms storm / flash / flash_dir. Sea wave_strength follows the weather.
- FIX: tree crown horizontal card now material "leaves_top" (CULL_BACK) - the black smear across tree crowns seen from
  the street is gone.
- TESTS: tests/weather_test.gd RESULT OK. Screenshots: tools/ai/weather_shots.gd -- /tmp/out storm 14.0
- NEXT ideas: neon screens downtown, boardable boat, rain splashes / puddle reflections on HIGH, real-phone FPS check.

## ▶ 30 Dec 2026 (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — ISLAND HORIZON
- OWNER ORDER: "do what you want, make the game mind-blowing, mind-blowing design, no Blender".
- NEW `scripts/bq_horizon.gd` (built in main.gd `_build_world()` right after BQCity): Landly is an ISLAND city.
  Beach ring 300-326 m (Poly Haven CC0 coast_sand_01 -> assets/city/real/sand*.jpg), wooden boardwalk 326-334 m
  with railing + glowing lamps, invisible 12 m sea wall at 334 m (BeachCollision), 71 palms (one MultiMesh),
  sea ring out to 7 km (shaders/landly_water.gdshader, night uniform driven once a second), mainland hills/rock/snow
  ring 0.95-3.1 km (FastNoiseLite heights, vertex colours) + a small mainland town with lit windows,
  LANDLY BAY BRIDGE (orange suspension bridge north from x=0, towers at z=-620/-1040, beacons), lighthouse islet
  at (725,0,300) with a night beam, 6 boats on rounded-square routes (r 400-820 m).
- FAR SKYLINE: BQCity `_block` now records every building block in `skyline`; BQHorizon draws them as boxes with
  shaders/landly_skyline.gdshader (lit window grid at night) from 440 m on (city meshes end at 480 m).
- SKY: landly_sky.gdshader clouds now have sun-lit rims, grey bellies, cirrus and a horizon haze band; day fog a bit
  thinner (0.0005-0.00058) so the mountains show. Env fog_aerial_perspective 0.55.
- BUDGET: horizon 33 k triangles, no real lights, per-frame work = 6 boat transforms + beam rotation.
- TESTS: tests/horizon_test.gd RESULT OK (walk to the sea wall on all 4 sides, boats move, beam night/day).
  city_walkin, city_v2, mission_sites, traffic_enter, car_seats, hero_walk, perf_guard, camera_wall, t50_escort,
  tier50_mission, context_button all pass. Screenshots: tools/ai/horizon_shots.gd -- /tmp/out <hour> (Xvfb+opengl3).
- NEXT ideas: weather (rain/storm with lightning, wet roads), neon billboards downtown, boats you can board,
  walkable bridge, real-phone FPS check.

## ▶ 28 Dec 2026 (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — WALK-IN CITY + ENTERABLE TRAFFIC
Owner: "make me able to walk into ALL of them ... make it workable before you move on ... finish everything about
that place before you go to another side ... cars enterable ... change the mission locations". NO BLENDER.

DONE + TESTED (slice 1, scripts/bq_city.gd):
- EVERY generated building (751) now has a real street door (reveals, dark threshold) and a hollow ground floor
  with inner walls, floor, ceiling and wall collision (`_hollow`). Phone budget: inner walls / furniture / stairs
  are built LAZILY per 60 m cell around the hero (`_later`, `build_interiors_near`, one cell per 0.2 s in
  `_process`), 95 m visibility range, no shadows, self-lit interior materials (no real lights).
- SHOPS (every high-street block): counter + themed fit-out; the action button at the counter really opens:
  OPEN GUN STORE / OPEN HERO STORE -> HeroArsenal.open_store(); HIRE AGENTS -> pause menu agents page;
  ORDER FOOD -> café menu (coins via city_interact._spend, heals). Store sign over the door (Label3D).
  A rigged citizen shopkeeper appears behind the counter of the store you walk into (one at a time).
- OFFICES + TOWERS: lobby (reception, sofas) and a LIFT on the back wall -> walled roof (1.1 m parapet = sniper
  cover) with a lift hut; LIFT DOWN brings you back. Bodyguards/agents near you ride along.
- HOUSES: two real storeys: living room + kitchen (EAT), stairs (walkable ramp collision) through a slab opening
  with a banister, bedroom upstairs with a bed (REST = full heal).
- WAREHOUSES: 4.4 m loading door, racks and crates inside.
- New CC0 ambientCG interior photos in assets/city/real/ (floor_wood/tile/carpet/marble, wall_plaster).
- city_interact.gd: city spots are checked first in `_refresh_context`; `do_action` hands them to BQCity.do_action.
- TRAFFIC (scripts/bq_city_traffic.gd): every traffic car is enterable. Nodes are `Car_NN_<model>` (street_kind),
  `vehicle_pool` exposes the cars, a car stops when the hero is within 4.2 m, borrow_street_car() swaps it for a
  drivable BQCityCar of the same model facing the same way (`nose_minus_z` meta), and it leaves the traffic loop.
- Tests: tests/city_walkin_test.gd (hero-size capsule walks through shop doors to all 4 store counters, café menu +
  shopkeeper, gun store opens; house door -> stairs -> upper floor -> REST -> back down and out; lobby -> lift ->
  roof is solid and parapet holds; warehouse door) RESULT OK. tests/traffic_enter_test.gd RESULT OK.
  Also re-run OK: city_v2, car_seats, context_button, camera_wall, hero_walk, perf_guard, t50_escort, coin_vehicles.
- Build time headless here: geometry ~0.7 s (was ~0.55 s), ~116k triangles at start (interiors add as you walk).
  NOT tested on a real phone yet.

OPEN (next slices, in order):
1. DONE (slice 2): mission spots moved INTO the city (T35 x-110, T40/T42 z+150, T43/T45 single spots, T46+T50
   airport to apron 232,-220 / taxi x 256, T47 casino strip x-160, T49 fort -128,-200). bq_city.gd MISSION_SITES
   leaves an open paved square at every mission spot (no building). tests/mission_sites_test.gd checks every
   Vector3 const of every tier script is on the map and in the open - add a MISSION_SITES entry when you add a
   mission spot. Tier 35/40/42/43/45/46/47/49/50 mission tests: 0 failures.
2. DONE (slice 3): office/tower floors. bq_city.gd `_shaft` makes the shaft hollow (4 wall boxes) with up to 3
   real floors (first, middle, top; STOREY 3.6 m; solid filler between them, nothing to fall into). Each floor:
   carpet, plaster walls, ceiling, desk rows + monitors, water cooler, lift doors (`_office_floor`, lazy-built).
   The lift is ONE menu now: TAKE LIFT -> "Which floor?" LOBBY / FLOOR n / ROOF (`_lift_menu`, `_move_hero`,
   bodyguards ride along). One floor per building has a street BALCONY (`_balcony`, 1.1 m steel railing, sniper
   perch): STEP OUT ON BALCONY / GO BACK INSIDE (spot kind "door"). City now: 597 buildings, 527 office floors,
   207 balconies, 204 lots left open as mission plazas; build ~660 ms headless, ~9.6k collision boxes.
   tests/city_walkin_test.gd covers lobby -> lift menu -> floor -> walk -> balcony rail -> lift -> roof.
3. Shops: café/outfit counters could get their own item lists; agency uses the pause menu page.

## ▶ 26 Dec 2026 later (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — LANDLY CITY v3 "REAL 3D"
- OWNER: "these are not real 3D, I need real 3D design, go and get them" (still: NO Blender, phone must not hang).
- REPLACED the cartoon Kenney kit (assets/city/kenney/** DELETED). Same street plan / API (ROADS, KEEP_CLEAR,
  district_at, on_road, ella_roads router unchanged), but every surface is now a real photo:
  * assets/city/real/ = ambientCG CC0 photo-scanned PBR (facades Facade001/006/018A-025A with normal maps + night
    window EMISSION maps, Road007 asphalt with lane lines, PavingStones, Grass004, roof tiles, concrete, corrugated
    steel, bark) resized to 1024/512 px (~5.9 MB). house_*/shop_*/tree_canopy are composed from those photos by
    tools/ai/compose_city_textures.py (sources in /tmp/acg when re-run: download the 1K-JPG zips from ambientCG).
  * assets/city/props/ = Poly Haven CC0 scans: painted_wooden_bench, rollershutter_door, utility_box_01 (MultiMesh).
  * traffic (bq_city_traffic.gd) now uses the game's own real-size cars in assets/cast/vehicles (no bus: too long).
- GEOMETRY (scripts/bq_city.gd, generated, no modelling): towers with shop podiums, setback crowns, cornices and
  rooftop plant rooms; offices; high-street shops with awnings; 2-storey houses with gable roofs, steps, drives;
  warehouses with shutter doors; container stacks; tanks + chimney; raised kerbs/pavements; zebra crossings;
  street lamps (140 of them are "bq_street_lamps" markers for the day/night light pool) and signals; fountain, pond.
  NOTE Godot front faces are CLOCKWISE: `_quad()` takes a-b-c-d counter-clockwise around its normal and emits reversed;
  `_tri()` fixes winding itself. Facade/lamp/shop materials glow at night (BQCity._process, once per second).
- PHONE: one ArrayMesh per (120 m chunk x material) built from packed arrays (no SurfaceTool), tangents computed
  inline, textures stream in with ResourceLoader.load_threaded_request while geometry is generated. Headless:
  758 buildings, 954 trees, 518 meshes + 40 prop batches, ~372 k triangles whole city (v2 was ~1.8 M), built in
  ~370 ms (v2 144 ms, first v3 draft 1.2 s). Still NOT measured on a real phone/APK.
- TESTS: tests/city_v2_test.gd RESULT OK (also checks every surface has a photo texture; hero-landing check now waits
  for the Aura drop), car_seats_test 0 failures, t50_escort_test 0 failures. Screenshots: tools/ai/city_shots.gd
  with Xvfb + opengl3 (see LD_LIBRARY_PATH wrapper idea in chat; the "industry" view is overridden by the player cam).
- NEXT: APK phone FPS check; walk-in interiors for landmarks; re-point Tier 35–50 targets; cycling traffic lights;
  more Poly Haven low-poly street props (keep each < 5 k tris).


## ▶ 26 Dec 2026 (Lovable chat a7404d28) — LANDLY CITY v2 (superseded by v3 above)
- OWNER ORDER: "rebuild the city from free lightweight downloaded 3D, NO Blender, professional, phone must not hang".
- ASSETS: Kenney CC0 kits (City Kit Commercial / Suburban / Roads / Industrial, Car Kit) in assets/city/kenney/**
  (License.txt in each folder, ~9.7 MB, 92 GLBs). 1 kit unit = 8 m for buildings/roads; car kit x1.75.
- CITY: `scripts/bq_city.gd` (BQCity, built in main.gd `_build_world()` under World). 528 m square, 8 m road grid at
  x/z = ±72, ±120, ±168, ±216, ±264 (BQCity.ROADS). Central Park in the middle (spawn, fountain, pond, missions,
  helicopter, parked cars all stay open: BQCity.KEEP_CLEAR); boulevard shops; downtown towers ring; midtown;
  suburbs WEST (houses, yards, fences); industrial EAST (warehouses, containers, tanks). Street lights, traffic lights.
- PHONE SAFETY: every model is a MultiMeshInstance3D batch per (120 m chunk, model) with a visibility range; collision
  = boxes in one StaticBody3D per chunk; no lights/particles/scripts per building. Measured headless: 752 buildings,
  958 trees, 4066 models in 507 batches, built in ~144 ms; whole-city triangles ~1.8 M (culled by distance/frustum).
- LIFE: `scripts/bq_city_traffic.gd` 16 car-kit cars drive the right lane of the grid with junction curves and
  brake for the hero / car ahead (far cars update 1 frame in 4); 12 citizens walk park + boulevard routes.
- ROADS: `scripts/ella_roads.gd` is now a real grid router (snap / route / point_along) on the right lane.
- TESTS: tests/city_v2_test.gd (RESULT OK), car_seats, t50_escort, camera, ella_character passed (ella_character failed
  once on a cold first run, then passed 3/3). Screenshots: `tools/ai/city_shots.gd` (needs OpenGL + Xvfb).
- NEXT: phone test (APK) and FPS check; walk-in interiors for a few landmark buildings (BQ HQ, a mall) from kits;
  re-point Tier 35–50 mission targets to new districts; traffic lights cycling; optional low-poly LOD for far towers.


## ▶ 25 Dec 2026 evening (Lovable chat a7404d28, owner Isaac) — LATEST, READ FIRST — LANDLY CITY REMOVED
- OWNER ORDER: "flush the entire city … leave all the characters, bodyguards, powers, coins … I'm rebuilding
  the city. No Blender." Everything below this section that talks about city districts, homes, interiors,
  stadium, terminal, towers, lifts, swimming, boats, monorail, airliner, Club Verde, traffic, crowds is HISTORY.
- DELETED: assets/world/** (city GLBs, megakit, Poly Haven textures, interiors kit, reference photos/videos),
  ~45 city scripts (landly_* except landly_human_npc / landly_objective_marker / landly_day_night, city_life,
  city_map, city_navigator, city_props, city_landmarks, city_wear, bq_city_glb_cars, pro_city_asset_injector
  (autoload removed), water_look, club_verde, bq_monorail/transit/boat/paddle_ride, bq_lift, bq_home_kit,
  bq_tv, hq_hero_display, tier49_district, bq_plot_clear, swimming), tools/city_builder, tools/nature,
  tools/interiors, tools/city_cars, city data/plots, city docs, ~40 city-only tests.
- KEPT + MOVED: guards / citizens / police / pilots -> assets/cast/people, gang -> assets/cast/enemies,
  cars + helicopter -> assets/cast/vehicles, Ella fleet -> assets/cast/ella_fleet (all paths rewritten).
- NOW: scripts/main.gd `_build_world()` makes ONE flat 600 m ground ("World" node, collision box). Heroes,
  powers, weapons, wallet/coins, bodyguards, Ella entourage/convoy, cars, helicopter, Aura entrances, tier
  missions, day/night clock all still load. `scripts/ella_roads.gd` is a straight-line stub (same API) until
  the new city has roads. Tier 49 runs without its district (use_base = false). No city map node.
- BUILD THE NEW CITY under the "World" node with light GDScript geometry (no Blender), small pieces, test on
  phone after each district. Workflows no longer download the ModKit city pack.


## ▶ 25 Dec 2026 afternoon (Lovable chat d2593ec8, owner Isaac) — LATEST, READ FIRST
- Test APK on eb7e7c7 = SUCCESS (run 51781241621, artifact 17847776346).
- [x] BASE-CITY FRAME COST FOUND: script ticks are only ~4 ms of the ~27 ms idle frame (`tools/ai/profile_city.gd`
  times every ticking script directly). `tools/ai/profile_engine.gd` A/B-pauses engine classes: the ~373 citizen
  AnimationPlayers (260 of them >150 m away) cost ~8-12 ms. NEW `scripts/bq_crowd_anim_lod.gd` (BQCrowdAnimLOD,
  one node on the root, citizens register in `LandlyHumanNPC._ready`): on screen and <45 m (or <18 m any
  direction) = normal every frame; 45-110 m = manual, advanced every 3rd frame; >110 m or off screen = every
  10th frame, each advance catches up the missed time (staggered). A/B same run, 6 rounds: idle city 30.0 -> 23.4 ms.
  Test `tests/crowd_anim_lod_test.gd` 7/7; citizen/bodyguard rigs, catwalk, city_interact, gang, swimming,
  camera, parked cars, transit, hero aura/presence, ella tests 0 fail.
- [x] Citizen meshes now have visibility_range_end 240 m (15 m fade) - fewer draw calls / skinned meshes on the
  phone GPU; past 240 m their pose is only caught up every 30 frames. Test 8/8.
- NEXT: the rest of the idle frame is CharacterBody3D citizens (pausing all 379 bodies saves ~3-5 ms more beyond
  animation) - try hiding/pausing citizens >200 m; real-phone check; OWNER: republish Live Server.

## ▶ 25 Dec 2026 (Lovable chat 72acedf9, runs IN PARALLEL with other chats — pull main before each push)
- [x] VILLA POOLS SWIMMABLE: `scripts/swimming.gd` — `water_level_at()` returns `POOL_Y` (0.26) inside any of the 9
  villa pools (`pool_at(p, margin)`: BQPhotoDistricts.VILLAS, pool centre local (4.5,-6), half 3.7 x 1.7 m,
  rotated by the villa yaw). Same "shallow water" path as the park lake (`_lake_handles(delta, pos, lvl)`): body on
  the flat ground, model sunk in, climbs out over the nearest pool edge (`pool_exit`). `pool_entries` counter.
  Test `tests/pool_swim_test.gd` 0 fail; lake_swim_test + swimming_test 0 fail.
- Also from this chat on 24 Dec: 5aed1a5 baked city cars drivable, b57b169 camera wall ball-sweep, 22df7e0 ALLY/SNIPER tags.
- [~] AMAZON IAP (coin packs): Java v2 Godot plugin `android_plugins/amazon_iap/AmazonIAP.java` (Appstore SDK
  3.0.9: registerListener/getUserData/getProductData/purchase/getPurchaseUpdates/notifyFulfillment, JSON-string
  signals user_data/product_data/purchase_response/purchase_updates). `addons/bq_amazon_iap` (export plugin: adds
  the Maven SDK dependency + `org.godotengine.plugin.v2.AmazonIAP` manifest meta-data) is enabled ONLY by
  `amazon-release.yml`, which also copies the .java into android/build/src and fails if the meta-data is missing.
  Game side `bq_payments.gd`: `attach_amazon()`, prices from Amazon, `buy()` -> Amazon sheet, receipts paid once
  (ledger token "amz:<receiptId>") then fulfilled. Test `tests/amazon_iap_test.gd` (fake plugin) 0 fail,
  payments_test 0 fail. Amazon workflow run 51762427353 on 7c8d1a2 = SUCCESS (Java compiled, AmazonIAP
  meta-data found in the APK manifest, AAB+APK artifact). NOT YET PROVEN: a real purchase on a Fire tablet with
  Amazon App Tester. OWNER: create the 4 consumable IAP items in the Amazon
  Developer Console with SKUs coins_500, coins_1200, coins_3000, coins_10000; add AMAZON_APPSTORE_PEM secret.
- NEXT (this chat): the 25 Dec NEXT list below (base-city 25 ms frame cost, real-phone check, Live Server).

## ▶ 25 Dec 2026 later (Lovable chat b3af5288, owner Isaac) — LATEST, READ FIRST
- Test APK on ac3b652 = SUCCESS (run 51692222099).
- [x] CENTRAL PARK LAKE SWIMMING (the 3f747586 chat built one but never pushed it — rebuilt here):
  `scripts/swimming.gd` — `water_level_at()` now also returns `LAKE_Y` (0.18) inside the lake ovals
  (`is_lake(p, margin)` = `BQPaddleRide.on_lake`). `_lake_handles()`: 0.9 m in from the rim the hero starts
  swimming; the BODY stays on the lake bed (no dug basin, cars/people/bullets unchanged) and the MODEL is lowered
  (`_sink`, applied in `_apply_pitch`) so only head + shoulders show. Crawl / tread / spray / ripples as in the sea.
  Swimming into the rim (or JUMP within 2.5 m of it) climbs out to `BQPaddleRide.shore_point()` and the model
  rises back. Test `tests/lake_swim_test.gd` 18/18; swimming_test, paddle_ride_test, camera_test pass.
- [x] AIRLINER WINDOW SEAT: `scripts/bq_transit_ride.gd` `take_seat()` (when the plane picks you up at the gate):
  a `CabinSeatCamera` on the LandlyAirliner at a left window ahead of the wing looks out over the wing tip; a
  full-screen shader ColorRect `CabinWindow` draws the cabin wall + oval window (no meshes/lights). Round VIEW
  button (`SeatViewButton`) swaps WINDOW SEAT / OUTSIDE; leaving restores the hero camera. Also
  `process_priority = 50` so the rider follows the plane/train after it moved (was 1 frame behind, 0.8 m).
  Test `tests/transit_ride_test.gd` 0 fail (2 runs, +7 checks).
- [x] PHONE-HANG PROFILE (first pass): `tools/ai/profile_tier.gd -- <tier> <minutes> <time_scale>` runs a real tier
  match (hero kept alive) and prints nodes / foes / frame CPU every 30 game-s. Tier 48, 8 min: NO node leak
  (16.1k -> 15.5k), 45-75 enemies alive. Found + FIXED: `tier48_mission._respawn` threw "previously freed
  instance" EVERY FRAME once a fallen officer's body was freed, and respawned freed POLICE as ROBBERS (side + model
  now cached on the slot). Enemy FAR LOD in `enemy_prototype.gd`: >70 m from the hero, not fighting, detection
  range < 70 -> AI + animation tick 1 frame in 4 (staggered); measured enemy physics cost 6.5 -> 2.3 ms/frame
  in T48 (≈51 of 62 foes far). Headless timings are noisy (±10 ms) — compare A/B runs twice. Tests tier48, tier44,
  agent_squad pass. The empty city alone is ~25 ms CPU headless — next: find what in the base city costs that
  (use the Godot editor profiler on a desktop; headless "disable a node" timing was too noisy), cap T48 foes.
- [x] ENEMY CAP: 7-min profiles with nobody clearing waves: T42 162 live foes, T40 145, T39 116. Now
  `BQTierMission.squad()` only fills a wave up to `max_alive()` live foes on this phone (config "max_foes",
  default 64; 44 when BQPerfGuard scale < 0.6; boss guards always get 2; `squads_trimmed` counts). Re-profile:
  T42/T40/T39/T38 level off at ~70 (incl. city ambient). No script errors in T38-T42. All tier 35-50 mission tests +
  tier_parts pass. tier42_mission_test "shells land and hurt" was random (shells scatter ±6 m) — the test now puts
  one shell on the hero. Tiers 45-48 + 49/50 use their own spawners (T48 slot respawns are already bounded).
- NEXT: Amazon IAP, rebuild stadium / casino
  podium / college library / villas with kit models, enterable houses. OWNER: republish Live Server; AdMob IDs.

## ▶ 25 Dec 2026 (Lovable chat 3f747586) — LATEST, READ FIRST
- FIXED Test APK run 51606294649 (bb70195, 2 failing tests):
  - parked_cars_test: the new army pickups at the military base (53,-45) said FLY HELICOPTER — the helipad is
    beside them. `city_interact._refresh_context`: a hero standing right at a parked car's door
    (nearest_parked_prop) gets ENTER CAR unless he is within 1.5 m of the helicopter door.
  - transit_ride_test: the board button stayed up for one scan after BOARD FLIGHT. `BQBoardButton.hide_now()`
    (called by BQTransitRide.board) + `_busy()` now also true while TransitRide / PaddleRide is riding.
- [x] ALL-15-TEAM START CHECK for every tier 35-48: each tier has `team_start(team)` (BQTierMission base for
  35-44 = on_land(staging(team), staging_centre()); 45-48 = on_land(staging_spot(team), CENTRE)) and the game
  spawns from it. `tests/tier_world_audit_test.gd` checks all 15 starts on every tier -> found T43 teams 6 + 10
  ending on a ROOF: `BQTierParts.on_land` stepped 10 m further in without checking -> now only if that is
  ground level too. Audit 0 fail (T35-T48 all 15/15).
- [x] PADDLE BOATS (handover idea): `scripts/bq_paddle_ride.gd` (BQPaddleRide, group bq_boardables, built in
  city_interact next to TransitRide). The 4 Central Park paddle boats: PADDLE BOAT button on the bank -> boat
  glides to the bank, noses out, left rider steps off, hero pedals (stick), never leaves the lake ovals
  (`BQLandlyBatch3.LAKE_PARTS`, now a const) -> GET OUT pill puts him on the nearest bank, boat circles again.
  Test `tests/paddle_ride_test.gd` 0 fail (4 runs).
- Local tip: with 8 tests in parallel some long city tests hit the 420 s timeout (exit 124) — rerun them alone.
- NEXT: Central Park lake swimming (needs a dug basin + water_level_at entry), airliner cabin seat view, phone-hang
  profile of a full tier match, Amazon IAP, rebuild stadium / casino podium / college library / villas with kit
  models, enterable houses. OWNER: republish the Live Server project; real AdMob IDs.

## ▶ 24 Dec 2026 late (Lovable chat e66a6327, runs IN PARALLEL with chat 72acedf9 — pull main before each push)
- [x] JET + YACHT DOORS: `scripts/bq_swing_door.gd` (BQSwingDoor, 4-10 boxes, no lights/physics). Private jet has an
  AIRSTAIR on its left side that folds down to the tarmac on BOARD JET, then folds up as the jet rolls. The superyacht
  has a GANGWAY that lowers onto the pier on GO ASHORE / BOARD YACHT (stays down while moored). `ella_ops.gd`
  `_board_with_door()` -> tween -> `_board_now()`; repeat taps while swinging are ignored. Test
  `tests/ella_store_ops_test.gd` 0 fail (+6 door checks), board_button_test 0 fail.
- Earlier from this chat (22 Dec): 680e6b2 / 3b38eb0 (BQStr.of null-safe text, Portal Gun, car gun window side,
  map ground arrow) — Test APK on d84c356 then only failed tier_world_audit_test, fixed by c1cc1ce. New Test APK
  dispatched on 22df7e0 (24 Dec) — check its result.
- [x] AIRLINER + FREIGHT TRAINS RIDEABLE: `scripts/bq_transit_ride.gd` (BQTransitRide, built in city_interact.gd
  next to the sky-train, group bq_boardables). Airport gates 1-4: BOARD FLIGHT -> wait in the jet bridge -> aboard
  when LandlyAirliner holds (first 18 s of its 200 s shared cycle) -> fly the loop -> GET OFF AT GATE once it is on
  the ground. Rail yard: HOP ON FREIGHT beside any of the 3 moving trains -> ride the middle wagon roof -> JUMP OFF.
  Test `tests/transit_ride_test.gd` 0 fail; boats_train + board_button 0 fail.
- [x] MILITARY-BASE DISPLAY TRUCKS: they were TWO 6-wheel army trucks (City_0_-1 military/tire/car_glass, cabs
  facing -X, x 49-56, z -46.6..-38.6). `BQCityGlbCars.MILITARY` cuts their 162 tris + collision at load and parks
  two olive army pickups (bq_parked_props -> ENTER CAR). Once you get in it becomes a normal pickup BQCityCar
  (paint kept: city_interact.borrow_parked_prop). Test `tests/city_glb_cars_test.gd` 0 fail.
- [x] SWIM SPLASH POLISH (scripts/swimming.gd): spray at the leading hand on every stroke (left/right), a white
  wake behind on every 3rd sprint stroke, drips when climbing out. ONE reused CPUParticles3D ("SwimSpray") +
  one shared drop mesh for all splashes (entry splash used to build a new mesh+material each time); skipped when
  BQPerfGuard.scale < 0.6. tests/swimming_test.gd 0 fail (2 new checks).
- Phone build: Test APK run 51603090803 on 22df7e0 = SUCCESS.
- NEXT ideas (not started): Central Park lake is a flat disc at ground level - swimming there needs a dug basin
  + water_level_at() entry; paddle boats rideable via bq_boardables; airliner cabin seat view.

## ▶ LATEST STOP POINT — 24 Dec 2026 (read this first)
Owner brief: fix build failures first; every tier harder, getting harder as tiers go up; some tiers split into PART 1..6;
everything advertised must really be visible/working (e.g. Tier 40 yachts); phones must not hang; teach the player;
monthly recap around the 14th, yearly recap around 14 December (highest money, biggest purchase, best gun, longest
sniper shot, kills...). Push every finished slice.

DONE + PUSHED
- `f9acfc9` Play Store workflow: Google Play Billing plugin is now ADDED to the existing `[editor_plugins]` list (the old
  grep saw AdMob's section and skipped billing). Release + Test APK runs were dispatched on 24 Dec — check their result
  in GitHub Actions first.
- Full local suite (127 tests, Godot 4.7.2 headless) passed before the slice below.
- `d84c356` HARDER TIERS + PARTS + RECAP + GUIDE:
  - `scripts/bq_tier_parts.gd` (BQTierParts): hard floor life 3.2+0.55/tier, damage 2.2+0.33/tier above T50
    (T35 = x11.45 life, x7.15 damage); every tier strictly tougher than the one below. Parts per tier (config key
    `parts` in `data/live_config.json` / live server): 50:2 49:2 48:3 47:2 46:3 45:4 44:3 43:2 42:4 41:3 40:4 39:5
    38:3 37:4 36:6 35:6. Each part: +12% enemy life, +10% damage (live enemies + new spawns), +50 survive points,
    banner "PART n OF N". Parts follow the mission clock (`elapsed()`/`match_seconds`) so all phones agree. Boost is
    cleared when the match ends. Attached in `scripts/main.gd` after the tier setups (node "TierParts").
  - `scripts/bq_live_config.gd`: `tier_value` and `tier50..45_value` pass through `BQTierParts.harden`.
  - `scripts/bq_stats.gd` (autoload BQStats, `user://bq_stats.json`): month/year buckets — kills, boss/sniper kills,
    longest kill + weapon, best gun, best hero, highest credits/coins, biggest purchase, spent, tier promotions/best
    tier. `recap_due()` shows monthly from the 14th, yearly from 14 Dec, each once. `scripts/bq_recap.gd` = card.
  - `scripts/bq_tier_guide.gd` HOW TIERS WORK pages (first live match + pause menu). Pause menu has HOW TIERS WORK and
    MY RECAP buttons. `scripts/bq_ladder.gd` records tier results into BQStats.
  - Tests: `tests/tier_parts_test.gd` (26 checks pass); all tier35..50 mission tests pass with the harder numbers.
  - `tests/tier_world_audit_test.gd -- 50 43` / `-- 42 35`: loads the REAL city per tier and checks mission starts,
    parts run, mission models visible (not hidden/buried), enemies spawned, hero not stuck, headline objects
    (T48 gold trucks, T41 trucks, T40 yachts, T39 clinics, T38 airships, T37 mirrors). See results note below.

- REAL-CITY AUDIT RESULT (teams 1, 4, 8, 12, 15 in all 16 tiers): everything visible incl. Tier 40's 3 yachts,
  Tier 48's 5 gold trucks, Tier 41's 6 trucks, Tier 38's 4 airships, Tier 39's 4 clinics, Tier 37's 5 clones.
  FIXED: Tier 47 team 1 and Tier 46 team 15 started outside the city wall and fell off the map ->
  `BQTierParts.on_land()` pulls start spots back onto ground; audit checks all 15 team starts for T46/T47.
  Tiers 36/37 spawn their props during the match (cash drops, shards, clouds) — covered by their own tests.

NEXT (in order)
1. Extend the all-15-team start check to the other tiers' staging functions.
2. Check the dispatched Release + Test APK runs; fix any failing step.
3. Phone hang: profile a full tier match (node count, frame spikes) and cap spawns per part on low-end phones.
4. Still pending from before: republish the separate Live Server project (seat lock), real two-phone online test.


## ▶ 24 Dec 2026 (Lovable chat 72acedf9) — OWNER ADDITIONS, part of the plan (do them, tick them here)
- [x] AMAZON APPSTORE BUILD: `.github/workflows/amazon-release.yml` "Build Amazon Appstore Release". GitHub ->
  Actions -> Run workflow -> type version code + name -> Run. Gives a signed `.aab` + `.apk` (artifact
  BQ-SQWAD-amazon-appstore-<code>). NO Google Play Billing inside (checked by the run). Writes
  `data/store_target.json` {"store":"amazon"}; `BQPayments.store_target()` then never loads Play Billing.
  Secrets: AMAZON_KEYSTORE_BASE64 / AMAZON_KEYSTORE_PASSWORD / AMAZON_KEY_ALIAS (fall back to the Play key),
  optional AMAZON_APPSTORE_PEM (AppstoreAuthenticationKey.pem from Amazon Developer Console -> copied to assets).
  First time: set AMAZON_KEYSTORE_PASSWORD, run with make_new_key = true, download artifact "amazon-upload-key"
  (1 day), save its base64 as AMAZON_KEYSTORE_BASE64, alias bqsqwad-amazon, delete the artifact.
  TODO next AI: (a) dispatch one run and fix any failing step; (b) Amazon In-App Purchasing plugin for coin packs
  (until then Amazon builds keep the TEST MODE pack behaviour, like test APKs); (c) optional in-game "build info"
  line in Settings showing version code + store.
- [~] MAKE EVERY CAR DRIVABLE / everything in the city active: street traffic ✔, parked props ✔ (d145a0a), rentals ✔,
  boats ✔, sky-train ✔ (5892960), **the 18 cars baked into landly_city.glb "ParkedCars" ✔ (24 Dec)**:
  `scripts/bq_city_glb_cars.gd` (BQCityGlbCars.apply, called in main.gd right after the city model) swaps the
  pre-cut mesh `assets/world/landly_city/models/parked_cars_kept.res` in, cuts their collision faces and parks a
  real vehicle model in each spot (group bq_parked_props -> ENTER CAR / tap-to-board). Car list
  `data/city_glb_parked_cars.json` from `tools/city_cars/dump_glb_cars.gd`; re-bake the .res with
  `tools/city_cars/bake_trimmed.gd` if the city GLB changes. Test `tests/city_glb_cars_test.gd` 0 fail.
  Still static: the military-base display truck (City_0_-1 tire/military meshes ~ x 50..55, z -45..-39) and any
  "car_glass" bits in landly_expansion*.glb (they look like window strips, not cars - check in a real render). Anything that can't be made to work:
  replace it with a free CC0 model (Kenney / Quaternius / Poly Haven) rather than leaving dead scenery.

- [x] CAMERA THROUGH WALLS (24 Dec): `player.gd _camera_guard` now also sweeps a 0.25 m ball along the arm from
  the centre AND from the shoulder offset (the thin ray slipped past wall edges), looks through people/cars,
  snaps in at once and eases back out. Test `tests/camera_wall_test.gd` 0 fail, camera_test 0 fail.

- [x] AGENTS vs ENEMY SNIPERS (24 Dec): `scripts/bq_team_marker.gd` — hired agents (BQAgentSquad) and Ella's
  bodyguards get a cyan "▼ ALLY SNIPER/BOMBER/ESCORT/BODYGUARD" tag + cyan foot ring; every tier enemy sniper
  (`BQTierMission.sniper`) gets a red "◆ SNIPER" tag. Tests team_marker / agent_squad / tier41 0 fail.
- NEXT for the next AI (in order): Amazon run check + Amazon IAP; all-15-team start check for the other tiers;
  phone-hang profile of a full tier match; military-base display truck drivable; jet/yacht door swing;
  airliner + freight-train boarding (group bq_boardables); swim/splash polish; republish Live Server.

## !!! RULES FOR EVERY AI (owner, 21 Dec 2026) — READ BEFORE ANYTHING !!!
1. **Push through the GitHub connector** (Lovable GitHub connection, Git Data API — `tools/ai/ghpush.py`) to `main`.
   Push EACH finished, tested piece AT ONCE, one by one. Never wait to finish everything first. Credits can end any time.
2. **Update this CONTINUE_HERE.md BEFORE your credits finish** — in the same push as your work, or as soon as a piece
   lands. Tick what you did, write what is half-done and what is next, so the next AI can continue without asking.
   If you feel you are close to running out, STOP coding and push this file first.
3. **Get anything you need from any website** — free asset stores (Poly Haven, Kenney, Quaternius, Sketchfab CC0,
   Mixamo, OpenGameArt, freesound…), docs, search engines. Use it; don't stop because one site lacks something.
   Keep only free/CC0 or properly licensed assets, note the source in the commit.
4. **The game must not hang on phones.** Keep everything light (batched meshes, threaded loads, BQPerfGuard).
5. Don't touch EP's model. Don't revive the old Ziking Mixamo rig work.

## >>> 24 Dec 2026 (Lovable chat d2593ec8) — TIERS 41 → 35 ALL DONE, LATEST, READ FIRST <<<
Owner (24 Dec): "plan 42 -> 35, stronger, more diverse, addictive; build each, push, do the live server, then the next".
Agreed plan (one tier = one push, each tougher; ladder top moves down as each ships):
  41 IRON CONVOY (Rook the Road King, moving EMP convoy)  •  40 HARBOUR OF GHOSTS (Captain Mara Silt, night fog,
  smuggler yachts + sub)  •  39 RED QUARANTINE (Dr. Venn, infected, shrinking poison zones, 4 clinics)  •
  38 SKYFALL (Vulture Queen, airship fleet, rooftop AA guns, boardable flagship)  •  37 MIRROR SQWAD (evil clones of
  Ziking/EP/Goodshina/Star/Ella, adapt to spam, Prime Mirror)  •  36 JUDGMENT NIGHT (Syndicate purge, random event
  every 2 min, old bosses return, BOUNTY on the leading team)  •  35 CROWN OF LANDLY (The Sovereign at City Hall,
  3 acts: breach / 4 lieutenant halls via lifts (NO STAIRS) / 7-phase boss reusing 41-36 mechanics; -30 % doom).
  Economy unchanged: coins only buy vehicles in a match; agents/weapons = BQ Credits.
- TOUGHNESS LADDER continues: T41 5.5/3.7, then about +0.5 life / +0.3 damage per tier.
- DONE: TIER 41 "IRON CONVOY" — `scripts/live_tier41.gd`, `scripts/tier41_mission.gd`, test
  `tests/tier41_mission_test.gd` (32/32). 6 armoured vans (real BQCityCar, mode "convoy") driven by the mission along
  the Landly Ring Road (square ±153, clockwise, route_at(s) = same spot on every phone), 9 m/s. cargo_plan(arena code)
  hides 3 EMP warheads + 3 decoys (same per arena). 4 riders per roof jump down within 28 m; all riders dead OR truck
  wrecked = HALTED; cut cargo 6 s (hit restarts): warhead +300 (c_cut event), decoy +80 + 8-man ambush. Warhead that
  finishes 3 laps = EMP: all BQCityMap minimaps hidden 120 s, end of match -8 % per delivered warhead. ROOK THE ROAD
  KING at minute 6 or 2 warheads secured: 4-phase boss (x6.8), RAMS (red ring on you, he lands there), every phase
  rams 2 s sooner. 8 overpass snipers. NEW: coin INTERCEPTOR car rental (250 coins, button under the heli one) —
  vehicles only. Coin heli 800. Ladder 41: 100 credits / 500 coins / 10500 XP. TOP_TIER = 41.
- DONE: LIVE SERVER seat locks for Tiers 41-35 pushed in one go (server repo bq-sqwad-live-server: RAID_TIERS + zod
  tier literals; Tier t arena n stored as (50-t)*100000+n; server tests 33/33, tsc clean). Game
  `t50_seat_lock.gd` reads T35-T49 seats; raid_seat_lock_test 0 fail. OWNER MUST REPUBLISH the Live Server project.
- DONE: TIER 40 "HARBOUR OF GHOSTS" — `scripts/live_tier40.gd`, `scripts/tier40_mission.gd`, test
  `tests/tier40_mission_test.gd` (27/27). Captain MARA SILT's smugglers, REAL FOG (WorldEnvironment fog_density 0.045,
  restored on finish/_exit_tree). 3 yachts at the quay x -176 (z -235/-295/-355), 7 crew each; clear crew + CRACK SAFE
  7 s (hit restarts) = LAUNCH KEY +280 (h_key). 2 LIGHTHOUSE FLARES (4 s, +50) burn the fog off 60 s (45 s cooldown).
  Container maze gangs every 70 s (8+2w, cap 20), FROGMEN 4 every 50 s at the quay nearest you, 8 crane snipers.
  Silt boards on the first key or minute 5: 4-phase boss x7.6, JUMPS SHIP each phase (+5 crew); last phase the SUB
  surfaces: torpedo line of 6 shells every 9 s. Last key ABORTS the launch (+200); else minute 12 missile = every
  team -15 % at once. Coin heli 850. Ladder 40: 110 credits / 550 coins / 11500 XP. TOP_TIER = 40.
- DONE: TIER 39 "RED QUARANTINE" — `scripts/live_tier39.gd`, `scripts/tier39_mission.gd`, test
  `tests/tier39_mission_test.gd` (29/29). Dr. VENN's plague. BIOLAB (153,-153): 3 s = carry 1 ANTIDOTE dose (+40).
  4 CLINICS on the ring road mid-points (0,-153)/(153,0)/(0,153)/(-153,0), 6 infected each; clear + 5 s with a dose =
  CURED +260 (q_cure), burns poison within 40 m, outbreak -15 %. POISON CLOUDS (green cylinders) every 55 s near you,
  grow 6->26 m, 14 dps inside. OUTBREAK meter +0.09 %/s, +4 % per outbreak wave (65 s, 6+2w cap 20, from a sick
  clinic); 100 % = CITY FALLS: every team -20 % + poison everywhere. Venn out at minute 5 or 2 cures: x8.2, 4
  MUTATIONS at 80/60/40/20 %: armour (skin x2 time), speed x1.8, split (2 VENN SPAWNS +300), giant x1.7 + cloud.
  Coin heli 900. Ladder 39: 120 credits / 600 coins / 12500 XP. TOP_TIER = 39.
- DONE: TIER 38 "SKYFALL" — `scripts/live_tier38.gd`, `scripts/tier38_mission.gd`, test `tests/tier38_mission_test.gd`
  (23/23). The VULTURE QUEEN. 4 airships (CARRION/TALON/GRIM WING/BLACK SKY) orbit r 95 at 62 m — position is a pure
  function of elapsed() so every phone agrees. 5 AA GUNS (ring road): 4 s = flak into the nearest airship (+60), 20 s
  reload; 4 hits = down (+350 to the finishing team). s_hit carries the sender's hull reading so the same hit from two
  phones counts once. Drop-pods every 40 s per airship (ring + 4..9 troopers). 3 down or minute 6: FLAGSHIP deck at
  (-153,70,153) + yellow BOARDING CABLE at (-153,0,145): 3 s = teleported on deck; below deck-12 m = fell off. Queen
  x8.8, every phase WING STORM (5 rings around you). Minute 10 BOMBING RUN: -5 % per airship still up. Coin heli
  950. Ladder 38: 130 credits / 650 coins / 13500 XP. TOP_TIER = 38.
- DONE: TIER 37 "MIRROR SQWAD" — `scripts/live_tier37.gd`, `scripts/tier37_mission.gd`, test
  `tests/tier37_mission_test.gd` (24/24). 5 chrome clones (material_overlay, no model edits), mini-bosses x2.6 with 5
  reflections each: ZIKING shield (12 s / 4 s skin), EP speed x2, GOODSHINA storm (9 s, 3 rings on you <45 m), STAR
  blink (8 s, behind you <45 m), ELLA guards (20 s, +2). ADAPT every 120 s: +15 % damage per level. Broken mirror drops
  a MIRROR SHARD (hold 2 s, +120, yours). PRIME MIRROR at minute 5 or 3 broken: x9.2, armour x(1 + 0.6 per missing
  shard); each phase STEALS a broken mirror's power and uses it at 0.8x the period. Minute 11 MIRROR TAX: -4 % per
  mirror standing. Coin heli 1000. Ladder 37: 140 credits / 700 coins / 14500 XP. TOP_TIER = 37.
- DONE: TIER 36 "JUDGMENT NIGHT" — `scripts/live_tier36.gd`, `scripts/tier36_mission.gd`, test
  `tests/tier36_mission_test.gd` (26/26). A night event every 120 s (first at 1:00): order = night_plan(arena code),
  6-event shuffled decks, same on every phone in the arena. Events: BLACKOUT (maps dark 60 s), CASH DROP (4 spots,
  hold 4 s, +250, first team only, j_cash), PLAGUE (2 clouds, 16 dps), DROP-PODS (2), NIGHT MIRROR (x2.8 chrome, +400),
  OLD BOSS (Rook -> Silt -> Venn -> Queen "(RETURNED)", x4.2, +600). BOUNTY: leader gets hunter squads every 75 s;
  chasers +25 % per kill (_on_foe_down). HIGH JUDGE minute 9, x9.8, each phase fires the next event. PURGE minute 13
  if he stands: -12 %. Coin heli 1050. Ladder 36: 150 credits / 750 coins / 15500 XP. TOP_TIER = 36.
- DONE: TIER 35 "CROWN OF LANDLY" (FINALE) — `scripts/live_tier35.gd`, `scripts/tier35_mission.gd`, test
  `tests/tier35_mission_test.gd` (26/26). Around City Hall (363,0,72). ACT 1: 3 GATES (x 322-326), 7 guards each;
  clear + 5 s charge = blown +300 (c_gate). ACT 2: 4 LIEUTENANT HALLS = 20x20 platforms 28 m up at (300|270, 40|104),
  reached by LIFT PADS (2 s up / 2 s down pad on top — NO STAIRS); falling below top-10 m leaves the hall. Lieutenants
  x3.6 (+500) with a trick every 8 s while you're in their hall: ROAD WARDEN ram ring, FOG ADMIRAL real fog, PLAGUE
  DOCTOR poison cloud, SKY MARSHAL wing storm. ACT 3: 3 lieutenants down or minute 9 -> THE SOVEREIGN x10.5 (scale
  1.35), 6 thresholds = 7 phases; each change ADDS a power (ram, fog, poison, storm, mirror x2 clones, sentence =
  blackout + pod) used every 10 s; last change = LAST STAND (skin x2 + all powers at once). Minute 14 on the throne:
  every team -30 %. Coin heli 1100. Ladder 35: 200 credits / 1000 coins / 20000 XP. TOP_TIER = 35.
- 41-35 ARC COMPLETE (owner's request). Full regression 24 Dec: tiers 36-44, ladder, home_flow, live_config,
  coin_vehicles, raid_seat_lock all 0 failures.
- OUTSTANDING for the owner: republish the Live Server project (seat locks 41-35 are pushed in its repo, 04baa38) so
  real phones get locked seats; then a 2-phone online playtest of each new tier. Next work only if the owner asks
  (Tier 34+ or polish).

## >>> 23 Dec 2026 evening (Lovable chat d2593ec8) — TIERS 44 → 42, LATEST, READ FIRST <<<
Owner (23 Dec): "build and stop at Tier 42; every tier tougher, thicker stories than the one below. No Blender."
- NEW SHARED ENGINE: `scripts/bq_tier_mission.gd` (class BQTierMission). Tier 44 and up EXTEND it and only write
  their story (_build / _tick / _channel_spots / _on_channel_done / _on_tier_event / HUD text). It gives: foes
  registry + kill points (foe/sniper/squad), WAR BOSSES with phases (boss(): at each threshold IRON SKIN = x3
  toughness for 6 s, a blast near him and a growing reinforcement squad), CHANNELLED actions (any hit restarts),
  artillery SHELLS (warning ring then blast), coin helicopter rental, x_pts/x_boss events, ladder + results.
  Config per tier: `BQLiveConfig.tier_value(N, key, fallback)` reads data/live_config.json "tierN".
- NEW WIRING TOOL: `python3 tools/ai/wire_tier.py N "TITLE" GLYPH "r,g,b" "HUD TAG" "notice" '<tier json>' '<ladder json>'`
  wires tier N into online_session / main / home_page / bq_ladder (DEFAULT + TOP_TIER) / live_config in one go.
  Then write scripts/live_tierN.gd (copy live_tier44.gd, change numbers/briefing) + scripts/tierN_mission.gd + test.
- TOUGHNESS LADDER (enemy life x / damage x): T45 3.6/2.5, T44 4.0/2.8, T43 4.5/3.1, T42 5.0/3.4.
- DONE: TIER 44 "SIEGE OF PRECINCT 12" — `scripts/live_tier44.gd`, `scripts/tier44_mission.gd`, test
  `tests/tier44_mission_test.gd` (28/28). Iron Wolves break warlord GRIM KOVAČ out of Precinct 12 (226,-113):
  4 generators keep the cells locked; waves every 75 s from N/E/S/W streets (6+2·wave, cap 18) with SAPPERS that
  blow a generator if alive 12 s near it; repair = stand 6 s (hit restarts), +120 (p_down / p_fix events). All 4
  down = jailbreak; at minute 10 he breaks out anyway. Kovač 4-phase war boss (75/50/25 %) +500; then a 20-strong
  REVENGE wave. 6 roof snipers. Coin heli 650. Ladder 44: 70 credits / 350 coins / 7500 XP for promotion.
- Live server seat locks for tiers 48-42: code pushed 24 Dec (server 033265f); owner must republish.
- DONE: TIER 43 "BLACKOUT PROTOCOL" — `scripts/live_tier43.gd`, `scripts/tier43_mission.gd`, test
  `tests/tier43_mission_test.gd` (22/22). CIPHER and THE NULL hacked 6 relays (City Hall, Fire Station, Financial,
  Central Park, Rail Yard, Cargo Port); 5 Null + a drone sniper each. Reboot = clear + stand 10 s (hit restarts),
  +150, relay pays owner 1 pt/s on every phone (r_on). Every 90 s a 6-man strike team re-hacks the longest-online
  relay (r_hack). Drone strike on you every 30 s (shell ring 2.5 s, 50 dmg). Cipher on City Hall roof in a SHIELD
  DOME (x60 toughness) that drops only while 4+ relays online; 5-phase boss (80/60/40/20 %), each phase re-hacks 2
  relays. +700. Coin heli 700. Ladder 43: 80 credits / 400 coins / 8500 XP.
- DONE: TIER 42 "WARLORD'S DAWN" — `scripts/live_tier42.gd`, `scripts/tier42_mission.gd`, test
  `tests/tier42_mission_test.gd` (24/24). GENERAL MARROK's IRON LEGION lands on the waterfront. ACT 1: 3 artillery
  batteries (Harbour, Cargo Port, Beachfront), 7 Legion each; barrage = 1 shell per standing battery on you every
  20 s; clear + plant charge 8 s (hit restarts) +250, 5 s fuse (a_plant). ACT 2: landing waves every 60 s
  (10, 13, 16 … cap 24) + 8 waterfront snipers. ACT 3: Marrok lands when all guns fall or at minute 8; 7-phase boss
  (85/70/55/40/25/10 %), every phase an artillery ring; +1000. DOOM: Marrok alive at time up = every team -20 %.
  Coin heli 750. Ladder 42: 90 credits / 450 coins / 9500 XP. BQLadder.TOP_TIER = 42.
- (Superseded 24 Dec: owner asked for Tiers 41-35 — see the 24 Dec section above.)
- DONE (24 Dec): LIVE SERVER SEAT LOCKS FOR TIERS 48-42. Server repo bq-sqwad-live-server commit 033265f: same
  `/api/public/t50/*` routes accept `tier: 48 … 42` (15 teams of 4, codes T48-n … T42-n); Tier t stores arena n as
  (50 - t) * 100000 + n in `t50_seats`. It ALSO FIXES TIER 49: the published server answered every tier-49 claim
  with 500 server_error (upper filter Number.MAX_SAFE_INTEGER overflowed the integer column), so T49 was on presence
  seating. Game: `scripts/t50_seat_lock.gd` reads any T42-T49 answer as a raid seat of that tier and hands back a
  seat from the wrong tier; test `tests/raid_seat_lock_test.gd` 11/11. Goes live only when the owner REPUBLISHES the
  Live Server project (https://bq-sqwad-open-arena.lovable.app). `tests/t49_seat_lock_test.gd` hits the live server:
  its "older server" branch fails while the 500 bug is live, and passes once the server is republished.
- ▶ NEXT (after Tier 42): the 22 Dec ▶ NEXT list below — make city-model cars drivable, swim/splash polish,
  camera wall clipping, agents look different from enemy snipers, jet/yacht doors, board airliners/freight trains. After that: the 22 Dec ▶ NEXT list below (city cars, swim, camera...).

## >>> 22 Dec 2026 evening (Lovable chat a7404d28) — REAL 3D PLANTS — LATEST, READ FIRST <<<
Owner (22 Dec evening): **NO BLENDER, ever** (it made phones hang / produced broken places). Use professional
free models that need NO login, through Godot/Python only. (Supersedes every "use Blender" line below.)
- DONE: **real 3D palms, trees and bushes** — `scripts/landly_nature.gd` (BQNature). Quaternius *Ultimate Stylized
  Nature* (CC0; same artist as the Downtown MegaKit; GitHub mirror walterpalladino/godot-quaternius-ultimate-stylized-nature)
  baked by `tools/nature/bake_nature.gd` (Godot only, FBX in an un-committed `_nature_src/`) into
  `assets/world/landly_city/nature/*.res` with 512 px textures (1.6 MB total) and automatic distance LODs.
  `BQKit.palm` (67 palms), `landly_batch3 tree()` (88 park trees, a bush at every third) and interior pot plants
  now use them; old box/sphere code stays only as a fallback if the models are missing. Maple leaves re-tinted
  tropical green. Full-detail plant triangles 233k (LODs + visibility fade cut far ones). Test: `tests/nature_test.gd`
  (0 fail); landly_batch3 / landly_live_city / megakit_city / city_map / perf_guard tests 0 fail.
  `tests/nature_capture.gd` takes screenshots on a machine with a GPU (this sandbox has no X11/GL libraries).
- Sources checked: Kenney (CC0, login-free via asset-page cookie + Referer, but toy-scale 2 m houses — not used yet);
  Poly Haven API (CC0, no login, realistic — trees are 0.3–17 M triangles, too heavy; props like street_lamp_02 OK);
  itch.io and Poly Pizza block this sandbox (403/Cloudflare).
- DONE: **real STADIUM architecture** — `scripts/landly_stadium_bowl.gd` (BQStadiumBowl), used by
  `landly_batch3.build_stadium()` instead of 36 rotated boxes: continuous elliptical bowl (12-row lower tier,
  glass VIP band, 9-row upper tier; every row = tread + riser + seat strip, 2,232 crowd-tinted seat cells),
  facade with fins + blue night band, cantilevered roof ring on radial trusses with light strip, 4 walk-through
  GATE tunnels (signs GATE 1-4) and trimesh collision (rows are solid, facade closed between gates). 21.6k tris.
  Test: `tests/stadium_test.gd` 0 fail; batch3/live_city/nature/city_map/megakit 0 fail.
- DONE: **real AIRPORT TERMINAL** — `scripts/landly_terminal.gd` (BQTerminal) replaces the solid glass box:
  wave roof (continuous mesh, trimesh top so Tier 46/50 roof snipers still land on it), glass curtain walls with
  steel mullion/transom grid, 3 walk-in landside entrances with red canopy beams, 10 branching tree columns,
  2 check-in islands (12 desks, belts, lit logo walls), DEPARTURES boards, gate seating, ceiling light strips.
  7.2k tris. Test `tests/terminal_test.gd` 0 fail; tier46_mission / t50_syndicate / batch3 / stadium 0 fail.
- DONE (23 Dec): **real walk-in CASINO & HOTEL podium + COLLEGE LIBRARY** — `scripts/landly_casino_hotel.gd`
  (BQCasinoHotel) and `scripts/landly_library.gd` (BQLibrary), built in GDScript with `scripts/bq_mesh_kit.gd`
  (BQMeshKit: merged vertex-colour meshes, glow surface, box colliders). The old painted boxes from
  landly_expansion*.glb are cut at load by `scripts/bq_plot_clear.gd` (BQPlotClear: index-buffer + concave-collision
  rewrite inside a footprint, per material — NO Blender re-export). Hooked in `scripts/main.gd` after the expansion
  models (node `LandlyLandmarksWalkIn`). Casino: glazed front, 3 entrances under gold valet canopy, LED facade,
  lift lobby round the megakit hotel tower (untouched), 6 tables, 3 slot rows, round bar, cashier, walkable roof; 9.6k tris.
  Library: plinth + ramped stair, 8-column portico + pediment, 3 doors, windows, dome; reading room with shelves full
  of books, gallery, 10 tables + lamps, round desk; 22k tris. Old interior doors / Tier 47 (Starlight Casino, Neon
  Strip — a different casino) untouched. Test `tests/landmarks_walkin_test.gd` 0 fail (incl. capsule walking up the
  stair and in); interiors / live_city / megakit / tier47 / car_seats / terminal / stadium 0 fail.
- DONE (23 Dec): **CITY AUDIT** — `tools/ai/scan_sealed.gd` (godot -s) rays the whole city every 2 m and lists tall solid
  clusters not covered by a door (BQBuildingsData), a public room door or a walk-in landmark. First run: 18 clusters.
  Fixed now: College Towers A/B (46 m / 62 m, office lobby + LIFT TO ROOF), College Square student block (-127,200),
  3 boardwalk houses (z -145 / -48 / 27) appended to `scripts/landly_buildings_data.gd` (+ EXTRA in
  tools/interiors/index_buildings.py). Test `tests/audit_buildings_test.gd` 0 fail; stairs_roof / homes / home_flow 0 fail.
- DONE (23 Dec): **AIRPORT MAIN TERMINAL WALK-IN** `scripts/landly_intl_terminal.gd` (BQIntlTerminal, ~6k tris, no Blender)
  replaces the sealed 130x28 m expansion glass box at (95,200): 5 entrances, check-in islands, carousels, info desk,
  cafe; DEPARTURES gallery +5 m via 2 walk stairs (x -55/+55) with 3 gates onto walkable jet bridges; walkable ROOF
  (parapet = sniper cover) via 4-flight stair core (east end) or glass lift. NEW reusable **BQLift**
  (`scripts/bq_lift.gd`, group "bq_lifts", hooked in city_interact _refresh_context/do_action: "LIFT TO <floor>").
  Test `tests/intl_terminal_test.gd` 0 fail (capsule walks every route). Test walkers: use -0.5 down-velocity on floor,
  -8 pushes a capsule nearly to a stop on 26 deg ramps.
- DONE (23 Dec): **HERITAGE HALL / BQ AIR HANGAR walk-in, LANDLY AUTO roof** (scripts/landly_photo_districts.gd):
  Heritage Hall is a hollow museum (north door + plaza ramp, east door in the colonnade, statues, paintings, bench,
  vitrine) with HeritageLift to a parapet roof terrace around the dome (drum now solid). Hangar: open front, light
  aircraft, bench, drums, HangarLift to the roof over the runway. Landly Auto: LandlyAutoLift + parapet roof.
  Test `tests/landmarks_roof_test.gd` 0 fail. City scan list is now done (rest = walls/monorail/arch/containers).
- DONE (23 Dec, chat b3af5288): **LIFTS + ROOFS ON THE LAST SEALED TALL BUILDINGS** — new audit `tools/ai/scan_towers.gd`
  (rays every 3 m, tall >22 m clusters outside BQBuildingsData with no BQLift stop) found 10, all in landly_batch3:
  Central Park edge blocks/towers and Neon Strip venues. `scripts/landly_tower_lifts.gd` (BQTowerLifts, hooked in
  main.gd right after batch3.build) gives 13 buildings (5 park blocks, 3 park towers, Starlight Casino, Landly Grand
  Hotel, Sky Bar, Pulse Nightclub, Royale Tower) a lit street LIFT door + "LIFT ▲ ROOF" sign, a roof lift hut
  ("LIFT ▼ STREET"), 1 m parapet (sniper cover), roof-cap collider (park) / walkable neon crown (hotel, roof 61.3 m).
  Two merged meshes total (park + strip). Test `tests/tower_lifts_test.gd` 0 fail (up + down on all 13);
  tier47 / tier48 / landmarks_roof / batch3 / city_map 0 fail. Pushed 0219731. Scan now finds 0 sealed tall towers.
- DONE (23 Dec, chat b3af5288): **ALL PARKED CARS DRIVABLE** — the 99 scenery cars from `landly_batch3.parked()` (Neon
  Strip kerb, stadium + airport car parks, fire-station ambulance, park vans/pickups; buses excluded) join group
  `bq_parked_props` (meta `car_kind`). `city_interact.nearest_parked_prop()` shows ENTER CAR beside one;
  `borrow_parked_prop()` swaps it for a BQCityCar on the same spot. Test `tests/parked_cars_test.gd` 0 fail (one of each
  of 12 kinds). city_interact / car_gun / batch3 / t50_syndicate 0 fail. Pushed d145a0a.
  KNOWN FLAKY (also on old code): car_seats_test "the button says GET IN with a car-door picture" and
  "a bodyguard sits in his seat" fail on some runs (moving traffic timing) — fix the test's wait, not the game.
- DONE (23 Dec, Lovable chat 72acedf9): **TAP-TO-BOARD DOOR BUTTON** — `scripts/bq_board_button.gd` (BQBoardButton,
  built by CityInteract._setup as child "BoardButton"). A pill near the TOP-centre of the screen (y 118 px, under the
  top bar) pops up whenever ANY vehicle is within 24 m: rental cars, taxis (HIRE TAXI), stopped street traffic,
  parked scenery cars, flyable helicopters, Ella's convoy car / helicopter / jet / yacht (via EllaOps
  `_update_context_button` + `do_context_action`), and anything in group `bq_boardables` (boats, sky-train — see
  below). Vector pictures (car / van / taxi / heli / plane / ship / train, no emoji font). ONE TAP: player.gd meta
  `auto_walk` makes the hero walk (jogs > 6 m) to the door; the stick cancels; no progress for 1.6 s -> short glide;
  at the door the normal enter path runs (door swings, car_enter anim). Scans 4x/s only (phone-light).
  Test `tests/board_button_test.gd` 0 fail; parked_cars / city_interact 0 fail.
  To add a new vehicle type: put a node in group `bq_boardables` with `board_candidates(p, range) -> Array` of
  {kind, label, node, pos, act:"custom", provider:self} and `board(c, player, interact)` (+ optional `board_point(c)`).
- DONE (23 Dec, chat 72acedf9): **SAIL THE MARINA BOATS** `scripts/bq_boat_ride.gd` (BQBoatRide, under CityInteract):
  the 12 pontoon boats (batch3 "bob" movers) -> BOARD BOAT (ship picture). Stick = throttle / steer, max 11 m/s,
  kept on water (`is_water`: x < SHORE_X, or x < QUAY_X and z < HARB). GO ASHORE pill (top) -> quay beside the boat
  (far out at sea: boat goes back to its pontoon). **SKY-TRAIN RIDES** `scripts/bq_monorail_ride.gd` (BQMonorailRide):
  TAKE THE TRAIN at both station lift towers (LANDLY CENTRAL x -40, DOWNTOWN x 100) -> lift up, wait, step in when
  the train dwells, ride (hero follows the middle car), GET OFF HERE at any stop -> lift down to the street.
  Test `tests/boats_train_test.gd` 0 fail. Not done: the bay boats / airliners / freight trains are still scenery;
  jet / yacht doors don't swing yet. DONE: flyable helicopters now have a cabin door (`BQFlyableHeli.swing_door`,
  `door_open_close`) that swings open + shut on board and on GET OUT (helicopter_flight_test 0 fail).
- ▶ NEXT (after this push): 1) cars baked into the main city model still static, 2) water swim/splash polish,
  3) camera clipping through walls (CameraRig SpringArm3D collision mask), 4) your hired agents vs enemy snipers
  look (outline colour / uniform), 5) live tiers 44 -> 1 (BQLadder.TOP_TIER=45; docs/TIERS_45_TO_49_PLAN.md generic
  tier config), 6) Ella jet/yacht door swing, airliner + freight train boarding via `bq_boardables`.
- ▶ NEXT (after d145a0a): water (ocean/pools/rivers swimmable everywhere?), camera polish (wall clipping), player
  agents vs enemy snipers look distinct, cars baked inside landly_city.glb are still static meshes (not drivable).
- FIXED (23 Dec): Ella's helicopter arrival (`ella_entourage.gd`) left the hero frozen in mid-air with physics off if
  the helicopter vanished mid-arrival -> new `_abort_arrival()` puts her + guards on the ground. This was the real
  cause of intermittent stairs_roof_test failures ("climbed 0.00 m").
  NEXT: city-wide scan for other painted/non-enterable blocks (use BQPlotClear + BQMeshKit the same way), water
  (ocean/pools/rivers), all parked cars drivable, camera polish, player agents vs enemy snipers look distinct.
- NEXT: casino podium / college library / villas still procedural boxes — rebuild the same
  way (continuous GDScript meshes, vertex colours, one material). Houses already have doors + interiors for all
  126 buildings (`scripts/landly_homes.gd`).

## >>> 22 Dec 2026 afternoon (Lovable chat 3f747586) — LATEST, READ FIRST <<<
Owner brief: make Tiers 50 + 49 (and the rest) much HARDER with many more men; tier result screen with every
detail after each tier; REWARDED ADS after every mission (win or fail), career too, and while the live match
screen loads; check the city landmarks (stadium etc.) — real 3D, no painted fakes, enterable.
- DONE: TIER 50 HARD MODE — `scripts/t50_syndicate.gd` (BQT50Syndicate, "RED VIPER SYNDICATE" army, local per
  phone like the 45-48 gunmen). Airport siege (28 ring + 3 per gate + 6 roof snipers, respawn 40 s), 6 road blocks
  with barricade + 6 gunmen on the escort's road, hit squads of 5 every 55 s (cap 15) ahead of the president.
  Gunmen within 16 m of the president take 0.45 %/s each (half in a car) on the holder phone (`_viper_pressure`).
  Groups spawn only when you come near; gunmen > 90 m sleep (PROCESS_MODE_DISABLED + hidden). Numbers in
  live_config "tier50" (new `BQLiveConfig.tier50_value`). Objective line shows ROADBLOCKS n/6 + VIPERS NEAR.
  Test `tests/t50_syndicate_test.gd` 19/19; tier50_mission / assign / fill_order 0 fail.
- DONE: TIER 49 HARD MODE (`tier49_mission.gd` `_hard_mode` / `spawn_wave` / `enrage`): 24 SP + 6 snipers, SP back
  in 28 s, reinforcement WAVES of 6 through the base gate every 75 s (first at 60 s, cap sp_max 60), the Commander
  (12x life) calls 6 personal guards at 40 % and again at 15 % and hits 1.4x harder; SP > 100 m from you sleep.
  tier49_mission_test 0 fail (new HARD checks).
- DONE: TIERS 48-45 HARDER (live_config only + tier 47 rows of 3 gunmen per room): T48 6 robbers per truck, 16 street
  crew, 6 snipers, 16 police/army, lieutenant 5x, respawn 40 s; T47 5 gunmen per room, Dealer 6x, respawn 45 s;
  T46 5 Red Wolves per bomb, 10 hijackers, Voss 6x, defuse 10 s; T45 6 Mob per zone. Enemy life/damage up on each.
  Their tests updated to the new numbers: 0 fail each; live_config_test, ladder_test 0 fail.
  (tier49_district_test: all 6 towers now hold an SP sniper — test updated, OK.)
- DONE: TIER RESULTS SCREEN — `scripts/bq_tier_results.gd` (BQTierResults). After every live tier (45-50, win or
  fail) a card with every detail: mode, team, place of N, team points / damage, kills by type, time, tier extras
  (bombs, hostages, gold, waves, Red Viper kills, road blocks…), ladder (PROMOTED / STAY / RELEGATED), coins,
  credits, XP. Career: card after every mission + on OUT OF TIME (`mission_system.gd`).
- DONE: REWARDED ADS — Poing Studios AdMob plugin v5.1.0 (MIT) in `addons/admob` (GDScript only; C#, samples,
  docs removed) + Android AARs for Godot 4.7.2 in `addons/admob/android/bin`; plugin enabled in project.godot.
  `scripts/bq_ads.gd` (autoload BQAds): UMP consent -> MobileAds.initialize -> keeps one REWARDED INTERSTITIAL
  loaded. Results card shows "AD STARTS IN 5 — SKIP" then plays it; watched to the end = extra BQ COIN
  (reward_coin_mult x coins earned, min 50; never credits). Live match screen: ad break while "FINDING YOUR TEAM"
  (`online_session.gd`). Max 1 ad / 60 s. live_config "ads" block (enabled, ids, countdown, cooldown, reward).
  !! OWNER TODO: create the AdMob app + a Rewarded Interstitial ad unit, then put the APP ID in project.godot
  `[admob] general/android/app_id` and the AD UNIT ID in live_config ads.android_rewarded_interstitial.
  Until then GOOGLE TEST IDs run (shows "Test ad", pays nothing). Not yet tested in a real Android build.
  Test `tests/ads_results_test.gd` 0 fail; full tier / career / coin / wallet suite 0 fail.

## >>> 22 Dec 2026 midday (Lovable chat d2593ec8) — LATEST, READ FIRST <<<
- OWNER RULE — MONEY (22 Dec, replaces the "coins for agents" change fa48e8d):
  * **BQ COINS buy ONLY vehicles** (cars, helicopters, jet, yacht — price_list type "car") **and the 2 starter
    weapons per hero** (Ella Pulse Pistol 1250 + Arc SMG 2250 coins, EP Volt Pistol 1250 + Twin Arc 3000 coins).
  * **AGENTS, GUARDS, HEROES and every other weapon = BQ CREDITS ONLY.** Credits are the revenue, keep them hard to get.
  * Enforced in code: `BQPriceList.coins_allowed()` (COIN_TYPES car/weapon; a live price override can't open coins
    on an agent), `hire_agent` / `hire_bodyguards` refuse "coins" with reason `credits_only`, `buy_store_item` and
    `ep_buy_gun(id, "coins")` refuse items without a coin price. Agents page coin button removed; EP store has a gold
    "BUY GUN • ◎ N BQ COINS" button for the 2 starter guns.
  * Hero stores (EP, Ziking, Star, Goodshina, Arsenal) used to LABEL credits as "COINS" — now "BQ CREDITS"/"CREDITS"
    (EP's tab "COINS" -> "CREDITS"). They always charged credits; only the words changed.
  * Test `tests/coin_vehicles_test.gd` = coin-rule test, 28/28. Store/price/wallet/guard tests pass.
- DONE: TIER 48 COIN HELICOPTER RENTAL — `tier48_mission.gd` rent_heli(): gold button "🚁 RENT HELICOPTER • ◎ 600
  BQ COINS" near your van (live_config tier48.heli_rent_coins 600, heli_rent_max 3, one at a time). Spawns a
  BQFlyableHeli on a pad 14 m out from the van, map glyph H, msg `g_heli` to the team. Carry a crate on board,
  land within 18 m of the van (AIR_BANK_RANGE) = banked. tier48_mission_test 39 checks, 0 fail.
- DONE: TIER 47 "CASINO HOSTAGES" — `scripts/live_tier47.gd` (BQTier47 seating, T47-n, unlock "tier_47"),
  `scripts/tier47_mission.gd` (BQTier47Mission), wired in online_session (join_tier47 / is_tier47 / lobby
  realtime:bq-t47-lobby / HUD "HOSTAGES ♠"), main.gd, home_page.gd (♠ TIER 47 button, locked until top 4 of T48),
  live_config "tier47" block + ladder "47", BQLadder DEFAULT "47" and TOP_TIER 47.
  Story: Black Ace gang holds 20 hostages in 5 rooms on the Neon Strip (Cash Cage, Poker Room, VIP Lounge, Slots
  Hall, High-Roller Bar), 3 gunmen per room, 4 roof snipers, boss THE DEALER, SWAT cordon (neutral scenery).
  Clear a room -> stand by a hostage 2 s = FREE -> max 2 follow you -> your team ambulance (green beam) = SAVED.
  Hit a hostage = -50 (Hostage body has take_damage, groups "hostages"+"no_aim"; ability_system auto-aim skips
  "no_aim"). 3 hits = lost. Going down leaves your hostages free for anyone. Gunmen respawn (75 s) only in rooms
  still holding hostages. Points saved 120 / gunman 15 / Dealer 90 / hit -50. Online events h_free h_drop h_save
  h_lost h_pts. tests/tier47_mission_test.gd 33/33; tier48/49/50, ladder, home flow, combat tests pass.
  LIVE SERVER: like Tier 48, the separate live-server project must accept tier 47 seat locks (owner republish).
- DONE: TIER 46 "AIRPORT LOCKDOWN" — `scripts/live_tier46.gd` (BQTier46, T46-n, unlock "tier_46"),
  `scripts/tier46_mission.gd` (BQTier46Mission); wired like Tier 47 (join_tier46 / is_tier46 / lobby
  realtime:bq-t46-lobby / HUD "BOMB SQUAD ✈", main.gd, home ✈ button locked until top 4 of T47), live_config
  "tier46" + ladder "46", BQLadder TOP_TIER 46. Landly International Airport apron: 5 bombs at gates A1-A5 (x 358,
  z -380..-280), staggered countdowns (420 s + 60 s each), 3 Red Wolf guards each, 4 snipers on the terminal roof.
  Stand by a bomb 8 s = DEFUSED; ANY damage to your hero restarts it (rivals interrupt); b_start tells the arena.
  Bomb at 0 explodes (60 dmg within 12 m). Hijacked jet (private_jet.glb) at runway head (414,-400): 6 hijackers +
  COLONEL VOSS; door opens when they're down, 5 s at the door = COCKPIT +400 (first team only); else it takes off at
  600 s. Points defuse 150 / wolf 15 / Voss 90 / cockpit 400. Events b_start b_done j_take b_pts.
  tests/tier46_mission_test.gd 26/26. Live server must accept tier 46 seat locks too (owner republish).
- DONE: TIER 45 "KING OF LANDLY" — `scripts/live_tier45.gd` (BQTier45, T45-n, unlock "tier_45"),
  `scripts/tier45_mission.gd` (BQTier45Mission); wired like 46/47 (join_tier45 / is_tier45 / lobby
  realtime:bq-t45-lobby / HUD "KING ♛", main.gd, home ♛ button), live_config "tier45" + ladder "45", TOP_TIER 45.
  5 zones: HARBOUR (-150,-340), CASINO SQUARE (210,109), HOSPITAL (186,-62), STADIUM (362,205), TOWER ROOF (ray
  from 400 m onto Landly Tower -110,24). Each neutral zone has 3 Landly Mob fighters; clear them, stand alone 5 s
  = CAPTURE (+50, z_own). Owned zones pay 2/s (roof 3/s, x2 in the final 120 s); income is computed identically on
  every phone from ownership (never sent). Rival heartbeat z_in (1/s, fades 2 s) = contested, no income/capture.
  Coin helicopter rental at your start pad (600 coins, max 3). 1st place = crowned KING OF LANDLY (stat t45_crowns);
  top 4 unlock "tier_44" (not built yet). tests/tier45_mission_test.gd 23/23.
  ALL TIERS 50 -> 45 ARE NOW BUILT. Live server must accept seat locks for tiers 47, 46, 45 (owner republish).
- NEXT: owner to try tiers 47-45 on a phone; then generic live_tiers.json (plan §4) or Tier 44+ ideas;
  Tier 49 split question still open (4 up / 8 stay / 3 down).
- (old) NEXT: Tier
  46 Airport Lockdown, 45 King of Landly (docs/TIERS_45_TO_49_PLAN.md).

## >>> 22 Dec 2026 morning (chat b3af5288) — LATEST <<<
- FIXED the 2nd failed test-phone build (run 50989734613): only `car_gun_test` "dragging SHOOT rotates the aim to
  the other side" failed — since 3b38eb0 the driver's resting arm is his own (right) window, the test hard-coded "r".
  Test now compares with the resting side (374e0b1). 0 failures.
- DONE: TIER 50 FILL ORDER (owner): escort team -> 2 hunter teams -> next escort -> 2 hunters … each team fills to
  4 first, freed seats refilled in that order. Game `live_tier50.gd` FILL_ORDER + `tests/tier50_fill_order_test.gd`;
  live server repo `src/lib/tier50.ts` FILL_ORDER + GAME_SEQUENCE updated (identical 130-player sequence).
  Server change needs the Live Server project REPUBLISHED (owner) to go live.
- PLAN: Tiers 49-45 + promotion / stay / relegation + "new tier goes live with no server prompt":
  `docs/TIERS_45_TO_49_PLAN.md`. Waiting for the owner's OK on the rules before coding.

## >>> 22 Dec 2026 (Lovable chat e66a6327) <<<
- The test-phone build (workflow test-apk.yml, run 50913682065 on f21be3a) FAILED in the full test suite, so no APK
  was made. Fixed + pushed (680e6b2, 3b38eb0):
  * Godot 4.7.2 (the CI version) errors on `String(null)` ("Nonexistent 'String' constructor") — `obj.get("x")`
    is null when the property is missing. NEW `scripts/bq_str.gd` `BQStr.of(v)` ("" for null); every
    `String(x.get("..."))` in scripts/tests now uses it. USE BQStr.of() FOR ANY NEW obj.get() TEXT.
    This broke Ella's Portal Gun (BQHeroArsenal._is_boss/_is_tech on targets without enemy_type).
  * Portal Gun: its ray now passes through people (CharacterBody3D/RigidBody3D) and stops only at walls, so it
    no longer teleports you 1 m when an enemy stands in front.
  * Car gun: with no target the arm now goes out of the hero's OWN window (driver = car local -X, right-side
    seats +X). Before it pointed across the car to the passenger window.
  * Map ground arrow: re-made when the scene changes (never left outside the tree / freed).
  * Tests built before the % damage table (BQDamage) used health=100000 targets, which Star (12x) now one-shots:
    car_window, car_combat, eye_laser, star_kit Starfall now give their targets `set_meta("tier_health", N)`.
  * car_seats_test passed 0 failures but the engine crashed at exit (signal 11): it now frees the city first.
- LOCAL TESTING TIP: cloud_sync pulls this machine's cloud profile (owned weapons, auras). Delete
  ~/.local/share/godot/app_userdata/<project>/ before each test, like CI's fresh machine, or store tests
  fail for no reason ("a bought weapon appears on W2", "Neon Pulse aura equipped").
- Local re-runs all 0 failures: hero_weapons100, star_kit, eye_laser_life_bar, car_window, car_combat,
  car_seats, city_map. A new test-phone build was dispatched after this push (check Actions > Build Test APK).

## >>> 21 Dec 2026 late (Lovable chat e66a6327) <<<
- DONE: TIER 49 SERVER SEAT LOCK (NEXT STEP item b).
  Server (repo bq-sqwad-live-server, commit cbcc756): SAME routes `/api/public/t50/claim|heartbeat|release` take
  `"tier": 49` (no tier = 50); `/seats?arena=N&tier=49`. 15 teams x 4 per T49 arena, side "raid", gate 0, code T49-n.
  Stored in the existing `t50_seats` table with arena = 100000 + n (NO schema change); every query is range-filtered
  per tier; a player who moves tier has the old seat freed. Server unit tests 17/17, build ok.
  !! It goes live only after the Live Server Lovable project syncs + is REPUBLISHED (owner: publish
  https://bq-sqwad-open-arena.lovable.app again). Until then the live server ignores `tier` and hands a T50 seat.
  Game: `scripts/t50_seat_lock.gd` var `tier` (sent on every call); a Tier 49 claim answered with a T50 seat is
  released at once and reports `no_t49` -> `online_session._join_tier_seat()` falls back to presence seating.
  `online_session` now locks seats for live_tier 49 AND 50 (switching tier releases the old seat first).
  Tests: NEW `tests/t49_seat_lock_test.gd` (old-server path verified live; new-server path runs automatically once
  republished), t50_seat_lock 16/16, tier49_mission 0 fail, tier50_assign 0 fail.
- NEW: QUICK CHAT (light stand-in for voice): CHAT button (top centre, only in a room) -> 8 calls (FOLLOW ME!,
  NEED HELP!, ENEMY HERE!, ON MY WAY, PROTECT THE TARGET!, GOOD JOB!, WAIT FOR ME, LET'S GO!). Room broadcast
  "qc" {id,n,i,tm}: only the phrase INDEX travels (no free text = no moderation problem), Tier 49/50 team-only,
  spam guard 1.5 s send / 1.2 s receive, feed max 4 lines, 5 s each. `scripts/quick_chat.gd` (BQQuickChat),
  `online_session.send_quick_chat/_on_quick_chat`. Test `tests/quick_chat_test.gd` 15/15.
- NEW: ONLINE POWER EFFECTS — a friend's power now draws a light copy of its effect on their hero on my
  screen (`remote_player.remote_power_fx`, Star/EP/Goodshina/other). Phone-safe: 45 m range, 1 per 0.25 s per
  friend, off when BQPerfGuard scale < 0.6, no camera shake. Test `tests/remote_power_fx_test.gd` 0 fail.
  (`online_play_test` still shows its 2 known checks that need a real second phone.)
- CHECKED (e) Play policy: last release AAB/APK (run 49868285851) has targetSdk 36 / compileSdk 36 = meets the
  Google Play rule for new apps + updates since 31 Aug 2026. Permissions only INTERNET, ACCESS_NETWORK_STATE,
  VIBRATE (+ BILLING). PRIVACY.md exists — owner must paste its URL into Play Console + fill Data safety
  (player id, name, scores sent to the BQ servers; no location/contacts/camera).
- CHECKED (c) cleanup: 604 asset files have no text reference, 164 MB, but ~152 MB are Mixamo FBX sources /
  reference videos that the Android export ALREADY excludes (export_presets exclude_filter) — they are the
  rebuild sources, KEEP. ~12 MB left are mostly textures loaded from inside .glb files + brand icons (logo rule:
  keep). Nothing safe to delete without a per-file check in the editor -> left as is.
- FIXED: `home_flow_test` (EP is a paid hero -> the test profile owns EP first). 0 failures.
- CHECKED (already done, notes were stale): career NPC damage IS on BQDamage (`enemy_prototype.take_damage` /
  `hero_hit`, test `career_enemy_damage_test`); 9f camera wall guard exists (`player._camera_guard`).
- Website (repo squad-quest, commit b0bc34e): live leaderboard with 50 tier badges, search, tier filter,
  players-online from bq-lobby, announcement ticker. See that repo's CONTINUE_HERE.md.

## >>> 21 Dec 2026 (chat b3af5288) — START HERE <<<
Plan + checklist: `docs/NEXT_PLAN_TIER49_AGENTS.md` (owner brief `docs/source_prompts/owner_brief_2026-12-21_tier49_agents_capacity.txt`).
- DONE: unlimited bodyguards — contracts stack (`hire_bodyguards` adds), `permanent_guards` uncapped, `get_bodyguard_count()`
  = contract + permanent + 2-game guard. `BQEllaEntourage`: 8 on screen (3 in live), rest are reserves that replace a
  downed guard (`_replace_fallen`). Test `tests/unlimited_guards_test.gd` (resets the saved profile at the end — tests
  share user://, delete `~/.local/share/godot/app_userdata/BQ SQWAD 27/bq_sqwad_profile.json` if guard tests act odd).
- DONE: hired agents really come (`scripts/bq_agent_squad.gd`, node `AgentSquad` added to the player by EllaEntourage,
  for EVERY hero): SNIPER on an overwatch/rooftop spot with a new `sniper` rifle (BQGuardLoadout), BOMBER lays
  proximity bombs, CONVOY = 2 armed escorts. `register_mission_completion` now calls `consume_agent_game()`.
  Test `tests/agent_squad_test.gd`. Known: `ella_store_ops_test` "weapon joins wheel" fails on main already;
  its evacuation check is timing-flaky.
- DONE: Pause menu ★ HIRE AGENTS panel (`bq_pause_menu.gd` open_agents/hire_agent), prices from price list.
  Test `tests/agents_panel_test.gd`.
- DONE: TIER 49 "TAKE DOWN THE COMMANDER": `scripts/live_tier49.gd` (BQTier49 seats: 15x4=60 per arena, T49-n,
  endless arenas, only `tier_49` unlocked), `scripts/tier49_mission.gd` (Container Fort on the harbour container yard
  at (-128,0,-330): sandbags, 2 watchtowers + searchlights, command post + red flag; General Kade THE COMMANDER = boss
  x commander_life; SP unit 10 elite_guard + 2 snipers on the stacks, respawn; Commander life SHARED via t50_send
  "c_hit"/"c_down"; places by damage; top 3 unlock `tier_48`). `online_session.gd`: `live_tier`, `join_tier49()`,
  `is_tier49()`, lobby `realtime:bq-t49-lobby`. `main.gd` starts it. Settings in `data/live_config.json` "tier49"
  (`BQLiveConfig.tier49_value`). Test `tests/tier49_mission_test.gd`; Tier 50 tests still pass.
- DONE: LIVE menu button "★ TIER 49 — TAKE DOWN THE COMMANDER" (locked look until promoted) in home_page.gd.
  Known on main before this: `home_flow_test` fails 3 checks "picking EP" (EP is a paid hero now, test not updated).
- DONE (21 Dec, chat d2593ec8): plan item 4 — TIER 49 MAP = **KADE MILITARY BASE** (`scripts/tier49_district.gd`,
  BQTier49District extends LandlyMegakitCity). New walled land SOUTH of the city (x -150..150, z -436..-650, 64,200 m2),
  built ONLY while a Tier 49 match runs. Gate: the city south wall is split at runtime (20 m gap on Avenue South x=0).
  T-wall perimeter + razor wire, 6 guard towers (glowing searchlight cones, no real lights), MegaKit Command HQ +
  4 barracks + armoury + comms (box collision), hangar with helicopter, helipad, motor pool trucks, fuel farm,
  rotating radar, red flags, container stacks + jersey barriers as cover. Mission: `fort_centre` = base parade
  ground (0,0,-540); SP snipers stand on tower platforms; seated players start at `staging_spot(team)` outside the
  gate. Test `tests/tier49_district_test.gd` (16 checks); tier49/50 tests still pass. Static boxes are merged per
  material (`_merge_flush`) — add new props with `_b()`.
- DONE (21 Dec, chat 72acedf9): GOODSHINA POWER FX — `scripts/goodshina_fx.gd` (BQGoodshinaFX, yellow/gold, light:
  reuses BQHeroFX.lightning + BQStarFX flare/ring/flash, no new rigs). Wired in `ability_system.gd`: Electric Strike
  (sword-hand charge + zap arc on every chained target), Disappearance (crackling vanish shimmer, flash ring on
  reappear), Teleport Blink (streak between both ends), Thunder Storm (storm cloud above her for the whole storm,
  sky bolts, flash every 3rd bolt, finale). Test `tests/goodshina_fx_test.gd` 13/13. hero_power/combat/advanced,
  hero_fx, ep_fx, star_fx pass. FIXED: `goodshina_character_test` crashed at line 145 (enemies defeated by the ambush
  strike — one damage table is percent-of-life — then reused); it now brings fresh enemies. 55/55 pass. Run Godot tests one at a time; star_fx flakes when 7 run at once.
- TIP: the repo is PUBLIC — `git clone --depth 1 https://github.com/Bqsqwadtechnologies/Bq-sqwad-game-.git` takes
  ~50 s. Do NOT download file-by-file through the connector (hits GitHub's API rate limit). Push with ghpush.py.
- DONE (21 Dec, chat 72acedf9): ★ AGENTS store page shared by EVERY hero store — `scripts/bq_agents_store.gd`
  (BQAgentsStore, group `bq_agents_store`, one instance on the root). `BQAgentsStore.add_agents_tab(tabs, store)` sits
  next to the 20 WEAPONS tab in Star/Ziking/EP/Ella stores; Goodshina's store has a ★ HIRE AGENTS footer button.
  Page: list of 5 contracts (sniper, bomber, convoy, 2-game guard, permanent guard), rotating 3D preview of the agent
  (bodyguard GLBs / convoy SUV), what they do, games left, HIRE (BQGameState.hire_agent). BACK reopens the hero store
  (Ella on her current tab). Test `tests/agents_store_test.gd` 17/17; ep/goodshina/ziking store, hero_arsenal,
  agents_panel pass; `ella_store_ops_test` updated for the 8th tab (still only the old "weapon joins wheel" fail).
- DONE (21 Dec, chat 75fbf98f): SHARED ONLINE CARS (plan item 7, half) — `scripts/bq_shared_ride.gd` (BQSharedRide).
  A team mate's car on your phone is now a real BQCityCar in "remote" mode (`remote_player._show_car`, group
  `bq_remote_cars`, seat 0 = their driver, `remote_owner` = their remote; shots on it go to THEIR phone, never wreck
  here). Walk up: ACTION = "RIDE WITH <NAME>" (rivals' cars never offered) → in through a free door as a rider.
  State packet `veh` adds `rid` (driver id) + `o` (where you sit, car frame); every phone (driver too) draws riders in
  that seat. Same seat at once → lower player id keeps it. Driver gets out / leaves → riders step out
  (`eject_local_rider`, `city_interact._lost_car`). Firing out of the car you sit in passes the car body (bq_teams).
  BUG FIXED: `remote_player.pid` was NEVER set → every Tier 50 PvP hit was sent with "to":"" and dropped by the
  victim's phone. Now set in `online_session._remote_for` (+ from state id). Test `tests/shared_ride_test.gd` 18/18;
  car_seats 12, t50_escort 41, tier50_mission 30, city_interact 53 pass. `online_play_test` 2 FAILs need a 2nd
  machine (same on main before).
- DONE (21 Dec, chat 75fbf98f): ANTI-HANG on phones — `scripts/bq_perf_guard.gd` (autoload BQPerfGuard, phones + web
  only): 3 slow seconds (< 80 % of 85 % of the FPS cap) → render scale -0.08 (min 0.5; at <= 0.55 sun shadows off),
  12 smooth seconds → +0.05 back up to the player's Settings scale (the ceiling; changing Settings resets it). Counts
  frames > 250 ms (`hitches()`). Test `tests/perf_guard_test.gd` 9/9. Also `remote_player.gd`: a friend's hero
  model, car and guards now load on a THREAD (`packed_async`) — joining players used to freeze every phone in the room.
- DONE (21 Dec): PLAN ITEM 5 — ONE STORE LAYOUT. `scripts/bq_store_kit.gd` (BQStoreKit.tile / grid / select_in):
  150x150 tile = badge top-left, tag top-right, picture, NAME, "Status" line; selected = thick border. Used by EP,
  Ziking, Star, Ella (list is now a 2-column tile grid, nodes still "Item_<id>") and Hero Weapons stores ("Card_<id>").
  Goodshina keeps its upgrade rows. Test `tests/store_layout_test.gd` 15/15; ep 60, ziking 48, ella ops 64,
  arsenal 26, agents 17, goodshina 17 all pass.
- DONE (21 Dec, chat 75fbf98f): PLAN ITEM 6 SERVER SEAT LOCK. Server built by the owner inside the Live Server
  Lovable project (published at https://bq-sqwad-open-arena.lovable.app — keep that project alive, the game points at it;
  pushing its code elsewhere does NOT move its backend). Routes (JSON, CORS open):
  POST `/api/public/t50/claim` {player_id, player_name, player_token} -> {arena, team, slot, side, gate, code};
  POST `/api/public/t50/heartbeat` {player_id, player_token} -> {ok:true} / 404 no_seat; POST `/api/public/t50/release`;
  GET `/api/public/t50/seats?arena=N` (names only). 400 invalid_input, 403 invalid_player_token, 503 try_again.
  Seats unseen 30 s are freed. Game side: `scripts/t50_seat_lock.gd` (BQT50SeatLock, child `T50SeatLock` of BQOnline):
  private token = 32 random bytes hex in user://online.cfg [player] seat_token (never broadcast), claim with retries,
  heartbeat every 10 s, 404 -> reclaim (`seat_changed`/`seat_lost`), release on leave_room + window close.
  `online_session._join_tier_seat()`: Tier 50 claims first and joins THE server seat (`_t50_apply_locked`,
  `_t50_locked` stops presence resettling); if the server can't be reached it falls back to the old presence seating.
  Tier 49 still uses presence seating (server only has Tier 50 — add /t49 routes there if wanted).
  Tests: `tests/t50_seat_lock_test.gd` 16/16 against the LIVE server (simultaneous claim, repeat claim, heartbeat,
  wrong token, release, reconnect, 404 reclaim, fallback); `tests/t50_seat_stale_check.gd` (36 s, stale seat freed) ok;
  tier50_assign passes. Not added on server: per-player rate limiting (owner must confirm).
- NOT STARTED: team voice chat. Godot has no built-in Opus; raw mic audio over the realtime socket would be heavy
  on phones. Do it only with a compressed codec or a dedicated voice service, and keep it off by default.
- NEXT: plan items 4-7 still open except Goodshina FX (item 5: AGENTS tab + preview done; the hero stores still each
  have their own layout code): 4 fort district art DONE, 5 store layout DONE, 6 server seat lock DONE, 7 shared online
  cars DONE — team voice still open (see above).

Any AI picking this repo up: read this file top to bottom, then continue from **"Hero powers audited 20 Dec: all 20 powers reachable (Star Energy Burst was unwired, now fires from Primary when 3+ enemies within 8 m). Listing: docs/HERO_POWERS.md.

▶ NEXT STEP"**.
Owner chats: https://lovable.dev/chats/5b25494b-08f5-4a9d-92c8-1c3794122de1 (latest), b3af5288-c997-4edb-908e-b3842532b406 (owner: Isaac Oshiomole)

> **LIVE (21 Dec 2026): Tier 50 "Protect the President" plan → `docs/LIVE_TIER50_PLAN.md`. Repo roles: squad-quest = public website (leaderboard only), bq-sqwad-live-server = realtime for the game (no EP dashboard), bq-sqwad-cloud-chronicles = database + EP dashboard (not published).**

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
| Owner's latest brief (#4: hang, audio, live, hands, health, redesign) | `docs/source_prompts/owner_brief_2026-12-19_rebuild_hang_audio_live.txt` |
| Owner's 19 Dec brief #1 (word for word) | `docs/source_prompts/owner_brief_2026-12-19_behaviours_bodyguards_pause.txt` |
| Older owner prompts | `docs/source_prompts/*.txt` |
| Landly City reference photos | `assets/world/landly_city/reference/` (see `docs/LANDLY_LIVE_CITY.md`) |
| Final polish progress log | `docs/FINAL_POLISH_PROGRESS.md` |
| Aura / presence / currencies | `docs/AURA_AND_FEEL.md` |
| Rigging how-to (Mixamo → Blender → GLB) | `docs/CHARACTER_RIGGING_WORKFLOW.md`, `tools/character_rigging/*` |
| Home-page music upload folder | `assets/audio/home_music/` (README inside; also `BQ Squad Music/README.md`) |
| Release signing secrets (GitHub repo secrets) | `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` |
| Run one check | `godot --headless --path . -s res://tests/<name>.gd` (Godot 4.7.x) |

## Brief #4 (19 Dec) — DIAGNOSIS
| # | Problem | Root cause found |
|---|---|---|
| 1 | "Game hangs at the intro" | First-visit city flyover (`scripts/landly_city_flyover.gd`) ran **24 s** over the whole city (streams far districts → frame stalls) and its tap-to-skip used `_unhandled_input`, which the on-screen controls swallow on phones → looked frozen. Caption showed a literal `\n`. |
| 2 | Loading slow, % wrong | `home_page._start_game()` switched scene as soon as `main.tscn` was loaded, while the 45 MB city GLBs were still loading on a thread → `main.gd` `load()`ed them again on the main thread → ring frozen at 92 %. % was an unweighted average of 4 files. |
| 3 | Background talking/noise | `BQSfx` hero quips, announcers, NPC chatter, place loops; `BQGameAudio` city/area music; `BQCitySounds` traffic/cafe/birds; interiors, Club Verde music, TV crowd. |
| 4 | Live "could not reach server" | Socket to Lovable Realtime opens fine from CI/sandbox (`phx_reply` ok). Phone case = first connect attempt closing before open on mobile data / 12 s join deadline too short. |
| 5 | Hands folded, no gun in hand | Measured: EP/Ella/Goodshina idle+walk clips have the hands 3-5 cm apart (retarget onto narrow shoulders); normal sprint used the super-speed "speed_run" clip (arms back). Basic FIRE never showed a gun model. |
| 6 | One strike kills | Enemy hits up to 30×tier; no per-hit cap. |
| 7 | Settings button does nothing | `home_page._open_settings()` added a new `game_settings.gd` layer, whose `_ready()` hides its own panel → nothing appeared. |
| 8 | SQUAD spelling | Team word was "SQWAD" in live menu / pause / HUD. |
| 9 | Fake-looking city/UI | Photo-billboard districts + edited textures. Needs a real redesign (see FIX PLAN step 9). |

## Brief #4 — FIX PLAN (do in order, push after each)
- [x] 3 Background audio OFF (`BQSfx.BACKGROUND_AUDIO=false`, city/area music, city sounds, interiors, club, TV). Voice/announcer/place files deleted. Home music (`BQHomeMusic`) untouched.
- [x] 6 Per-hit cap: an enemy/boss hit takes at most 5 % of a hero's max health (≥20 hits) — `enemy_prototype.gd hero_hit()`, overlord mortar/shockwave.
- [x] 7 Settings button opens the panel (`home_page._open_settings` → `toggle_settings`).
- [x] 1 Flyover 8 s, 3 shots, skip via `_input`, caption fixed.
- [x] 2 Loading waits for scene + models (`BQPreloader.is_all_ready`), % weighted by file size.
- [x] 4 Live: 6 connect retries, 20 s join deadline, clearer messages (`scripts/online_session.gd`).
- [x] 8 SQUAD wording in live menu / pause / HUD.
- [x] 5 Folded arms FIXED AT THE SOURCE (20 Dec): every rig (heroes, citizens, bodyguards, thugs) shares one 22-bone layout; their Mixamo clips were made for another rest pose. Now `BQAnimFix` (autoload, `scripts/bq_anim_fix.gd`) swaps idle/walk/run/sprint/talk/pistol idle-aim-shoot/punches/sit/drive/swim for **Quaternius Universal Animation Library (CC0)** `assets/animations/ual/ual_standard.glb`, baked per body by `tools/anim_retarget/bake_ual.gd` → `assets/animations/retarget/<model>.res` (direction-matched, so A/T-pose differences don't matter). Measured: hands 0.45-0.88 m apart in locomotion on all 27 rigs (was 0.01-0.2). Re-run the baker after adding/changing a character GLB. No Blender/Mixamo needed. Sprint uses `sprint`; `speed_run` only ≥14 m/s; FIRE shows a pistol (`HeroArsenal.show_basic_gun`).
- [ ] 9 NEW CITY (owner: "delete this rubbish, brand-new city"), phases, push + test after each:
  - 9a Layout: one compact downtown (~600 m square) on a grid — 4-lane avenue loop, 2-lane streets, sidewalks with kerbs, crossings, street lights. Replace photo-billboard districts; drop far districts (also cuts load time).
  - **9b-1 DONE (20 Dec, chat b3af5288)**: the 40 core apartment blocks + glass towers are now built from the
    **Quaternius Downtown City MegaKit (CC0)** on the SAME plots (owner's later brief: keep the Landly layout).
    How: `tools/city_builder/build_city.py` (env `LANDLY_KIT_BUILDINGS=1`, default) no longer models those boxes,
    keeps their collision in `landly_city.glb`, writes plots to `data/landly_city_plots.json`.
    `scripts/landly_megakit_city.gd` builds them at runtime from `assets/world/landly_city/megakit/landly_megakit.glb`
    (40 kit pieces, textures ≤1024, made by `tools/city_builder/pack_megakit.py` from the kit download
    https://quaternius.itch.io/downtown-city-megakit). One MultiMesh per piece per 96 m chunk (181 draw nodes, 12k
    pieces, ~0.6 s build), detail to 175 m, box LOD beyond, box-only shadows. Wired in `main.gd _build_landly_city()`.
    Check: `tests/megakit_city_test.gd`. Rebuild city: `python3 tools/city_builder/make_textures.py /tmp/citytex` then
    `blender -b --python tools/city_builder/build_city.py`. Preview without GPU: render in Blender (hide `-colonly`).
    `interiors_test` (casino) and `landly_live_city_test` (atrium) were failing before; both PASS again after 9b-2 (20 Dec).
  - **9b-2 DONE (20 Dec, chat 72acedf9)**: the outer districts' 36 blocks, 5 Financial/Casino towers and 16 Landly
    Avenue boutiques (57 plots) are on the MegaKit too. `build_expansion.py` writes `data/landly_expansion_plots.json`
    (boutiques keep their brand sign + gold board in the GLB, `door_face` = shop side); `landly_megakit_city.gd` reads
    both plot files. Expansion GLBs shrank 31 MB -> 16 MB. Whole city: 97 plots, ~30k pieces, 379 draw nodes, ~0.45 s.
    GPU-free preview: `tools/city_builder/preview/dump_kit_instances.gd` + `render_kit_city.py` (Blender Cycles).
    Not on the kit yet (bespoke landmark bodies): casino podium, college library, airport terminal, villas.
  - **9b-3 DONE (20 Dec, chat 75fbf98f)**: `scripts/landly_ground_materials.gd` swaps the generated road /
    sidewalk / plaza colours (22 surfaces) for Poly Haven CC0 asphalt_02, concrete_pavers_02, patterned_paving
    (`assets/world/landly_city/polyhaven/`, 1k colour + 512 normal/rough). `scripts/landly_roof_props.gd`: water
    tanks, solar panels, vents (645) + 128 lit shop signs (text drawn only within 70 m), batched in the kit MultiMeshes.
    Check: `tests/megakit_city_test.gd` (19). Still not seen on a real GPU.
    Beach-house pastels DONE: per-plot colour wash on the plaster `Trim_*` pieces only (MultiMesh instance colours;
    brick/metal pieces carry baked vertex colours and are left alone). Not yet seen on a real GPU.
  - 9b Buildings (original plan): modular CC0 kits (Kenney City Kit Commercial/Suburban, Quaternius Buildings) — one style, one palette, no edited photos. 6-8 block types.
  - 9c Enterable houses: 4-6 buildings with real door → interior (lobby, apartment, shop, BQ HQ), loaded on entry.
  - 9d Nature + props: CC0 trees/bushes (Quaternius Ultimate Nature) — TREES/PALMS/BUSHES DONE 22 Dec evening (BQNature); benches, bins still to do.
  - 9e Look: one sky/sun setup, baked-style lighting, mobile LODs; check frame rate on a low phone profile.
  - 9f Camera: spring-arm collision so walls never cover the face; then home UI redesign.
- [ ] 10 Delete unused docs/assets.
## Star eye lasers, life bars, palm grips (20 Dec, chat 75fbf98f) — DONE
- `star_kit.gd`: one straight beam from each eye, burn keeps hurting 2.5 s after the beam, one light per pair.
- `BQOverheadHealth` autoload (`scripts/bq_overhead_health.gd`, `shaders/overhead_health.gdshader`): life bar over
  every hero / teammate / bodyguard / enemy / boss, hidden past 45 m. Enemy label now shows the name only.
- `scripts/bq_grip.gd`: every hand weapon (arsenal, blades, Star kit, Ella guards, aura props) sits in the palm.
- Checks: `tests/eye_laser_life_bar_test.gd` (16), `tests/weapon_grip_test.gd` (16).
- Ziking Mixamo re-rig attempt (124 clips) was ABANDONED by the owner (phone hangs) — never pushed; do not redo.
## Hero power effects (20 Dec, hero chat)
- Done: `scripts/hero_fx.gd` (BQHeroFX) = one palette + beam/lightning/burst/power/shield for all heroes. The old
  sphere/cylinder helpers in ability_system now call it. No white in the effects, brightness is capped in the shaders,
  and effect lights are limited to 6. Ziking = violet + gold. Test: `tests/hero_fx_test.gd`.
- Next (hero chat): Goodshina Mixamo re-rig + motion-capture moves, then her power effects (BQHeroFX yellow).
## Cars: get into ANY car, 4 seats, Ella's guards ride along (21 Dec) — DONE
- Walk up to any slow/stopped street car (traffic brakes for you) or a parked car → the ACTION button pops out as **GET IN** with a car-door pictogram (`scripts/control_icons.gd` "cardoor"). Tap → hero walks to the nearest free door, door swings open, hero sits.
- `scripts/city_car.gd`: 4 indexed seats (0 driver, 1 front passenger, 2 back-left, 3 back-right) — `seat_point_i`, `door_point_i`, `free_seat`, `take_seat`, `leave_seat`, `seat_of`.
- `scripts/city_interact.gd`: `nearest_street_car` / `borrow_street_car` take a traffic car out of `CityLifeManager.vehicle_pool` and turn it into a drivable `BQCityCar`. Riders get EXIT CAR.
- Ella sits in front; up to 3 hired bodyguards board the other seats (`_board_guards`), the rest wait; all step out and follow again on exit.
- Test: `tests/car_seats_test.gd` (0 failures). `tests/city_interact_test.gd` 0 failures (see Tier 50 section).
- NOT done yet: live (online) shared cars — `online_session.gd` only sends `car: bool`; needs car id + seat in the state packet so 4 team mates can share one car.

## Aura intro: phone-hang fixes (21 Dec) — DONE
- DELETED the old first-entry city flyover (`scripts/landly_city_flyover.gd`, call in `main.gd`). The hero's own Aura entrance is the only intro, in career and live (Tier 50 joins the same scene). No Aura button.
- `hero_aura.gd`: helicopter + car models load on a background thread (`load_threaded_request`) at start; the entrance waits up to 3 s for them while frames keep drawing — no blocking `load()` mid-intro.
- Skip now uses `_input`, so a tap skips even when on-screen touch controls would have eaten it.
- Tests: hero_aura_test 0, landly_live_city_test 0 (it now skips the entrance before the college checks), car_seats_test 0.

## Tier 50: one damage table, guards shoot, car damage, own cars, BACK DOOR, story card, aim (21 Dec) — DONE
Brief: `docs/source_prompts/owner_brief_2026-12-21_tier50_damage_camera_convoy.txt`.
- **One damage table** `scripts/bq_damage.gd` (BQDamage) + owner tuning `data/damage_table.json`; full list of every power
  and all 100 weapons vs every body: `docs/DAMAGE_TABLE.md` (regenerate: `godot --headless --path . -s tools/damage_table_doc.gd`).
  Everyone 100 % life; hit % = base × attacker power × type ÷ victim life, 0.5-34 % per hit; president/citizens go down fast,
  Ziking lasts longest. Used by Tier 50 PvP (remote heroes, presidents, guards, cars). Career NPC enemies still use their
  old HP + the 5 % per-hit cap on heroes — moving them onto BQDamage is the next damage step.
- **Team rules** `bq_teams.gd`: `t50_team` meta on every node up the parent chain; same team never hurts, every other team
  can (hunter↔escort, hunter↔hunter, escort↔escort). Cars stop bullets (own-team car = fire through the window).
- **Remote heroes** `remote_player.gd`: hostile proxies have a hitbox and 100 % life; hits are batched as `phit`
  (hero), `chit` (car), `ghit` (guard) over `t50_send`. State packet now has `hpp`, `veh` (model, pos, rot, seats) and `grd`.
- **Cars** `city_car.gd`: `body_life` %, dents → smoke < 60 % → fire < 25 % → wreck (explosion, riders thrown out with 35 %).
- **Motorcade** `scripts/t50_motorcade.gd`: every player gets their OWN car parked beside them (Ella: black armoured).
  Guards (Ella 3, others 2): ONE rides with you, extras pull up in a **black escort car** that follows; all guards shoot
  rival heroes/guards/cars for real (`shots`), ring the president when he walks.
- **President** `scripts/t50_president.gd`: rigged business_01 person (walk/run/guard/wave), hitbox, safe inside a car.
  Rides in a teammate's car (`hold` event = holder can change), **🚪 BACK DOOR** button: hero walks to the back door,
  opens it, pulls him out; he walks in the MIDDLE of the team (`team_centre`). Late joiners are placed behind the convoy
  lead with "FOLLOW THE CONVOY".
- **Story card** on entering Tier 50 (escort / hunter text, tap or 10 s).
- **Aim**: camera settles behind the hero by default; HOLD FIRE = hero faces the camera; drag on the held FIRE / W1 / W2
  button turns the aim; keeps firing until release or the clip is empty (clip ≈ 3 s of fire, 1.6 s reload) — career + live.
- Tests: `tests/t50_escort_test.gd` (41 checks), `tests/tier50_mission_test.gd` (percent life).
- **60-player load test DONE on the real live server** (`tools/load_test/t50_load_test.gd -- 64 40`; real
  online_session code, stand-in heroes): 64 joined at 5/s → 60 in arena 1 (20 escorts / 40 hunters, no team over 4),
  4 opened arena 2, every phone agrees on every seat (4032 views), 97-98 % of position updates (4/s per mate) arrive,
  seat in ~0.6 s, no server errors. BUG IT FOUND + FIXED: switching arena called `leave_room()`, which wiped the
  Tier 50 seat and lobby presence → spill-over players sat in arena 2 with no seat. Now `_leave_room_channel()`.
  ~7 of 64 switch arena once while the lobby fills (their first view is incomplete) — harmless, but a server-side
  seat (bq-sqwad-live-server) would remove it.
- EP drive-pose / moves-with-car failures in `city_interact_test` FIXED: not a game bug — the hero's Aura entrance
  (props load on a thread, so it can start late) pulled EP out of the car mid-test. The test now skips the entrance
  first, and the passer-by check stands next to a walking citizen. 0 failures, 5 runs in a row.
- NOT done: career NPC damage onto BQDamage (career enemies still use their own HP + the 5 % cap on heroes).

## ▶ NEXT STEP
(21 Dec, chat 75fbf98f) Seat lock DONE. Open next, in order: (a) team voice chat only with a compressed codec / voice
service, off by default; (b) Tier 49 server seat lock — DONE late 21 Dec (needs the Live Server republished to go live); (c) step 10 cleanup of unused docs/assets (only when nothing references them);
(d) 9c-9f; (e) APK/AAB build + Google Play policy check. Older note below.

Goodshina power effects — DONE 21 Dec (BQGoodshinaFX, see top). Next: plan item 5 (one clean store layout) or step 10 (delete unused docs/assets, only when nothing references them). Then 9c-9f. Owner's latest brief says
KEEP the Landly layout — do not do the compact-grid 9a. No GPU in the sandbox: preview with tools/city_builder/preview/.

---
## ▶ STOPPING POINT — 22 Dec 2026 (after TIER 48 GOLD RUSH) — READ THIS FIRST

**Done and pushed: TIER 48 "GOLD RUSH" is built** (plan below is now code). Owner said "forget about that 13" — ignore it.
- `scripts/live_tier48.gd` (`BQTier48`): seating copied from Tier 49 — arenas `T48-n`, 15 teams x 4, unlock key `tier_48`, side `gold`.
- `scripts/tier48_mission.gd` (`BQTier48Mission`): zone = Financial District (215,0,8) r 75 m.
  - 5 armoured trucks (`ella_fleet/armored_suv.glb`, amber flashers) x 4 gold crates = 20. 4 robbers per truck, 8 street robbers, 4 roof snipers (ray from 80 m), VIPER LIEUTENANT boss at the vault (life x3).
  - Police + army: 10 officers wearing `people/police_0x` / `soldier_0x` GLBs (new `model_path` meta in `enemy_prototype._style_visuals`), 4 police SUV roadblocks with red/blue flashers, reinforcements every 30 s.
  - Helicopters: inner class `Heli` (AnimatableBody3D with take_damage, group "enemies") — robber gunship (35 m orbit) + police helicopter (42 m). Fire every 3 s at the hero or the other faction. Respawn 90 s.
  - Side war: 1 s tick, police hurt nearest robber within 35 m and vice-versa; side kills get meta `side_kill` = nobody's points.
  - Gold: truck crates free once that truck's guards (10 m) are down; walk onto a crate = pick up (player meta `carry_speed` 0.7, read in `player.gd`), reach your own getaway van (green beacon at `staging_spot(team)`, r 105 m around the bank) = banked. Die carrying = drop. Messages `g_take/g_drop/g_bank/g_pts` via `t50_send`.
  - Points: bank 100, robber 10, police 5, heli 60, lieutenant 80. Ends at 15 min or all gold banked → rank by points → `BQLadder.apply(48, ...)`. Stats `gold_banked`, `t48_kills_*`.
  - Numbers: `data/live_config.json → tier48` (read with `BQLiveConfig.tier48_value`).
- Wired: `online_session.gd` (`T48_LOBBY realtime:bq-t48-lobby`, `join_tier48`, `is_tier48`, settle, HUD tag "GOLD ◆"), `main.gd` (creates mission when `is_tier48()`), `home_page.gd` (TIER 48 button + "TIER 48 • GOLD RUSH" notice).
- Test `tests/tier48_mission_test.gd`: 31/31 pass. Ladder, Tier 49, Tier 50, T50 escort, Tier 50 assign tests still pass.
- Escaping trucks: when only 1 guard is left and gold is on board, the truck drives for the zone edge at 3 m/s (`truck_escape_speed`), gold + last guard ride along; kill the guard to stop it. One gold glow light per truck; coin chimes on grab/bank (`assets/audio/sfx/coins_0/1.ogg`).
- Map markers: `city_map.gd` now draws any Node3D in group `map_markers` (meta `map_color`, `map_glyph`) on the minimap and full map. Tier 48 marks gold trucks ($), loose gold (◆) and your getaway van (V). Other missions can use the same group.
- Not checked: how it looks/plays on a real phone (no GPU here).

**Also done and pushed: BQ COIN FOR VEHICLES.** 19 items in `data/price_list.json` now have `price_coins` (5 coins = 1 credit): all 13 cars/helicopters/jet/yacht, the 4 guard contracts, `hire_guard_2games`, `hire_convoy_5games`. `BQPriceList.coins(id)`; `BQPriceList.apply` copies `price_coins` onto catalogue items. `BQGameState.buy_store_item(id, "coins")` and `hire_bodyguards(tier, "coins")` pay with BQ Coins. Ella's store shows a gold "◎ N COINS" button next to BUY/HIRE. Test `tests/coin_vehicles_test.gd` 8/8; Ella store, agents store, price list, guard shop, wallet, store layout tests pass.
- Agents too: `hire_agent(id, "coins")` + a gold "HIRE • ◎ N BQ COINS" button in the shared ★ AGENTS page (sniper 2000, bomber 1000 coins). Test `coin_vehicles_test.gd` 9/9, `agents_store_test` passes.

**▶ NEXT STEP (in this order):**
1. Tier 48 polish: let players rent a helicopter inside Tier 48 for BQ Coins (fly gold out faster).
2. Live-server project (separate Lovable project): owner must republish for Tier 48 seat locking (and the Tier 50 fill-order change 9df6114).
3. Tiers 47-45 from `docs/TIERS_45_TO_49_PLAN.md`.

## ▶ STOPPING POINT — 22 Dec 2026 (after commit 4d03d98) — READ THIS FIRST

**Done and pushed (4d03d98, parent e194e71):**
- `scripts/bq_ladder.gd` (class `BQLadder`): promote / stay / relegate for every live tier. Rules live in `data/live_config.json → ladder`.
  - Tier 50: 3 up / 12 stay / 0 down. Tier 49: **4 up / 8 stay / 3 down** (owner said "4 up, 7 stay, 3 down" — with 15 teams that is 14, so places 5-12 stay = 8; tell the owner if he wants a different split). Tier 48 uses the same 4/8/3 for now.
  - Arena not full → at least one team always stays (6 teams in T49: 4 up, 1 stay, 1 down).
  - Promotion credits: **T50 = 10, T49 = 20, T48 = 30 BQ Credits** (owner). Stay / fail pay small credits on purpose (characters must stay hard to afford); BQ Coins and XP grow each tier.
  - XP goes through ProgressionSystem.add_xp — NOT `register_mission_completion` (that also paid xp/5 credits = double pay). Agents are still charged per game (`consume_agent_game`).
  - First match after a promotion is "safe" (can't be relegated straight away).
- Tier 50 + Tier 49 missions call `BQLadder.apply`. Tests passing: `tests/ladder_test.gd`, `tier49_mission_test`, `tier50_mission_test`, `t50_escort_test`, `tier50_assign_test`.

**(NOW BUILT — see above) Tier 48 "GOLD RUSH" (owner brief 22 Dec, do this next):**
Story: global armed robbers have already robbed Landly Central Bank and loaded the gold into armoured trucks. Landly government — police, army, military — are fighting the robbers. All 15 teams (4 players each) fight everyone to take the gold. Police fight teams AND robbers; robbers fight police AND teams. Robbers are many and strong, have snipers on roofs and a gunship helicopter; police also have a helicopter. Players can use helicopters too (Ella can buy them and her men move with her). Kills count toward promotion (owner: "the number of people you kill are those promoting").
Planned build (my design, not yet code):
1. `scripts/live_tier48.gd` — copy `live_tier49.gd` seating (codes `T48-n`, unlock key `tier_48`).
2. `scripts/tier48_mission.gd` — zone centre = Financial District (215,0,8), radius ~75 m ("LANDLY CENTRAL BANK — LOCKDOWN"). 5 armoured trucks (`models/ella_fleet/armored_suv.glb`, scaled/darkened) each with 4 gold crates = 20 crates. 4 robbers per truck + Viper Lieutenant boss at the vault + 4 roof snipers (place with a downward ray from 80 m so they land on roofs). Robber gunship (`vehicles/bq_helicopter.glb`) circles at 35 m and fires bursts (put it in group "enemies", give it take_damage, respawn after 90 s). Police: officers (use bodyguard/police GLBs via a `model_path` meta override in `enemy_prototype.gd`), police SUV roadblocks with flashing lights at zone entries, police helicopter, reinforcements every 30 s. Police-vs-robber side war: a 1 s tick where each side damages the nearest enemy of the other faction (those kills are not credited to players). `BQTeams` treats every "enemies" member as one faction, so do the side war inside the mission, don't rewrite BQTeams.
   Gold: walk up to a crate (truck crates only once its robbers within 10 m are dead) → carry it (slower), take it to your team's getaway van at your staging spot → banked. Die while carrying → it drops. Points: banked crate 100, robber 10, police 5, helicopter 60, lieutenant 80. Online messages: `g_take`, `g_drop`, `g_bank`, `g_pts` (same pattern as Tier 49 `c_hit`). Ends at 15 min or when all gold is banked → rank teams by points → `BQLadder.apply(48, ...)`.
   Toughness: config `tier_health` ~2.6, `tier_damage` ~1.8 in `live_config.json`.
3. Wire it: `online_session.gd` (T48 lobby `realtime:bq-t48-lobby`, `join_tier48`, `is_tier48`, settle), `main.gd` (create mission when `is_tier48()`, next to lines 87-93), `home_page.gd` (~line 540-660: Tier 48 button + notice "TIER 48 • GOLD RUSH").
4. Test `tests/tier48_mission_test.gd`, then push.
5. Unclear owner detail: he said "this Tier 48 there should be 13" — meaning not confirmed (maybe 13 robber squads). Ask him.

**Still open after Tier 48:**
- BQ Coin uses (owner: "make coin very useful, especially vehicles"): `data/price_list.json` vehicles are credit-only. Plan: add a `price_coins` to each vehicle/helicopter (and refills, rentals of police/robber helicopters in Tier 48) and let the store accept either currency. `BQGameState.spend_coins` already exists.
- Server-side seat locking for Tier 48 lives in the SEPARATE live-server Lovable project — don't touch it from here; owner must republish it (the Tier 50 fill-order change 9df6114 also still needs his republish).
- 1,000 concurrent players is unverified (biggest test 64).
- Tiers 47-45 still only planned in `docs/TIERS_45_TO_49_PLAN.md`.

Push helper: `REPO=/root/full GH_CONNECTION=<GitHub API connection> python3 tools/ai/ghpush.py "<message>" <files...>`. Never push `.git_last_push`. `.uid` files are not normally tracked.
