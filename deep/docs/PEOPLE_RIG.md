# The people's skeleton

One humanoid skeleton for Olwen, Kit, Lamb, Dobbs, Anselm, Dr Vance and the divers Marlow and Moss (`deep/game/models/people/*.glb`, built by `deep/tools/people/person.py`). Names, parents and
axes are the same for everybody; only the lengths differ. Olwen has one bone more, `ladle` (child of `hips`), and the divers `lamp` (child of `head`). Written down so that it can be mapped to another rig.

## Conventions

- Metres, 30 frames a second. In Godot: up +Y, the face looks to -Z, the person's right is **+X**. Origin on the floor between the feet.
- Suffix `_r` / `_l` = the person's own right and left.
- Rest pose: standing, legs straight, **arms hanging 26 degrees out from the body** (forearms 21 degrees, a little forward), palms to the thighs. This is neither a T-pose nor an
  A-pose of 45 degrees: when retargeting, line the arms up first.
- `hips` carries all movement of the body; `root` never moves (walks are on the spot, their speed is in the json).
- Bone rests hold no roll to rely on. Match by position and direction (joint to joint), not by local axes.

## Bones

| Bone | Parent | Starts at | Godot humanoid | Unreal mannequin / MetaHuman body |
| --- | --- | --- | --- | --- |
| `root` | | floor | Root | root |
| `hips` | root | lower spine, above the hip joints | Hips | pelvis |
| `spine` | hips | waist | Spine | spine_01, spine_02 |
| `chest` | spine | below the ribs | Chest and UpperChest | spine_03 to spine_05 |
| `neck` | chest | base of the neck | Neck | neck_01, neck_02 |
| `head` | neck | top of the neck | Head | head |
| `eye_r/_l` | head | centre of the eyeball, looks to -Z | RightEye / LeftEye | the face rig's eyes |
| `shoulder_*` | chest | collarbone | Shoulder | clavicle_* |
| `upperarm_*` | shoulder | shoulder joint | UpperArm | upperarm_* |
| `forearm_*` | upperarm | elbow | LowerArm | lowerarm_* |
| `hand_*` | forearm | wrist | Hand | hand_* |
| `thumb1_*`, `thumb2_*` | hand, thumb1 | thumb base, last joint | ThumbMetacarpal, ThumbDistal | thumb_01, thumb_03 |
| `index1_*`, `index2_*` | hand, index1 | knuckle, middle joint | IndexProximal, IndexIntermediate | index_01, index_02 |
| `fingers1_*`, `fingers2_*` | hand, fingers1 | the other three fingers together | Middle, Ring and Little: Proximal, Intermediate | middle, ring, pinky: _01, _02 |
| `prop_*` | hand | centre of the grip; x from palm to back of the hand, y toward the thumb | none | an attachment socket on hand_* |
| `thigh_*`, `shin_*` | hips, thigh | hip joint, knee | UpperLeg, LowerLeg | thigh_*, calf_* |
| `foot_*`, `toe_*` | shin, foot | ankle, ball of the foot | Foot, Toes | foot_*, ball_* |

There are no twist bones: when mapping from a rig that has them, add their twist to the bone they belong to.

## Proportions, metres

Crown is the height in shoes and without hair, as in `HEIGHTS_REGISTER.md` and `height` in each json. Shoes add 0.028.

| | Olwen | Kit | Lamb | Dobbs | Anselm | Vance |
| --- | --- | --- | --- | --- | --- | --- |
| crown | 1.680 | 1.910 | 1.620 | 1.740 | 2.040 | 1.700 |
| eyes | 1.568 | 1.796 | 1.505 | 1.624 | 1.923 | 1.589 |
| `head` joint | 1.527 | 1.749 | 1.466 | 1.580 | 1.879 | 1.552 |
| `neck` joint | 1.423 | 1.607 | 1.380 | 1.497 | 1.773 | 1.433 |
| shoulder joints, height | 1.336 | 1.506 | 1.280 | 1.392 | 1.659 | 1.347 |
| shoulder joints, apart | 0.318 | 0.354 | 0.354 | 0.367 | 0.412 | 0.319 |
| hip joints, height | 0.877 | 1.008 | 0.850 | 0.925 | 1.126 | 0.883 |
| hip joints, apart | 0.195 | 0.222 | 0.214 | 0.236 | 0.245 | 0.199 |
| `upperarm` | 0.238 | 0.277 | 0.228 | 0.239 | 0.303 | 0.242 |
| `forearm` | 0.246 | 0.265 | 0.224 | 0.244 | 0.295 | 0.222 |
| `hand`, wrist to middle knuckle | 0.118 | 0.120 | 0.110 | 0.109 | 0.145 | 0.103 |
| `thigh` | 0.387 | 0.451 | 0.365 | 0.372 | 0.506 | 0.391 |
| `shin` | 0.393 | 0.458 | 0.394 | 0.460 | 0.515 | 0.396 |

