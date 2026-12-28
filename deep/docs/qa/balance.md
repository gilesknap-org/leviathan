# Combat balance, December 2026

**Since 27 December 2026 Nightmare is what is called Standard here,** the Nightmare measured here is gone, and Standard has easier numbers of its own (`game/core/tuning.gd`).

Bot fights on the `qa/balance` branch, run headless on a small server. This page says what was measured, what was
changed, what the numbers are now, and how far to trust them.

## Verdict

- **Standard is on target in groups.** Against the mixed group of five (two skitters, two hosts, a spitter) the average
  bot wins 50% and the competent bot 80%. No change is proposed.
- **Two single creatures are still free.** A lone skitter costs either bot nothing, and a lone spitter 2 to 5 health. A
  lone host costs 6 to 15. Do not count one skitter or one spitter as an encounter.
- **A lone Stalker is a fair fight and a lone Warden a hard one.** The average bot loses about one in five to the
  Stalker and nearly half to the Warden.
- **Story is kind.** No bot died there, in any mix.
- **Nightmare is brutal, and possible for the competent bot.** Against the five it wins 75% and the average bot 5%. A lone
  Warden there beat the average bot 12 times out of 12 in the grid and 16 out of 24 in a second run.
- **Nearly all deaths can be read, except some to spit.** Four deaths came from a blow outside the bot's view, all of them
  spit: three on Standard against the five (average bot) and one on Nightmare. On Standard each was a single hit for 23 on a
  bot that had already lost over 100 to attackers it could see. The spit is aimed at where the player stands and can be
  heard, so I left it. If players complain, make a spitter out of view wait longer between shots.
- **The Foreman is on target and the Brood Mother is at the kind end of it.** No change is proposed. See Bosses.

## How it was measured

`run.sh balance` plays a bot against a mix in the test arena, at 60 fixed frames a second.

- **Before** is `origin/revamp` at `74a5cdf`. **Now** comes from two versions of `qa/balance`, both with the modelled
  creatures. On Standard, the Stalker and every fight that mixes kinds of creature were measured on staging `e65db94e`,
  after the Stalker's soft spots shrank and hunters learnt to open doors. Everything else, all of Nightmare and Story included, is from `b08a3fd`,
  before those two changes. So the Nightmare and Story rows with a Stalker are probably a little kind.
- The lone Stalker was measured at its final damage, 1.45. The fight with a Stalker and two skitters was measured at 1.5.
- Before and now differ in more than the tuning below: the real creature models brought new hitboxes, and the bot now
  aims at the weak spot on its own side. Do not read the arrows as the effect of one number.
- The bot starts with 100 health, the rivet gun and the usual injectors. Boss fights use the boss loadout.
- "Unseen deaths" counts deaths where the killing blow came from outside the bot's view.

**How much noise there is.** With 20 fights, a win rate of 50% could really be anything from 30% to 70%; with 12 it is
wider still. Read a change of less than about 25 points in one cell as no change. Damage taken is steadier than the win
rate.

## What was changed

| What | Before | Now | Where |
|---|---|---|---|
| Lone Stalker damage, Standard | 1.75 | 1.45 | `core/tuning.gd` |
| Lone Warden damage, Standard | 1.75 | 1.45 | `core/tuning.gd` |
| Spitter, when the player is not looking at it | leads its shot, fires volleys | aims where the player stands, one shot | `enemies/spitter.gd` |
| Spit in flight | silent | audible | `core/sfx.gd` |
| Rivets into a host's chest that count as hits on the parasite on its back | 41% | 0% | `core/weapons/gun.gd` |

"Lone" is how it was tuned; the multiplier applies to every Stalker and Warden, in groups too. Host slam damage also fell
from 29 to 25, on `revamp` itself. The general Standard damage (1.75) stays.

### Choosing the Stalker and Warden numbers

What decides these fights is how many hits it takes to kill from full health, not the damage as such. The Warden has a
cliff at 1.39: above it, a butt and a charge together kill. 40 fights a row, Standard, wins % for average / competent:

| Damage | Stalker, old soft spots | Stalker, now | Warden |
|---|---|---|---|
| 1.5 | 82 / 82 | 65 / 78 | 40 / 75 |
| 1.45 | 90 / 98 | **80 / 95** | **55 / 70** |
| 1.35 | not run | not run | 78 / 85 |

