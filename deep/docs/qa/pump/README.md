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


## 28 December: the damage number, and the supplies in the hall

On `078da305` (merge/twelfth: Standard as in "trial" above, twice the rivets and a second injector in the hall). From 80 health, 12+28 rivets, one
injector; rows in `hall-damage-and-supplies.jsonl`. The name of a set is `enemy_damage`; `1.1-half` is without `RivetsPump4`, `1.1-none` without
`RivetsPump3`, `RivetsPump4` and `InjectorPump2` (`without=` of the script). Every set has the seeds 0 to 19; 1.1 and 1.2 went on, up to 59.
A seed sets the dice, but the same seed does not give the same fight again, on the same machine either: read the rows as so many fights, not pair by pair.

```
run.sh headless --fixed-fps 60 --script res://tests/balance_pump.gd -- name=1.5 runs=20 skill=average,competent,wild health=80 tune=enemy_damage:1.5 out=/abs/rows.jsonl
```

```
set            bot          n  win%  lost  left shots  miss miss%  inj  secs  dry%  most | lost in wave | dry in wave | at once 0/1/2/3+ % | boxes
1.1            average     60    95   123    66    57    16    27  1.8    49     0   2.1 | {4: 3} | {} | 59/34/7/0 | {'InjectorPump2': 0.75, 'RivetsPump3': 0.73, 'RivetsPump4': 0.67, 'InjectorPump': 0.4, 'RivetsPump2': 0.18, 'RivetsPump1': 0.02}
1.1            competent   60   100    55    74    58    16    28  0.8    44     0   2.2 | {} | {} | 65/29/6/0 | {'RivetsPump4': 0.82, 'InjectorPump': 0.27, 'InjectorPump2': 0.57, 'RivetsPump3': 0.62, 'RivetsPump2': 0.2}
1.1            wild        60    93   122    72    78    38    49  1.9    55     2   2.2 | {4: 4} | {3: 1, 4: 1} | 59/33/8/0 | {'InjectorPump2': 0.77, 'RivetsPump4': 0.85, 'RivetsPump3': 0.82, 'InjectorPump': 0.45, 'RivetsPump1': 0.02, 'RivetsPump2': 0.33}
1.1-half       average     20    85   139    63    55    13    24  1.9    49     0   2.1 | {4: 3} | {} | 61/31/8/0 | {'RivetsPump2': 0.35, 'RivetsPump3': 0.8, 'InjectorPump2': 0.85, 'InjectorPump': 0.4}
1.1-half       competent   20   100    71    75    56    14    26  1.1    43     0   2.4 | {} | {} | 66/28/5/1 | {'RivetsPump3': 0.85, 'InjectorPump2': 0.7, 'RivetsPump2': 0.1, 'InjectorPump': 0.2}
1.1-half       wild        20    90   138    66    77    38    49  2.0    66    15   2.3 | {'time': 1, 4: 1} | {3: 2, 4: 1} | 66/28/6/0 | {'InjectorPump2': 0.8, 'RivetsPump3': 1.0, 'RivetsPump2': 0.5, 'InjectorPump': 0.45, 'RivetsPump1': 0.15}
1.1-none       average     20    85   126    64    54    14    27  1.6    47     0   2.3 | {4: 3} | {} | 60/33/7/1 | {'InjectorPump': 0.7, 'RivetsPump2': 0.6}
1.1-none       competent   20    85    64    73    56    15    27  0.8    45     0   2.1 | {4: 3} | {} | 66/28/6/0 | {'InjectorPump': 0.25, 'RivetsPump2': 0.55, 'RivetsPump1': 0.05}
1.1-none       wild        20    70   160    44    72    34    47  1.9    56    30   2.2 | {4: 6} | {2: 1, 4: 5} | 59/33/8/0 | {'InjectorPump': 0.85, 'RivetsPump2': 0.85, 'RivetsPump1': 0.5}
1.2            average     56    89   125    69    54    14    26  1.8    48     2   2.2 | {3: 1, 4: 5} | {4: 1} | 59/34/7/0 | {'RivetsPump3': 0.77, 'RivetsPump4': 0.62, 'InjectorPump2': 0.75, 'InjectorPump': 0.52, 'RivetsPump2': 0.2}
1.2            competent   48   100    57    68    57    16    28  0.8    44     0   2.2 | {} | {} | 64/30/5/0 | {'RivetsPump4': 0.81, 'RivetsPump3': 0.71, 'InjectorPump2': 0.56, 'RivetsPump2': 0.19, 'InjectorPump': 0.15}
1.2            wild        20    85   158    62    78    39    50  2.2    55     5   2.4 | {4: 3} | {4: 1} | 59/33/8/0 | {'RivetsPump3': 0.85, 'InjectorPump2': 0.75, 'RivetsPump4': 0.75, 'InjectorPump': 0.75, 'RivetsPump2': 0.4}
1.25           average     20   100   138    62    58    16    27  2.0    49     0   2.1 | {} | {} | 61/32/7/0 | {'RivetsPump3': 0.9, 'InjectorPump2': 0.85, 'InjectorPump': 0.5, 'RivetsPump4': 0.6, 'RivetsPump2': 0.15}
1.25           competent   20   100    74    71    60    18    30  1.1    46     0   2.2 | {} | {} | 66/29/5/0 | {'RivetsPump3': 0.8, 'InjectorPump2': 0.7, 'RivetsPump4': 0.9, 'InjectorPump': 0.4, 'RivetsPump2': 0.1}
1.25           wild        20    80   148    68    71    34    47  2.0    52     0   2.2 | {4: 4} | {} | 59/34/7/0 | {'RivetsPump3': 0.8, 'InjectorPump2': 0.7, 'RivetsPump4': 0.85, 'InjectorPump': 0.6, 'RivetsPump2': 0.35}
1.3            average     20    90   125    66    54    15    27  1.8    47     0   2.3 | {4: 2} | {} | 61/32/7/0 | {'RivetsPump2': 0.25, 'InjectorPump': 0.5, 'RivetsPump4': 0.75, 'InjectorPump2': 0.7, 'RivetsPump1': 0.05, 'RivetsPump3': 0.8}
1.3            competent   20    95    66    75    55    14    26  0.9    44     0   2.0 | {4: 1} | {} | 65/29/6/0 | {'RivetsPump3': 0.6, 'InjectorPump2': 0.5, 'RivetsPump1': 0.05, 'RivetsPump4': 0.5, 'InjectorPump': 0.35, 'RivetsPump2': 0.15}
1.3            wild        20   100   130    63    79    38    48  1.9    55     0   2.3 | {} | {} | 59/32/8/0 | {'RivetsPump4': 0.9, 'InjectorPump2': 0.75, 'RivetsPump3': 0.85, 'InjectorPump': 0.5, 'RivetsPump2': 0.4, 'RivetsPump1': 0.05}
1.4            average     20    65   149    68    52    13    26  1.9    44     0   2.1 | {4: 7} | {} | 61/32/6/0 | {'RivetsPump4': 0.65, 'InjectorPump2': 0.7, 'RivetsPump3': 0.75, 'InjectorPump': 0.4, 'RivetsPump2': 0.15}
1.4            competent   20    95    89    74    58    19    32  1.3    43     0   2.1 | {4: 1} | {} | 65/29/6/0 | {'InjectorPump2': 0.6, 'RivetsPump3': 0.7, 'RivetsPump4': 0.6, 'InjectorPump': 0.35, 'RivetsPump2': 0.05}
1.4            wild        20    90   137    64    78    39    51  1.9    53     0   2.4 | {4: 2} | {} | 60/32/7/0 | {'RivetsPump3': 1.0, 'InjectorPump2': 0.85, 'RivetsPump2': 0.3, 'RivetsPump4': 0.75, 'InjectorPump': 0.5, 'RivetsPump1': 0.05}
1.5            average     20    85   139    73    55    15    27  2.0    51     0   2.2 | {4: 3} | {} | 62/32/6/0 | {'RivetsPump3': 0.65, 'InjectorPump2': 0.75, 'RivetsPump4': 0.65, 'InjectorPump': 0.45, 'RivetsPump2': 0.1}
1.5            competent   20    95    83    74    55    14    26  1.2    44     0   2.1 | {4: 1} | {} | 66/29/5/0 | {'RivetsPump4': 0.7, 'InjectorPump2': 0.65, 'RivetsPump3': 0.65, 'RivetsPump2': 0.35, 'InjectorPump': 0.25}
1.5            wild        20    75   181    52    75    36    48  2.3    53    10   2.2 | {4: 5} | {3: 1, 4: 1} | 59/33/8/0 | {'RivetsPump4': 0.8, 'InjectorPump2': 0.8, 'RivetsPump3': 0.9, 'InjectorPump': 0.6, 'RivetsPump2': 0.3}
1.6            average     20    55   185    65    54    16    29  2.3    47     0   2.2 | {4: 9} | {} | 59/34/6/0 | {'RivetsPump4': 0.65, 'RivetsPump3': 0.6, 'InjectorPump2': 0.7, 'RivetsPump2': 0.3, 'InjectorPump': 0.65}
1.6            competent   20    90    79    73    56    16    29  1.1    43     0   2.2 | {4: 2} | {} | 66/28/5/0 | {'RivetsPump3': 0.65, 'RivetsPump4': 0.8, 'InjectorPump2': 0.5, 'InjectorPump': 0.25, 'RivetsPump2': 0.15, 'RivetsPump1': 0.1}
1.6            wild        20    60   186    66    72    35    48  2.4    51     0   2.5 | {4: 8} | {} | 59/34/7/1 | {'RivetsPump4': 0.9, 'InjectorPump2': 0.8, 'RivetsPump3': 0.95, 'InjectorPump': 0.7, 'RivetsPump2': 0.3, 'RivetsPump1': 0.1}
1.75           average     20    70   132    73    50    14    27  1.7    46     0   2.4 | {3: 1, 4: 5} | {} | 63/32/6/0 | {'RivetsPump4': 0.65, 'RivetsPump2': 0.15, 'InjectorPump2': 0.65, 'RivetsPump3': 0.6, 'InjectorPump': 0.35}
1.75           competent   20    85    90    80    57    16    29  1.2    46     0   2.1 | {4: 3} | {} | 66/29/5/0 | {'RivetsPump4': 0.8, 'InjectorPump2': 0.6, 'RivetsPump3': 0.7, 'InjectorPump': 0.15, 'RivetsPump2': 0.1}
1.75           wild        20    45   188    62    66    32    49  2.2    46     0   2.1 | {3: 2, 4: 9} | {} | 59/34/8/0 | {'RivetsPump4': 0.75, 'RivetsPump3': 0.85, 'InjectorPump2': 0.8, 'InjectorPump': 0.55, 'RivetsPump2': 0.35, 'RivetsPump1': 0.05}
```

A row of 20 is good to about 10 points either way. A logistic curve through all the fights with every box there, won in % (90% range):

| enemy_damage | average | wild | competent |
|---|---|---|---|
| 1.1 | 94 (90-96) | 94 (89-97) | 100 |
| 1.3 | 88 (84-91) | 87 (82-91) | 98 |
| 1.4 | 83 (79-87) | 81 (76-86) | 97 |
| 1.5 | 77 (71-83) | 73 (66-80) | 95 |
| 1.6 | 70 (61-78) | 64 (54-72) | 92 |
| 1.75 | 57 (43-70) | 48 (34-61) | 82 |

Not measured: other fights than this one, and both levers together.

The one fight that ran out of time (`1.1-half`, wild, 0) is the bot's: without a rivet it wants `RivetsPump1` up on the landing, stands in the slot
between the generator (36.6, -86.4) and the wall right underneath, and pushes against the wall. It counts as lost.
