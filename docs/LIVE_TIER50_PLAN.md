# BQ SQWAD LIVE — Tier 50 "Protect the President" (owner plan, 21 Dec 2026)

Owner: Isaac Oshiomole. Word-for-word brief: `docs/source_prompts/owner_brief_2026-12-21_live_tier50.txt`.
This file is the plan. Build only after it is pushed (done). Tick items as they land on `main`.

## 1. Which repo does what (owner rule)
| Repo | Role | Published? | EP dashboard? |
|---|---|---|---|
| `squad-quest` | Public BQ Sqwad website. Shows the **player leaderboard only**. | **Yes — owner publishes it; the moment it is published everything is live.** | **No** |
| `bq-sqwad-live-server` | Realtime server the game streams through: rooms, sqwads, live tier arenas (Tier 50 down to Tier 1). Its page is only a status page. | Not needed — the Cloud realtime works without publishing. | **No** |
| `bq-sqwad-cloud-chronicles` | Game database: leaderboard records, career saves, secure RPCs. | Not published. | **Yes — the EP dashboard lives here** (works in preview, never public). |
| `Bq-sqwad-game-` | The Godot game. Connects to the live server + Chronicles. | Store build | — |

Work rule: no Lovable project agent is used. Everything is pushed straight to GitHub `main` with the GitHub connector, small verified commits.

## 2. Website leaderboard (squad-quest)
- Shows **players only**: who is at the top by **XP**, **level / rank title**, **BQ coins** and **credits (richest player)**, plus missions, enemies defeated, damage.
- "Richest player" spot at the top (most BQ coins; most credits once credits are sent by the game).
- **Do not list the commando tiers** (Amateur… Supreme Commando) anywhere on the site: no tier table, no tier filter, no tier counters. A player may show their own rank title next to their name.
- Live: refreshes on its own, players-online count from the live server.
- No fake rows.

## 3. LIVE game rules (all tiers)
- PLAY LIVE starts at **Tier 50**. Every tier is its **own mission** (not a copy of another tier). Tier 49, 48 … get their own missions later.
- Everything in the normal game is in the live game (heroes, powers, cars, weapons, city). The only difference: you see and fight real players.
- You play your **chosen character**; it is already selected when you enter.
- **The server decides your side and team. The player does not choose.**
- No text chat. **Team voice only**: you hear your own team members, nobody else.

## 4. Tier 50 mission — "Protect the President"
### Story (the "MV" shown when you enter Tier 50)
Landly City is in lockdown. Five presidents must reach the airport alive to fly out. Each protector squad is
given one president to guard. Ten hunter squads have been paid to stop them, and they wait around the airport.
Hunters race each other for the kill; protector squads don't trust each other either. Get your president to the
plane — or start again.

### Arena (one "side" / room of Tier 50)
- **15 teams × 4 players = 60 players** per arena: **5 protector teams** (one president each) + **10 hunter teams**.
- Server fills arenas automatically. When an arena is full, a **new arena opens automatically — forever**, as long as players keep joining Tier 50.
- Teams never spawn on top of each other (spawn points spread across the city, far from the airport for protectors; hunters near the airport).
- First player in with no team → a team is created for them, their president is given (protectors). Then "**A team member has just joined you**" when others join. Empty seats are held for real players.
- (Numbers are live-config values so EP can change them: `teams_per_arena`, `protector_teams`, `players_per_team`.)

### Sides
- **Protectors**: escort your president to **your designated airport gate** (far across the city). You may enter cars, carry the president in your car, fight off anyone. Other protector teams are enemies too — they can kill your president, and you score for stopping them.
- **Hunters**: marked with a **red dot over the head** for everyone. They hunt presidents. Hunters can kill other hunters (to get the kill first). They gather around the airport.
- **Everyone can hurt everyone except their own team.**
- Alerts: hunters are told when a president's convoy is coming; protectors are told when hunters are near.

### Team leader & president
- The team leader gives orders ("Let's go with the president", "Into the car"); the president follows the leader's orders (like Ella and her bodyguards: she gives orders, they do it).
- President can be walked to a car, put in the car, driven.
- Cars can be attacked: shot, bombed, **time bombs** planted on them.