Bold is what is in the game. The aim was that the average bot loses one in four to a Stalker and one in three to a Warden.
Its result against the Warden is harder than that, and was accepted.

On Nightmare I tried 1.6 for both and took it back to 2.0: the number of hits to kill did not change, so neither did
the win rate. 1.45 did help (Stalker 60 / 88, Warden 50 / 71), but made them no harder than on Standard.

## Before and now

Each figure is before → now.

### Standard

| Mix | Bot | Fights | Win % | Damage taken | Seconds | Rivets | Injectors | Unseen deaths |
|---|---|---|---|---|---|---|---|---|
| skitter | average | 12 → 12 | 100 → 100 | 2 → 0 | 3 → 3 | 4 → 4 | 0.0 → 0.0 | 0 → 0 |
| skitter | competent | 12 → 12 | 100 → 100 | 0 → 0 | 2 → 2 | 4 → 5 | 0.0 → 0.0 | 0 → 0 |
| host | average | 12 → 12 | 100 → 100 | 15 → 15 | 4 → 6 | 7 → 10 | 0.0 → 0.0 | 0 → 0 |
| host | competent | 12 → 12 | 100 → 100 | 7 → 6 | 5 → 4 | 11 → 10 | 0.0 → 0.0 | 0 → 0 |
| spitter | average | 12 → 12 | 100 → 100 | 5 → 5 | 3 → 3 | 6 → 6 | 0.0 → 0.0 | 0 → 0 |
| spitter | competent | 12 → 12 | 100 → 100 | 6 → 2 | 4 → 4 | 10 → 10 | 0.0 → 0.0 | 0 → 0 |
| stalker | average | 12 → 40 | 75 → 80 | 93 → 88 | 17 → 19 | 26 → 29 | 0.7 → 0.6 | 0 → 0 |
| stalker | competent | 12 → 40 | 100 → 95 | 28 → 36 | 13 → 14 | 25 → 28 | 0.2 → 0.2 | 0 → 0 |
| warden | average | 12 → 40 | 25 → 55 | 142 → 105 | 32 → 34 | 27 → 31 | 0.8 → 0.7 | 0 → 0 |
| warden | competent | 12 → 40 | 67 → 70 | 113 → 81 | 48 → 35 | 48 → 35 | 0.9 → 0.6 | 0 → 0 |
| skitter ×3 | average | 20 → 20 | 100 → 100 | 9 → 8 | 7 → 7 | 9 → 9 | 0.0 → 0.0 | 0 → 0 |
| skitter ×3 | competent | 20 → 20 | 100 → 100 | 3 → 0 | 6 → 6 | 10 → 10 | 0.0 → 0.0 | 0 → 0 |
| host ×2 | average | 20 → 20 | 80 → 100 | 72 → 47 | 8 → 10 | 13 → 15 | 0.6 → 0.3 | 0 → 0 |
| host ×2 | competent | 20 → 20 | 100 → 100 | 24 → 11 | 7 → 8 | 13 → 15 | 0.1 → 0.1 | 0 → 0 |
| spitter ×2, host | average | 20 → 20 | 100 → 100 | 57 → 48 | 12 → 11 | 19 → 17 | 0.5 → 0.4 | 0 → 0 |
| spitter ×2, host | competent | 20 → 20 | 95 → 100 | 44 → 19 | 11 → 9 | 24 → 18 | 0.3 → 0.1 | 1 → 0 |
| stalker, skitter ×2 | average | 20 → 20 | 65 → 60 | 105 → 105 | 16 → 20 | 22 → 27 | 0.8 → 0.7 | 0 → 0 |
| stalker, skitter ×2 | competent | 20 → 20 | 90 → 80 | 76 → 52 | 15 → 16 | 25 → 29 | 0.8 → 0.2 | 0 → 0 |
| skitter ×3, host ×2 | average | 20 → 20 | 55 → 65 | 112 → 107 | 12 → 16 | 15 → 18 | 0.9 → 0.8 | 0 → 0 |
| skitter ×3, host ×2 | competent | 20 → 20 | 100 → 100 | 49 → 74 | 12 → 14 | 15 → 20 | 0.5 → 0.7 | 0 → 0 |
| skitter ×2, host ×2, spitter | average | 20 → 20 | 55 → 50 | 119 → 121 | 13 → 15 | 14 → 18 | 1.0 → 0.9 | 0 → 3 |
| skitter ×2, host ×2, spitter | competent | 20 → 20 | 90 → 80 | 54 → 75 | 15 → 15 | 26 → 23 | 0.4 → 0.6 | 0 → 0 |

