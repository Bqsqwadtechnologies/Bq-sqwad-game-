# BQ SQWAD — Aura, fighting feel and the two currencies (continuation guide)

Owner's meaning of **aura**: presence, not a power. How a hero arrives (car, jet, helicopter, drop),
steps out, readies their weapon, walks, sits, drinks, folds their legs — the "ready for war" feel
(like Call of Duty heroes checking their gun before a drop). Never call it "aura power".

Full scan + 17 suggestions: workspace file "BQ SQWAD aura & game look scan" (bq_aura_scan.md).

## Done (all on `main`, each with a headless test)
| Commit | What | Files | Test |
|---|---|---|---|
| 4844a91 | **BQ COIN (gold)** is a new, separate currency; **BQ CREDITS (blue)**. Big counters on the home page and in game. Every gain splashes 18–48 icons across the whole screen, then they fly into the counter. | scripts/bq_wallet.gd (autoload BQWallet), scripts/bq_wallet_icon.gd, game_state.gd (bq_coins, add_coins/spend_coins, coins_changed, saved), home_page.gd | tests/bq_wallet_test.gd, capture tests/wallet_capture.gd |
| a2d5645 | **Fighting feel**: hit-stop on strong hits, camera shake, slow motion + camera push-in + dark edges on the last enemy of a fight, every boss kill, every ultimate and a dodge right next to an enemy. Online rooms: no time slow (would desync), visuals only. | scripts/combat_feel.gd (autoload BQCombatFeel), one hook in enemy_prototype.take_damage | tests/combat_feel_test.gd |
| 72043a5 | **Hero entrances**: Ziking — black sedan rolls in, he steps out, draws sword, command wave. EP — drops from the sky, lands hard, electric surge. Goodshina — lightning strike, appears in the flash. Star — flies in from the skyline, lands in starlight. Ella — her helicopter arrival (ella_entourage.gd) + title card. Low cinematic camera facing the hero, letterbox bars, name + title card, HUD hidden, tap to skip. Plays on city entry (after the first-visit flyover) and on every hero switch. Standing still ~7 s plays the hero's signature move. | scripts/hero_aura.gd (BQHeroAura, added to Player in main.gd) | tests/hero_aura_test.gd, capture tests/aura_capture.gd |

## Not decided yet (owner said: connect later)
What BQ COIN buys vs what BQ CREDITS buys. Today all stores still spend `credits` and some store
buttons say "COINS" (ep_store.gd etc.) — rename them when the owner decides. Coins are currently
earned from enemy kills (half the credit reward) and mission completion.

## Next, in order
1. Missing presence clips: gun check / reload flourish, cross-leg sit, drinking, leaning, phone call — need
   new animations (Mixamo-style) for all five heroes; then hook into hero_aura.gd SIGNATURE and city benches/cafés.
2. Mission start "drop": hero arrives by helicopter/jet into each mission area (reuse hero_aura stages).
3. Replace red capsule enemies with real character models; give enemies their own arrival (vans, drones).
4. Gameplay look: stronger lighting/shadows, camera wall clipping, decluttered mobile controls.
5. Finishers: short kill-cam camera angle per hero when the last enemy falls (BQCombatFeel.slow_motion_started signal).

## Working rules
Other AIs push to `main` at the same time. Before each push download the files you touch from `main`,
never push a stale whole tree, push each working slice immediately. Push helper: tools/ai/ghpush.py.
Run tests: `godot --headless --path . -s tests/<name>.gd`.

## Presence pass (Ella's chat, Dec 14) — DONE
- `tools/aura/presence_clips.py` adds 15 presence clips to every hero GLB without re-exporting the mesh:
  gun_check, war_ready, neck_crack, drink, phone_call, lean, arms_crossed, power_pose, look_around,
  sit_crossleg, sit, hero_landing, salute, wave, point_command (Ella already had some, only missing ones added).
- `scripts/hero_presence.gd` (on the player as `HeroPresence`): AURA button + pose menu, long-idle poses per hero,
  cross-legged bench sitting (`BenchSeat*` nodes), finisher pose on "last enemy" / "boss down" slow motion.
  Moving ends a pose.
- `scripts/hero_aura.gd`: MISSION DROP — when a new mission starts the helicopter flies in and the hero drops
  ~9 m from the mission area, lands, then does their ready move (`DROP_READY`).
- Test: `tests/hero_presence_test.gd`.
- Known older test failures (not from this pass): ella/ep character tests expect walk at 2 m/s and run at 12 m/s
  (the new speed-based gait picks run/sprint); ziking test expects the sword sheathed at start.