## Changing a head

Every piece is a mesh of its own under the skeleton, named `<who>_<piece>`. The json lists the ones that make up the head in `head_objects`:

- `<who>_head`: face, neck, eyes, teeth, lashes and brows (it alone has the face's blend shapes, with the beard); `<who>_hair`; `<who>_beard` (Dobbs, Anselm);
  `<who>_glasses` (Kit); `<who>_headgear` (Olwen's scarf, Anselm's hat). Everything but the neck hangs on the bone `head`.

To put another head on: hide those that it replaces, and hang the new one on `head` (its neck on `neck` and `chest`). The line between neck and body always lies inside a collar
(Olwen, Kit, Lamb, Dobbs) or a rolled neck (Anselm); the skin under the clothes is not modelled, so the new neck must reach about 6 cm below the `neck` joint.
`<who>_glasses` and `<who>_headgear` can stay on the new head; move them in the space of the bone `head`.

Clothes are meshes of their own as well (`dobbs_shirt`, `dobbs_cardigan`, `dobbs_trousers`, ...; `<who>_arms` is the skin of hands and forearms). Cloth that another garment
always covers has been drawn in or left out. For another body, change the numbers in `cast.py` and build again: every garment is cut and draped on the body it finds.

## Clips

`idle`, `talk_a`, `talk_b`, `listen`, `wave` (hello and goodbye), `startled`, `walk`, `sit`, `work` (a loop at their own place) and `habit`; json has length, loop, seat and table heights,
and in `show` / `hide` the meshes a clip switches; `hidden` lists meshes that stay out of sight unless a clip shows them (Lamb's stamp). Olwen's habit is her `work`, stirring; `habit_clip` names it for everybody. Head and neck move little, except in `work` and
`startled`, so that a performance of the face can be laid over them. Clips move eyes, lids, brows and smile through blend shapes and never open the mouth: drive `mouth_open`
in the AnimationPlayer's `mixer_applied` signal.

## Talking

`Lips.give(model, &"olwen")` (`core/level/lips.gd`) makes a model's mouth follow every line that person has in `script.json`, over the clip that is playing, and turns the eyes to the
player for two or three seconds at a time. `Staging.actor`, the survivors on the beach, Mr Dobbs on the wheel and Anselm in the store call it already. The mouths are worked out beforehand by
`tools/voice/lips.py` into `core/lips.json`; `make.py` runs it for each new take, and the test `lips` says which lines need it.

A head needs, on every mesh that moves with the mouth (head, beard): `mouth_open`, `mouth_o` (round, half open) and `press` (lips shut and pressed). Without `mouth_open` nothing happens. For the
eyes: bones `eye_r` and `eye_l` under `head`. Blinks come from the clips.
## Dr Vance

`vance.glb` is seated, not standing: `tools/people/seat.py` puts her sculpted head on the kit's figure `vance_body`, with the same origin (floor, wall plane z = 0, facing +X), markers `palm` and
`lap`, and size, so `cistern_vance.gd` can swap one for the other. Head, neck and eyes keep their bones and blend shapes; the clothes are one mesh without bones, and there are no clips. To rebuild:
`person.py vance bust`, then `python3 seat.py <that glb> game/models/people/vance.glb`.

## Marlow and Moss

`marlow.glb` and `moss.glb` are one maker's diving suit in two finishes (`tools/people/diver.py`, clips in `diver_anim.py`), on the same skeleton with one bone more: `lamp`, child of `head`, in the lens
of the helmet lamp with its y axis along the beam. Hang the `SpotLight3D` there and make the material of `<id>_lens` glow while it is lit. There is no face: no `head` mesh, no blend shapes, no jaw.

| | Marlow | Moss |
| --- | --- | --- |
| crown, inside the helmet / top of the helmet | 1.98 / 2.03 | 1.80 / 1.84 |
| suit | yellow-brown canvas | sea-green canvas, orange mends |
| helmet and breastplate | bare copper | cream enamel over copper |
| lamp | small, over the brow | large, standing off the left temple |
| on the back | two red bottles | one fat orange bottle with a coil of rope |

Clips: `idle`, `walk`, `run`, `crouch`, `sit`, `lookout` (left hand on a rail, json `rail_height`), `wave`, `point`, `use`, `aim`, `aim_up`, `aim_down` (json `pitch`, so that the three can be blended by
the angle of the view), `revive` (kneeling over somebody lying in front) and `downed`. In the aim clips the grips stand to the eye as in first person: right hand 0.13 right, 0.30 below, 0.30 ahead;
left hand 0.02 left, 0.29 below, 0.47 ahead. For an exact fit put IK on `hand_r` and `hand_l`; `prop_r` and `prop_l` lie in the grips.