### Nightmare

| Mix | Bot | Fights | Win % | Damage taken | Seconds | Rivets | Injectors | Unseen deaths |
|---|---|---|---|---|---|---|---|---|
| skitter | average | 12 → 12 | 100 → 100 | 0 → 0 | 2 → 3 | 3 → 4 | 0.0 → 0.0 | 0 → 0 |
| skitter | competent | 12 → 12 | 100 → 100 | 0 → 0 | 2 → 2 | 4 → 4 | 0.0 → 0.0 | 0 → 0 |
| host | average | 12 → 12 | 100 → 100 | 29 → 11 | 4 → 6 | 8 → 10 | 0.1 → 0.1 | 0 → 0 |
| host | competent | 12 → 12 | 100 → 100 | 12 → 4 | 4 → 5 | 9 → 11 | 0.0 → 0.0 | 0 → 0 |
| spitter | average | 12 → 12 | 100 → 100 | 13 → 13 | 3 → 3 | 6 → 7 | 0.0 → 0.1 | 0 → 0 |
| spitter | competent | 12 → 12 | 100 → 100 | 8 → 3 | 4 → 4 | 11 → 11 | 0.1 → 0.0 | 0 → 0 |
| stalker | average | 12 → 12 | 50 → 42 | 116 → 147 | 17 → 15 | 25 → 22 | 0.8 → 0.8 | 0 → 0 |
| stalker | competent | 12 → 12 | 83 → 83 | 80 → 106 | 12 → 13 | 23 → 26 | 0.8 → 0.9 | 0 → 0 |
| warden | average | 12 → 12 | 33 → 0 | 127 → 162 | 26 → 23 | 28 → 22 | 0.9 → 1.0 | 0 → 0 |
| warden | competent | 12 → 12 | 8 → 67 | 161 → 81 | 48 → 36 | 39 → 37 | 1.2 → 0.8 | 0 → 0 |
| skitter ×3 | average | 20 → 20 | 100 → 100 | 15 → 15 | 7 → 6 | 9 → 8 | 0.1 → 0.1 | 0 → 0 |
| skitter ×3 | competent | 20 → 20 | 100 → 100 | 10 → 7 | 6 → 6 | 10 → 9 | 0.0 → 0.0 | 0 → 0 |
| host ×2 | average | 20 → 20 | 40 → 60 | 95 → 88 | 6 → 9 | 10 → 14 | 0.3 → 0.5 | 0 → 0 |
| host ×2 | competent | 20 → 20 | 75 → 65 | 45 → 56 | 7 → 7 | 14 → 14 | 0.1 → 0.1 | 0 → 0 |
| spitter ×2, host | average | 20 → 20 | 65 → 75 | 114 → 75 | 10 → 12 | 17 → 18 | 0.8 → 0.6 | 0 → 1 |
| spitter ×2, host | competent | 20 → 20 | 80 → 85 | 88 → 73 | 11 → 11 | 22 → 22 | 0.7 → 0.6 | 1 → 0 |
| stalker, skitter ×2 | average | 20 → 20 | 20 → 25 | 138 → 147 | 12 → 14 | 16 → 19 | 0.9 → 0.9 | 0 → 0 |
| stalker, skitter ×2 | competent | 20 → 20 | 50 → 40 | 127 → 129 | 12 → 13 | 23 → 23 | 1.0 → 0.8 | 0 → 0 |
| skitter ×3, host ×2 | average | 20 → 20 | 15 → 20 | 125 → 140 | 10 → 12 | 12 → 15 | 0.6 → 0.8 | 0 → 0 |
| skitter ×3, host ×2 | competent | 20 → 20 | 55 → 55 | 90 → 102 | 11 → 14 | 15 → 22 | 0.4 → 0.7 | 0 → 0 |
| skitter ×2, host ×2, spitter | average | 20 → 20 | 15 → 5 | 135 → 140 | 9 → 11 | 13 → 14 | 0.8 → 0.8 | 0 → 0 |
| skitter ×2, host ×2, spitter | competent | 20 → 20 | 40 → 75 | 108 → 85 | 12 → 14 | 17 → 22 | 0.7 → 0.7 | 0 → 0 |

