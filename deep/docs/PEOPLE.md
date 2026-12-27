# The Kettle, its people, and the lighter half of the game

Agreed with Giles on 2026-12-24. This extends DESIGN.md and wins where the two differ.

**Why.** Constant horror goes numb. About half the game should now be warm, funny, colourful or simply beautiful, so that the
dark half works. "Not too cosy": trouble is always one door away. The rules on dialogue still hold: nobody talks at the player
unasked during play. In the Kettle, people speak only when the player walks up and presses the button, or to each other, quietly.

## Order of play

| # | Level | Id | Tone |
| --- | --- | --- | --- |
| 1 | Station Nine | `l1_station` | dread |
| | The Kettle, first visit | `kettle` | warm |
| 2 | Halden Heights | `heights` | silly, bright, slightly wrong |
| | The Kettle, second visit | `kettle` | warm |
| 3 | The Workings | `l2_workings` | dread; its yard has a food hoist up to the Kettle and back (third visit, any time) |
| 4 | The Cisterns | `l3_cisterns` | eerie beauty; the Eye |
| 5 | Topside | `topside` | sunrise, open air, freedom; the Kettle's people camp on the beach |
| 6 | The Fever | `l4_fever` | fury |
| 7 | The Garden | `garden` | wonder, peace |
| 8 | The Engine | `l5_engine` | finale, ending at **sunset** (not dawn: dawn belongs to Topside) |

**Links.** The lift at the end of level 1 stops at the first landing, where the Kettle is. The Heights are reached by the staff stairs behind
the Kettle, and left by the same stairs. The cable car leaves from the Kettle, costs the three tokens won in the Heights, and is the only way on to the Workings. After the Eye opens she
breathes out, and Marlow is blown up a windpipe on to the beach. The way back in is the blowhole, which leads to the breathing hall.
The Fever's bore tunnel has just missed one healthy place, the Garden, which opens on the heart's balcony.

## Survivors: five of the forty-one

They know something is wrong with the mine. Until the Eye opens **none of them says or guesses that the place is alive.**

| Who | Id | Look | Manner |
| --- | --- | --- | --- |
| **Olwen Pike**, cook, 50s | `olwen` | Broad, strong forearms, headscarf, apron over a boiler suit, ladle in the belt | Unimpressed by monsters. Kindness disguised as orders. |
| **Kit Sparrow**, junior surveyor, 20 | `kit` | Lanky, huge glasses mended with tape, too many pencils, rolled charts | A new theory about the thump every visit. Always certain, always wrong. |
| **Crispin Lamb**, Halden welfare and compliance officer, 40s | `lamb` | Neat, small, tie, clipboard, one shoe replaced by a wellington | Treats disaster as paperwork. Slowly becomes a person. |
| **Mr Dobbs**, radio operator, 70s | `dobbs` | Thin, cardigan, headphones round the neck, moustache | Gentle. Has been politely answering the distress call for months. Rescued in the Heights, stuck at the top of the big wheel. |
| **Anselm**, driller, 30s | `anselm` | Enormous, bearded, hand-knitted jumper and hat | Soft voice. Knits. Feels guilty about the east spur. Rescued in the Workings' timber store. |

**Biscuit** (`biscuit`): a baby warden, the size of a spaniel. Ivory plates still soft, oversized feet, big glowing gill-frills that show its mood,
wobbly run. Named by Marlow at the rescue, after a trade that did not go to plan. Curious, greedy, steals small things (above all Tully's left wrench). Found trapped on Topside; freeing it earns the wardens'
truce (`cs_warden` at the start of the Fever). Follows Marlow in Topside, the Fever and the Garden. It cannot die: in danger it curls into a ball. It
finds secrets by pointing, frightens single skitters, and can be stroked. At the end it goes home.

**Decided by Giles:** all five always survive. If the player never finds Dobbs or Anselm, they make their own way out and turn up at the beach camp; finding them earns a
warmer camp and ending, never a punishment. Biscuit always goes home to her at the end.

## The Kettle

The old staff canteen: low ceiling, steam, fairy lights, mismatched lamps, bunting made from hazard tape, a great stove with a
copper kettle, soup, bunks behind curtains, washing on a line, a cat-flap for Tully. No enemies, ever. No weapons drawn (they lower).

- **It grows.** Every survivor rescued and every keepsake brought back changes the room visibly: more lights, music, a mended window, a painted
  sign, a cake. Keepsakes are secrets hidden in the levels: jukebox record, box of darts, sourdough jar, basket of wool, dominoes, Lamb's rubber stamp,
  Kit's kite (flown on Topside), a photograph of the whole crew.
- **It is useful.** Bench, ammunition, save, and one of Olwen's meals before you leave, chosen from two or three: soup (10 more health for the next level), strong tea
  (faster dash recovery), toast (one extra injector).
- **It is fun.** Darts with real aiming, a jukebox with four records, dominoes against Lamb, the scoreboard from the Heights.
- **It has a view.** One round window on to the lit lift shaft, where something pale sometimes passes.

## Words

`core/script.json`, section `chatter`: `chatter.<who>.<stage>` is a list of conversations, each a list of lines. Stages `k1`, `k2`, `k3` (Kettle visits), `camp` (Topside) and `found` (at the
rescue). Each press plays the next conversation; after the last, a short gesture or grunt, not a repeat. `chatter.jukebox` is Tully on the jukebox, one per visit.
Tully uses no contractions. Marlow is never given a gender. Text players read elsewhere (signs, menus, notices) is a draft for the copy editor.
