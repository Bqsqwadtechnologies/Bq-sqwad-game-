# Live tiers 49 → 45 — plan (owner brief 22 Dec 2026, chat b3af5288)
Status: PLAN, waiting for the owner's OK on the rules (section 2) before coding. Tier 50 and Tier 49 are built.

## 1. Tier 49 "TAKE DOWN THE COMMANDER" (built — how it plays)
- WHO: only players promoted from Tier 50 (`tier_49` unlocked). 60 per arena = 15 teams x 4, all on the attack
  (no escort / hunter sides). Arena full -> next arena (T49-1, T49-2 …) forever. Seats use the same fill rule.
  Every match you get a NEW seat: leave and rejoin (today, tomorrow) = maybe another team.
- STORY: General Kade, THE COMMANDER, Landly's army chief, turned rogue and took over the KADE MILITARY BASE
  south of the city (`scripts/tier49_district.gd`). He holds it with his SP — Special Protection unit: rifle
  soldiers on the ground, snipers on the 6 guard towers. Fallen SP are replaced after 45 s.
- FLOW: teams start at staging spots outside the base gate -> fight in past the towers, barracks, hangar ->
  the Commander at the parade ground / HQ. All 15 teams want the same kill, so rival teams shoot each other too.
  His life is SHARED by the whole arena (every phone sends the damage it deals).
- RESULT today: team that lands the final blow = 1st; 2nd, 3rd … by damage dealt to him. Top 3 -> Tier 48.
- MISSING (this plan adds it): "stay" and "relegate", a time limit result, the Commander escape phase.

## 2. Ladder rule for EVERY tier 49 -> 2 (proposal; numbers live-editable)
After each match the 15 teams are ranked by that tier's mission points:
| Place | Result |
|---|---|
| 1-3 | PROMOTED to the tier above (49 -> 48 …) + big reward |
| 4-12 | STAY in this tier + small reward |
| 13-15, or a team that quit / scored 0 | RELEGATED to the tier below (49 -> 50) |
- Team result = result for all its members. A player who leaves mid-match counts as relegated.
- Tier 50 is the bottom: no relegation there (its top 3 promote, as today).
- Suggested safety: your FIRST match after a promotion can't relegate you.
- Time limit (Tier 49: 15 min): if nobody finishes the objective, nobody is promoted; bottom 3 still relegate.
- Saved on the profile as `live_tier` (and synced to cloud saves) — the home LIVE button simply says
  "PLAY TIER 48" etc. for your current tier.

## 3. New tiers (story + mission) — all in Landly City, 15 teams x 4
### Tier 48 "THE GOLD RUN" (convoy intercept)
The Black Viper crew robbed Landly Central Bank. 5 armoured trucks drive the gold out of the city by different
roads. Teams chase in cars/helicopters, stop a truck, take its gold crates and carry them to Landly Police HQ.
A crate carrier walks slower and can be shot by rival teams, who then steal the crate. POINTS = crates delivered.
### Tier 47 "CASINO HOSTAGES" (rescue)
Gunmen hold 20 hostages on the floors of the casino tower. Teams fight up the stairs/lift floor by floor, free a
hostage (hold FREE), escort them to the ambulance outside. Hostage hit by anyone = minus points for the team
that shot. POINTS = hostages saved.
### Tier 46 "AIRPORT LOCKDOWN" (bombs + hijack)
Terrorists took Landly Airport: a bomb at each of the 5 gates and a hijacked jet on the runway. Defuse bombs
(hold DEFUSE 8 s, rivals can interrupt), then storm the jet before it takes off. POINTS = bombs defused + the
team that clears the cockpit gets a big bonus.
### Tier 45 "KING OF LANDLY" (territory)
5 capture zones across the city (harbour, casino square, hospital, stadium/park, tower roof). Stand in a zone
with no rival inside to own it; owned zones give points every second. Last 2 minutes: the tallest tower's roof
is worth double — reach it by stairs, lift or helicopter. POINTS = zone points.
Each reuses what the game already has: cars, helicopter, interiors/stairs, shared damage table, seat lock,
quick chat, agents/bodyguards.

## 4. "A new tier goes live by itself" — no more prompts to the Live Server project
1. ONE file is the source of truth: `data/live_tiers.json` in this repo — per tier: number, name, story text,
   teams, team size, sides + FILL ORDER, promote / stay / relegate counts, time limit, rewards, mission type,
   map spot.
2. GAME: one generic seating script (`BQLiveTier`, replaces live_tier50/49 copies) and a ladder script read it.
   Missions are picked by "mission type" (boss_raid, convoy, rescue, defuse, territory). The game downloads the
   file from GitHub (raw, public) every 5 min, so numbers, rewards, names change with NO app update.
   A brand-new mission TYPE is game code, so it needs a normal app update — that can't be avoided.
3. LIVE SERVER: one LAST change (generic `tier` 1-50; arena stored as (50-tier) x 100000 + n, so today's T50 and
   T49 rows stay valid; seat layout read from the same live_tiers.json on GitHub, cached 5 min). After this
   one republish, adding a tier = edit live_tiers.json + push. The server picks it up within 5 min.

## 5. Build order (push each step)
a. live_tiers.json + BQLiveTier generic seating (T50/T49 produce the same seats as now) + tests.
b. Ladder: promote / stay / relegate + `live_tier` on profile + home button + tests. Tier 49 escape phase.
c. Live server generic tier (repo bq-sqwad-live-server) -> owner republishes once.
d. Tier 48 mission, e. Tier 47, f. Tier 46, g. Tier 45 — each with its test, pushed one by one.