### Story

| Mix | Bot | Fights | Win % | Damage taken | Seconds | Rivets | Injectors | Unseen deaths |
|---|---|---|---|---|---|---|---|---|
| skitter | average | 12 → 12 | 100 → 100 | 0 → 0 | 2 → 2 | 2 → 3 | 0.0 → 0.0 | 0 → 0 |
| skitter | competent | 12 → 12 | 100 → 100 | 0 → 0 | 1 → 1 | 3 → 3 | 0.0 → 0.0 | 0 → 0 |
| host | average | 12 → 12 | 100 → 100 | 0 → 2 | 4 → 3 | 8 → 6 | 0.0 → 0.0 | 0 → 0 |
| host | competent | 12 → 12 | 100 → 100 | 0 → 0 | 4 → 3 | 10 → 8 | 0.0 → 0.0 | 0 → 0 |
| spitter | average | 12 → 12 | 100 → 100 | 1 → 1 | 2 → 2 | 4 → 5 | 0.0 → 0.0 | 0 → 0 |
| spitter | competent | 12 → 12 | 100 → 100 | 0 → 0 | 3 → 3 | 7 → 7 | 0.0 → 0.0 | 0 → 0 |
| stalker | average | 12 → 12 | 100 → 100 | 2 → 5 | 12 → 14 | 20 → 20 | 0.0 → 0.0 | 0 → 0 |
| stalker | competent | 12 → 12 | 100 → 100 | 2 → 1 | 8 → 10 | 17 → 20 | 0.0 → 0.0 | 0 → 0 |
| warden | average | 12 → 12 | 100 → 100 | 29 → 24 | 30 → 29 | 28 → 25 | 0.2 → 0.2 | 0 → 0 |
| warden | competent | 12 → 12 | 100 → 100 | 14 → 16 | 41 → 28 | 30 → 27 | 0.0 → 0.0 | 0 → 0 |
| skitter ×3 | average | 12 → 12 | 100 → 100 | 2 → 3 | 5 → 6 | 7 → 8 | 0.0 → 0.0 | 0 → 0 |
| skitter ×3 | competent | 12 → 12 | 100 → 100 | 0 → 1 | 5 → 5 | 9 → 10 | 0.0 → 0.0 | 0 → 0 |
| host ×2 | average | 12 → 12 | 100 → 100 | 2 → 5 | 7 → 6 | 13 → 12 | 0.0 → 0.0 | 0 → 0 |
| host ×2 | competent | 12 → 12 | 100 → 100 | 1 → 0 | 6 → 5 | 12 → 12 | 0.0 → 0.0 | 0 → 0 |
| spitter ×2, host | average | 12 → 12 | 100 → 100 | 4 → 5 | 9 → 9 | 16 → 16 | 0.0 → 0.0 | 0 → 0 |
| spitter ×2, host | competent | 12 → 12 | 100 → 100 | 4 → 1 | 9 → 8 | 16 → 17 | 0.0 → 0.0 | 0 → 0 |
| stalker, skitter ×2 | average | 12 → 12 | 100 → 100 | 7 → 4 | 14 → 15 | 17 → 22 | 0.0 → 0.0 | 0 → 0 |
| stalker, skitter ×2 | competent | 12 → 12 | 100 → 100 | 3 → 2 | 11 → 13 | 21 → 22 | 0.0 → 0.0 | 0 → 0 |
| skitter ×3, host ×2 | average | 12 → 12 | 100 → 100 | 12 → 15 | 11 → 13 | 15 → 15 | 0.0 → 0.0 | 0 → 0 |
| skitter ×3, host ×2 | competent | 12 → 12 | 100 → 100 | 3 → 2 | 10 → 11 | 16 → 20 | 0.0 → 0.0 | 0 → 0 |
| skitter ×2, host ×2, spitter | average | 12 → 12 | 100 → 100 | 19 → 14 | 13 → 15 | 18 → 19 | 0.1 → 0.0 | 0 → 0 |
| skitter ×2, host ×2, spitter | competent | 12 → 12 | 100 → 100 | 2 → 3 | 11 → 11 | 19 → 21 | 0.0 → 0.0 | 0 → 0 |