### Win / lose
- Team + president reach the airport gate → walk straight to the airplane → start the engine → fly out with the whole team inside → protector team wins (XP, coins, points). Ella: own separate jet with her bodyguards.
- President dies → that protector team **fails and starts Tier 50 again from the beginning**.
- Hunter team that kills a president scores; killing rival hunters / protectors scores too.

## 5. Build order (push + test after each)
1. [x] This plan + owner brief pushed (game repo, live server roadmap).
1b. [x] Game: remove every AURA button (`4d3315e`); aura lives only in each character's intro.
2. [x] squad-quest: leaderboard players-only (`c208918`; XP = 500 per level until real XP is stored; richest = BQ Coin until credits are stored) (XP, rank title, richest BQ coins / credits); remove all commando tier lists.
3. [ ] bq-sqwad-live-server: Tier 50 arena allocator (pure, tested): side/team assignment, 15 teams × 4, auto new arena; status page shows live arenas. No EP dashboard.
4. [ ] bq-sqwad-cloud-chronicles: EP dashboard (live arenas, players, leaderboard) — not public.
5. [x] Game: `scripts/live_tier50.gd` (seating, `249fba2`) + `scripts/tier50_mission.gd` (mission) + online session Tier 50 lobby/arena rooms; tested headless and LIVE with 4 game copies on the real server — — same allocator rules, join "bq-t50" lobby, get side/team/president, red dot over hunters, president NPC that follows the leader, airport goal + alerts, fail/restart, scoring. Test headless.
6. [x] Game: president rides in your car, time bomb (8 s) on the president's car. [ ] Car body damage from hunters' guns.
7. [~] Briefing + "teammate joined" notices done. [ ] Full-screen story card (MV) on entry + "team member joined" notices.
8. [ ] Team-only voice (research: Realtime message limits vs. WebRTC; Godot has no built-in Opus).
9. [ ] Credits sent with records so "richest by credits" works (needs one Chronicles database update applied in that project's Cloud).

## 6. Owner decisions (21 Dec 2026, 00:49 UTC)
- **15 teams per arena** (5 protector + 10 hunter, 4 players each = 60). Confirmed.
- **One airport with five gates** (one gate per protector team). Confirmed.
- **Airport ending:** the moment you and your team reach the airport you **walk straight to the airplane**, **start the engine** and **fly out with all your team inside** (and the president). Mission complete only when the plane takes off with the team aboard.
- **Ella:** if the player is Ella she flies on **her own separate jet** with her bodyguards.
- **No AURA buttons in the game.** Aura is not a button. Each character has **their own intro**, and that intro carries their aura (how they arrive). Remove every aura button found in the game.

## 7. How Tier 50 works in the game now (built 21 Dec 2026)
- Home → PLAY LIVE → **★ TIER 50 — PROTECT THE PRESIDENT**. The phone joins the `bq-t50-lobby` presence channel,
  works out its seat with `BQTier50.settle()` (same answer on every phone; a seat you hold is never taken; a
  clash moves the later joiner), then enters room `bq-room:T50-<n>` (no 4-seat limit there). Heroes send 4 updates/s.
- Teams 1–5 escort (gate = team number), 6–15 hunt with a RED DOT. Names: teammates green, rival escorts blue, hunters red.
- Escort: president follows you, rides in your car; at your gate the jet waits on the taxiway; walk to the door = aboard;
  START ENGINE unlocks when every teammate online is aboard (or after 25 s); 12 s take-off = **+1500 XP**. Ella gets ELLA ONE.
- Hunters: shots (12) and powers (35) hit any other team's president in front of you within 35 m; PLANT BOMB next to a
  president's car (8 s fuse, 220 damage). Takedown = **+600 XP**. President 300 HP; down = team restarts from the beginning.
- Alerts: escorts hear "N HUNTERS CLOSING IN"; hunters hear "ESCORT TEAM N IS X m FROM THE AIRPORT".
- Tests: `tests/tier50_assign_test.gd`, `tests/tier50_mission_test.gd`, live: run `tests/tier50_live_check.gd` in 2+ copies.
- Not yet: player-vs-player damage between heroes (no PvP damage exists in the game yet), team-only voice, story card.
