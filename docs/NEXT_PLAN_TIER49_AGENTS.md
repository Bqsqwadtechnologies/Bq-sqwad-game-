# NEXT PLAN — agents, unlimited bodyguards, Tier 49, capacity (21 Dec 2026)
Owner brief: `docs/source_prompts/owner_brief_2026-12-21_tier49_agents_capacity.txt`. Chat b3af5288. Tick items as they land on `main`.

## Findings (checked on main 710c369)
- Agent contracts (`hire_agent_sniper`, `hire_agent_bomber`, `hire_convoy_5games`, `hire_guard_perm`, `hire_guard_2games`)
  have prices and saved counters (`BQGameState.hired_agents`, `permanent_guards`), but NOTHING spawns them, no store
  button calls `hire_agent()`, and `consume_agent_game()` is never called when a game ends. Permanent guards capped at 4.
- Ella's guards: biggest contract 6; buying again kept the bigger squad (`maxi`), so you could not stack guards.
- City is about 600 x 560 m (core +-270 m, airport east at x 334). Fine for 60 players in Tier 50, but dense.
- Arenas: 60 per arena (15 x 4), new arena opens automatically (64-client load test on the live server passed).
  For 1,000+ concurrent: (a) seats should be decided by bq-sqwad-live-server, not by phones agreeing over presence;
  (b) check the Realtime concurrent-connection quota of the Cloud plan (each phone = 1 socket).

## Build order (push + test after each)
1. [x] (pushed) Unlimited bodyguards: every purchase ADDS guards (no cap), permanent + 2-game guards count too. Phone budget:
       up to 8 on screen in career, 3 in live; the rest are RESERVES that step in when a guard goes down.
2. [x] (pushed; bought from Pause > ★ HIRE AGENTS) Agents real: Sniper agent (rooftop, sniper rifle, tracer, long range), Bomber agent (proximity mines on the
       path), Convoy (black cars + AK guards), sold in Ella's GUARDS shop + every hero; contracts tick after each game.
3. [x] (pushed: seats + fort + Commander/SP + shared life + rewards/promotion; LIVE menu button added) Tier 49 "Take Down the Commander": only Tier 50 promoted teams; 60 per arena, endless arenas; the rogue
       Commander + his SP (special protection unit) hold the harbour fort; teams race to break in, rivals fight each
       other; story card, rewards, promotion to Tier 48. Live-config numbers so the live server page can change them.
4. [x] (pushed) Tier 49 map: KADE MILITARY BASE south of the city (scripts/tier49_district.gd), MegaKit HQ/barracks, 64,200 m2 extra room.
5. [x] Stores: one clean layout for all hero stores (DONE: `scripts/bq_store_kit.gd`, test `tests/store_layout_test.gd`), [x] an AGENTS tab in every store + 3D item preview (pushed: `scripts/bq_agents_store.gd`, test `tests/agents_store_test.gd`).
6. [ ] Server-side seating in bq-sqwad-live-server for 1,000+ players.
7. [ ] Team voice. [x] Shared online cars (pushed: `scripts/bq_shared_ride.gd`, test `tests/shared_ride_test.gd`). [x] Goodshina power FX (pushed: `scripts/goodshina_fx.gd`, test `tests/goodshina_fx_test.gd`).