## Where the damage comes from, and how long things live

Now. Damage per fight by attack; seconds from first hit to death (median). A host that dies can let a skitter out, which
is why skitters turn up in fights that did not start with one.

| Difficulty | Mix | Bot | Damage by attack | Killed by | Seconds to kill |
|---|---|---|---|---|---|
| Standard | skitter | average | none | – | skitter 1.9 |
| Standard | skitter | competent | none | – | skitter 2.2 |
| Standard | host | average | host heavy 7, skitter light 5, skitter leap 2 | – | host 2.9, skitter 0.4 |
| Standard | host | competent | host heavy 4, host light 3 | – | host 2.6, skitter 1.0 |
| Standard | spitter | average | spitter spit 4, pool 1 | – | spitter 1.4 |
| Standard | spitter | competent | spitter spit 2 | – | spitter 2.0 |
| Standard | stalker | average | stalker heavy 78, stalker light 10 | stalker heavy 8 | stalker 18.2 |
| Standard | stalker | competent | stalker heavy 36 | stalker heavy 2 | stalker 12.5 |
| Standard | warden | average | warden heavy 84, warden charge 14, blast 5, warden light 2 | warden heavy 10, warden charge 6, blast 2 | warden 33.6 |
| Standard | warden | competent | warden heavy 47, warden charge 30, warden light 4 | warden charge 6, warden heavy 5, warden light 1 | warden 33.1 |
| Standard | skitter ×3 | average | skitter leap 8 | – | skitter 1.0 |
| Standard | skitter ×3 | competent | none | – | skitter 0.7 |
| Standard | host ×2 | average | host heavy 37, host light 8, skitter leap 1, skitter light 1 | – | host 4.5, skitter 1.4 |
| Standard | host ×2 | competent | host heavy 11 | – | host 3.1, skitter 1.0 |
| Standard | spitter ×2, host | average | host heavy 20, spitter spit 15, host light 8, pool 6 | – | host 3.3, spitter 1.1 |
| Standard | spitter ×2, host | competent | spitter spit 9, pool 5, host heavy 4 | – | host 2.1, skitter 1.4, spitter 1.1 |
| Standard | stalker, skitter ×2 | average | stalker heavy 74, stalker light 21, skitter leap 10 | stalker heavy 6, stalker light 1, skitter leap 1 | skitter 1.3, stalker 21.4 |
| Standard | stalker, skitter ×2 | competent | stalker heavy 33, stalker light 10, skitter leap 6, skitter light 2 | stalker heavy 3, stalker light 1 | skitter 0.3, stalker 16.9 |
| Standard | skitter ×3, host ×2 | average | host heavy 52, host light 35, skitter leap 18, skitter light 2 | host heavy 4, host light 3 | skitter 0.8, host 6.0 |
| Standard | skitter ×3, host ×2 | competent | host heavy 57, host light 9, skitter leap 7, skitter light 1 | – | host 4.6, skitter 1.0 |
| Standard | skitter ×2, host ×2, spitter | average | host heavy 54, host light 30, skitter leap 21, spitter spit 13 | host light 3, host heavy 3, spitter spit 3, skitter leap 1 | skitter 1.2, host 5.4, spitter 2.8 |
| Standard | skitter ×2, host ×2, spitter | competent | host heavy 42, host light 12, spitter spit 11, pool 6 | host light 2, host heavy 1, pool 1 | host 5.4, skitter 1.1, spitter 1.4 |
| Nightmare | skitter | average | none | – | skitter 2.0 |
| Nightmare | skitter | competent | none | – | skitter 1.5 |
| Nightmare | host | average | host heavy 8, host light 3 | – | host 3.6, skitter 0.9 |
| Nightmare | host | competent | host heavy 4 | – | host 2.7, skitter 0.8 |
| Nightmare | spitter | average | spitter spit 11, pool 2 | – | spitter 1.6 |
| Nightmare | spitter | competent | spitter spit 2 | – | spitter 3.5 |
| Nightmare | stalker | average | stalker heavy 130, stalker light 17 | stalker heavy 6, stalker light 1 | stalker 17.7 |
| Nightmare | stalker | competent | stalker heavy 96, stalker light 10 | stalker light 1, stalker heavy 1 | stalker 13.5 |
| Nightmare | warden | average | warden charge 95, warden heavy 62, warden light 4 | warden charge 8, warden heavy 4 |  |
| Nightmare | warden | competent | warden heavy 45, warden charge 32, warden light 4 | warden heavy 3, warden charge 1 | warden 32.4 |
| Nightmare | skitter ×3 | average | skitter leap 14, skitter light 1 | – | skitter 0.8 |
| Nightmare | skitter ×3 | competent | skitter leap 6, skitter light 1 | – | skitter 1.0 |
| Nightmare | host ×2 | average | host heavy 62, host light 23, skitter light 2 | host heavy 7, host light 1 | host 3.3, skitter 0.7 |
| Nightmare | host ×2 | competent | host heavy 52, skitter leap 3 | host heavy 7 | host 2.8, skitter 0.5 |
| Nightmare | spitter ×2, host | average | spitter spit 27, host heavy 25, host light 14, pool 8 | spitter spit 3, host light 2 | host 3.9, spitter 1.4, skitter 3.6 |
| Nightmare | spitter ×2, host | competent | host heavy 27, spitter spit 26, pool 15, host light 4 | host heavy 3 | host 3.4, spitter 2.1, skitter 1.1 |
| Nightmare | stalker, skitter ×2 | average | stalker heavy 105, stalker light 30, skitter leap 10, skitter light 2 | stalker heavy 10, stalker light 4, skitter leap 1 | skitter 0.9, stalker 18.0 |
| Nightmare | stalker, skitter ×2 | competent | stalker heavy 88, stalker light 20, skitter leap 19, skitter light 2 | stalker heavy 9, stalker light 2, skitter leap 1 | skitter 1.3, stalker 16.4 |
| Nightmare | skitter ×3, host ×2 | average | host heavy 68, host light 38, skitter leap 32, skitter light 3 | host heavy 8, host light 6, skitter leap 2 | host 5.4, skitter 0.8 |
| Nightmare | skitter ×3, host ×2 | competent | host heavy 52, skitter leap 32, host light 14, skitter light 3 | host heavy 5, skitter leap 3, host light 1 | host 3.8, skitter 1.3 |
| Nightmare | skitter ×2, host ×2, spitter | average | host heavy 70, host light 29, skitter leap 21, spitter spit 14 | host heavy 12, host light 4, spitter spit 2, skitter leap 1 | skitter 1.2, host 9.0, spitter 2.6 |
| Nightmare | skitter ×2, host ×2, spitter | competent | host heavy 40, host light 14, spitter spit 14, skitter leap 10 | host heavy 3, skitter leap 1, host light 1 | host 4.8, skitter 0.8, spitter 1.0 |
| Story | skitter | average | none | – | skitter 0.6 |
| Story | skitter | competent | none | – | skitter 0.5 |
| Story | host | average | host heavy 2 | – | host 1.9, skitter 0.4 |
| Story | host | competent | none | – | host 1.3, skitter 0.2 |
| Story | spitter | average | spitter light 1 | – | spitter 0.8 |
| Story | spitter | competent | none | – | spitter 0.7 |
| Story | stalker | average | stalker heavy 5 | – | stalker 13.5 |
| Story | stalker | competent | stalker light 1 | – | stalker 10.2 |
| Story | warden | average | warden heavy 17, warden charge 5, warden light 1 | – | warden 20.5 |
| Story | warden | competent | warden heavy 11, warden charge 3, warden light 1 | – | warden 19.6 |
| Story | skitter ×3 | average | skitter leap 3 | – | skitter 0.4 |
| Story | skitter ×3 | competent | skitter leap 1 | – | skitter 0.3 |
| Story | host ×2 | average | host heavy 5 | – | host 1.9, skitter 0.0 |
| Story | host ×2 | competent | none | – | host 1.5 |
| Story | spitter ×2, host | average | host heavy 2, host light 1, spitter light 1, spitter spit 1 | – | host 1.7, spitter 1.1, skitter 0.3 |
| Story | spitter ×2, host | competent | pool 1, spitter spit 1 | – | host 1.0, spitter 0.5, skitter 0.2 |
| Story | stalker, skitter ×2 | average | stalker heavy 2, skitter leap 1, stalker light 1 | – | skitter 0.4, stalker 13.5 |
| Story | stalker, skitter ×2 | competent | stalker heavy 2, stalker light 1 | – | skitter 0.2, stalker 12.0 |
| Story | skitter ×3, host ×2 | average | host heavy 8, blast 4, skitter leap 1, host light 1 | – | host 1.9, skitter 0.4 |
| Story | skitter ×3, host ×2 | competent | host heavy 1, skitter leap 1 | – | host 1.9, skitter 0.2 |
| Story | skitter ×2, host ×2, spitter | average | host heavy 7, host light 2, spitter spit 2, skitter leap 1 | – | host 4.5, skitter 0.6, spitter 0.4 |
| Story | skitter ×2, host ×2, spitter | competent | host heavy 1, skitter leap 1, spitter spit 1 | – | host 2.2, skitter 0.3, spitter 0.7 |

