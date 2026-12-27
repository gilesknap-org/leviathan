# The pump hall, 27 December 2026

Bot fights on `a3ad8868` (merge/twelfth). 20 fights a row, the same seeds in every row. No game file was changed: the trial numbers are put
into `tuning.gd` in memory by `tests/balance_pump.gd`.

```
run.sh headless --fixed-fps 60 --script res://tests/balance_pump.gd -- name=trial skill=average,wild health=80 tune=<numbers> out=/abs/rows.jsonl
python3 table.py rows.jsonl
```

- today: Standard as it is.
- trial: `enemy_damage:1.1,windup:1.1,cooldown:1.1,reaction:0.45,melee_tokens:2,ranged_tokens:1,attack_gap:0.5,lead:0.6,flank:0.5,injector_heal:60,ammo_pickup:1.35,clean_kill_ammo:4,grace_health:20,stalker.enemy_damage:1.0,warden.enemy_damage:1.0`
- mid1.4: the same with `enemy_damage:1.4`.
- "+boxes": the hall's two rivet boxes and its injector doubled.
- "-again": after a death. today from 50 health, the others from 75; all with 12+28 rivets and 1 injector.
- "today-short": 80 health, 12+10 rivets, no injector.

Bots: average and competent are those of `tests/bot.gd`; wild is the average one firing when only roughly on target, and misses about half.
The hall's bots also fetch boxes and dropped rivets when short. The fight starts at the head of the stairs, where the scene leaves the player.

```
set            bot          n  win%  lost  left shots  miss miss%  inj  secs  dry%  most | lost in wave | dry in wave | at once 0/1/2/3+ % | boxes
today          average     20    45   155    54    47    12    26  1.6    42     0   2.2 | {3: 1, 4: 10} | {} | 62/29/8/0 | {'InjectorPump': 0.75, 'RivetsPump2': 0.5}
today          competent   20    80   115    54    55    16    29  1.2    43    20   2.1 | {4: 4} | {3: 1, 4: 3} | 62/30/8/0 | {'InjectorPump': 0.55, 'RivetsPump2': 0.4, 'RivetsPump1': 0.2}
trial          average     20   100   126    70    57    14    25  1.6    48     5   2.4 | {} | {4: 1} | 56/35/8/0 | {'InjectorPump': 0.8, 'RivetsPump2': 0.7, 'RivetsPump1': 0.05}
trial          competent   20   100    69    70    59    17    30  0.7    45    10   2.2 | {} | {4: 2} | 62/31/7/0 | {'RivetsPump2': 0.4, 'InjectorPump': 0.15, 'RivetsPump1': 0.1}
trial+boxes    average     20    95   124    60    57    15    26  1.4    50     0   2.4 | {4: 1} | {} | 58/33/8/1 | {'RivetsPump2': 0.55, 'InjectorPump': 0.45, 'RivetsPump1': 0.05}
trial+boxes    competent   20   100    78    73    58    16    28  0.8    44     0   2.1 | {} | {} | 61/32/7/0 | {'RivetsPump2': 0.45, 'InjectorPump': 0.25}
today          wild        20    10   181    45    59    30    51  1.6    47    10   2.5 | {3: 1, 4: 17} | {4: 2} | 62/30/7/0 | {'InjectorPump': 0.6, 'RivetsPump2': 0.65, 'RivetsPump1': 0.5}
trial          wild        20    70   174    61    75    37    49  1.9    54    35   2.4 | {4: 6} | {4: 7} | 54/36/10/0 | {'RivetsPump1': 0.35, 'InjectorPump': 0.95, 'RivetsPump2': 0.9}
mid1.4         wild        20    70   162    55    70    34    48  1.7    55    25   2.4 | {4: 6} | {2: 1, 3: 1, 4: 4} | 58/33/8/0 | {'RivetsPump2': 0.8, 'InjectorPump': 0.8, 'RivetsPump1': 0.4}
mid1.4         average     20    80   133    63    53    13    25  1.4    47     0   2.0 | {4: 4} | {} | 61/32/7/0 | {'InjectorPump': 0.65, 'RivetsPump2': 0.55, 'RivetsPump1': 0.1}
mid1.4         competent   20   100    69    77    59    19    31  0.8    45     5   2.1 | {} | {4: 1} | 63/30/6/0 | {'RivetsPump1': 0.2, 'InjectorPump': 0.4, 'RivetsPump2': 0.6}
mid1.4+boxes   wild        20    85   190    60    75    35    47  2.4    55    10   2.5 | {4: 3} | {4: 2} | 53/35/11/1 | {'RivetsPump2': 0.8, 'InjectorPump': 0.85, 'RivetsPump1': 0.2}
today-again    average     20    30   141    35    42    12    28  1.9    38     0   2.1 | {2: 2, 3: 3, 4: 9} | {} | 62/31/7/0 | {'InjectorPump': 0.95, 'RivetsPump2': 0.45, 'RivetsPump1': 0.1}
today-again    competent   20    60    97    42    48    12    25  1.6    41     0   2.2 | {4: 8} | {} | 64/28/8/0 | {'InjectorPump': 0.8, 'RivetsPump2': 0.7, 'RivetsPump1': 0.05}
today-short    average     20    30   123    25    42    12    28  0.9    41     0   2.1 | {3: 5, 4: 9} | {} | 63/30/7/0 | {'RivetsPump1': 1.0, 'InjectorPump': 0.9, 'RivetsPump2': 0.5}
today-short    competent   20    55    89    49    50    14    28  0.7    43     5   2.2 | {4: 9} | {4: 1} | 69/26/5/0 | {'RivetsPump1': 1.0, 'InjectorPump': 0.8, 'RivetsPump2': 0.65}
mid-again      average     20    35   155    63    48    13    27  1.6    43     0   2.3 | {4: 13} | {} | 59/34/7/0 | {'RivetsPump1': 0.05, 'InjectorPump': 0.6, 'RivetsPump2': 0.35}
mid-again      wild        20    30   181    32    66    34    51  1.8    51    15   2.4 | {4: 14} | {3: 1, 4: 2} | 60/32/7/1 | {'InjectorPump': 0.85, 'RivetsPump2': 0.85, 'RivetsPump1': 0.35}
trial-again    average     20    90   129    58    55    14    26  1.8    47     0   2.4 | {4: 2} | {} | 55/36/9/0 | {'InjectorPump': 0.85, 'RivetsPump2': 0.55}
trial-again    competent   20   100    61    68    55    14    26  0.9    45     0   2.2 | {} | {} | 64/30/6/0 | {'InjectorPump': 0.4, 'RivetsPump2': 0.35, 'RivetsPump1': 0.25}
```

"lost" is health lost over the fight, "left" is health at the end of the fights won, "most" is the average of the most attackers at once.

Not measured: anything between 1.1 and 1.4; the wild bot on the trial from less than 100 health; a start from 80 health on new numbers.
`CheckPumps` tops health up to 80 before it saves, so 80 to 100 is what players really start with, first time or after a death.
