# EP STORE and EP's kit

EP's own store and the gear he uses in Landly City. Prices, pack sizes and rental lengths are all in
`scripts/ep_catalog.gd`, so they can be changed in one place.

## Where it is
- **EP STORE** button: top right, under the minimap (only while EP is the hero).
- **? HOW TO** button under it: lists every EP button and what it does. The first time each button is
  pressed, a short line explains it too.
- Blade / ammo counter: top centre. When it reaches 0 a **REFILL** button appears next to it
  (30 blades, or one ammo pack for the gun in hand). Short of coins, it opens the COINS tab.

## Tabs
| Tab | What you get |
| --- | --- |
| BLADES | Packs of 10, 20, 30, 100, 1,000 and 1,000,000 electric blades; BLADE PASS subscriptions (10 min, 1 hour, 24 hours of unlimited blades) |
| POWERS | Super Speed (free, hold SPEED), Blade Storm (PWR), Electric Surge (SURGE), Rapid Strike (ATTACK), Speed Overdrive, Storm Aura |
| WEAPONS | Volt Pistol, Twin Arc SMGs (one in each hand), Thunder Scatter (7-pellet spread), Rail Lance (pierces a line), Storm Minigun, Shock Launcher (grenade), Chain Lightning Rifle. Each gun comes with rounds; buy more rounds from the same card |
| DRONES | Drone Gun and Drone Blade, rented for 1, 5 or 15 minutes of play. They follow EP and attack on their own |
| LIFE | Health Refill, Revive (offered on the defeat screen), Toughness +25 max health (up to 4) |
| COINS | Coin packs. **TEST MODE:** coins are added free until real payments are connected |

Every item has a live 3D preview of EP using it (gun in his hand firing, blades flying, aura, drone, speed trail).
Locked items say LOCKED until bought. Anything bought works at once.

## In play
- **WEAPON** cycles Fists > Electric Blades > each gun owned. **FIRE** reads THROW / SHOOT / PUNCH.
- Electric blade: a three-pronged spinning blade with glowing edges. It homes in on the enemy ahead,
  hits for electric damage, stuns briefly and bursts into lightning. Tap as fast as you like (one blade per tap).
- Out of blades or rounds: EP fights with his fists and the REFILL button shows.
- Super speed: hold SPEED. EP leaves glowing after-images and lightning streaks; with Speed Overdrive he
  runs at 3.2x and shocks enemies he passes.
- Defeated (any hero): REVIVE HERE for 60 coins within 6 seconds, otherwise respawn at base.

## Files
- `scripts/ep_catalog.gd` — items and prices
- `scripts/ep_store.gd` — the store screen and 3D previews
- `scripts/ep_kit.gd` — EP's weapons, powers, drones, aura, HUD, refill and revive (node `EPKit` in `scenes/player.tscn`)
- `scripts/ep_blade_projectile.gd` — the thrown blade
- `scripts/ep_gear_models.gd` — 3D models of the blade, guns and drones
- `scripts/game_state.gd` — EP's inventory, purchases, saving
- `tests/ep_store_test.gd` — 66 checks covering every tab and item in play

## Not done yet
- Real-money coin packs (needs Google Play Billing) and rewarded ads.
- Character purchase prices.