## Bosses

Standard, 40 fights a row, boss loadout, the same 40 seeds throughout. Targets: average 40 to 60%, competent 70 to 90%.
Brackets are 95% intervals. Time is the median win.

| Boss | Bot | Wins | Seconds | Damage taken | Injectors | Time standing open | What kills |
|---|---|---|---|---|---|---|---|
| Foreman | average | 52% (37–67) | 56 | 160 | 1.9 | 41% | charge 8, skitter leap 4, swipe 3, thrown slag 3 |
| Foreman | competent | 80% (65–90) | 52 | 114 | 1.5 | 41% | charge 4, swipe 2 |
| Brood Mother | average | 50% (35–65) | 86 | 195 | 2.6 | 15% | pool 8, spit 3, slam 3, skitter leap 3 |
| Brood Mother | competent | 92% (80–97) | 90 | 118 | 1.8 | 16% | pool 3 |

**Proposal: change nothing.** The competent bot's 92% against the Brood Mother is two points over the target and well
inside the noise. If play testers find her easy, add to her neck strike rather than her acid, which already does most of
the damage. If they find the Foreman too hard, lower his charge (33) first.

Earlier runs of the same day, on older versions of the bosses:

| Version | Foreman average / competent | Brood average / competent |
|---|---|---|
| Before the boss damage cut on `revamp` | 45 / 68 | 38 / 60 |
| After it, with stand-in models (`237e293`) | 38 / 72 | 42 / 70 |
| The same, with a bot that dodges bosses from 12 m, not 7.5 m | 62 / 68 | 58 / 70 |
| Now, real models and the reworked Brood Mother | 52 / 80 | 50 / 92 |

**Do not judge a boss on fewer than 40 fights.** Blocks of 10 fights with nothing changed between them won anything from
3 to 10.

## How far to trust the bot

Where it is **better** than a person:

- It hears moving enemies in every direction at once: within 5 m for the average bot, nearly 8 m for the competent one.
- It keeps its distance perfectly and is never cornered.
- It knows every tell from the first fight. A person learns them by dying.

Where it is **worse** than a person:

- It never uses barrels, pickups, doors or high ground, and does not lure a Warden into a wall.
- It heals when below 45 health, whatever it is fighting. A person learns to heal when the next hit would kill.
- The competent bot dashes too early on long tells that track it, and a person learns to wait.
- It does not dodge anything that starts more than 7.5 m away.

Where the **two skills are not different enough**:

- The competent bot has a steadier hand but does not hit more often. It wins by moving and dodging better. A teenager who
  is good at shooters aims better too.
- Against bosses both skills pick the same targets and keep the same distance.

And the **arena** is open, flat and brightly lit. Real rooms are dark, tight and full of corners, so expect skitters and
stalkers to be harder in the levels, and spitters easier where there is cover.

## Not measured

- Gamepad play, co-op, and fights with weapons beyond the rivet gun (bosses apart).
- Fights in the real rooms.
- The Foreman and the Brood Mother on Story and Nightmare.
- Haldie, the boss of the Heights.

## Repeating it

```
deep/tools/run.sh balance runs=20 difficulty=1 mix='skitter*2,host*2,spitter' from=100 out=/tmp/five.json
deep/tools/run.sh balance runs=40 difficulty=1 mix=foreman kit=boss from=300
```
