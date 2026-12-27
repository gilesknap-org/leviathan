class_name PalePasser extends Node3D
# Something long and pale that goes down the shaft past the round window, unhurried, a hand at a time.
# Origin level with the window. It is only ever seen through glass and never comes in.

const LONG := 5.2
const FALL := 9.0

var passing := false

var _spine: Array[Node3D] = []
var _limbs: Array[Node3D] = []
var _way := 0.0
var _length := 10.0

func _ready() -> void:
	hide()
	set_process(false)
	var skin := Build.paint("cdc6b8", 0.0, 0.42)
	var dark := Build.paint("7d6f66", 0.0, 0.6)
	for i in 14:
		var t := i / 13.0
		var fat := lerpf(0.16, 0.05, t) + 0.17 * exp(-pow((t - 0.28) * 4.0, 2.0))
		var bone := Build.joint(self, "s%d" % i, Vector3(0, (t - 0.5) * LONG, 0))
		Build.part(bone, Build.ball(Vector3(fat * 1.5, LONG / 11.0, fat * 1.9)), skin)
		Build.part(bone, Build.ball(Vector3(fat * 0.5, 0.12, fat * 0.4)), dark, Vector3(-fat * 0.72, 0, 0))
		_spine.append(bone)
		if i in [2, 4, 7, 9]:
			for s: float in [-1.0, 1.0]:
				var arm := Build.joint(bone, "arm", Vector3(0, 0, s * fat * 0.7), Vector3(s * 58, 0, 0))
				Build.part(arm, Build.tube(0.035, 0.055, 1.0, 10), skin, Vector3(0, 0.5, 0))
				var fore := Build.joint(arm, "fore", Vector3(0, 1.0, 0), Vector3(-s * 74, 0, 0))
				Build.part(fore, Build.tube(0.018, 0.035, 0.95, 10), skin, Vector3(0, 0.47, 0))
				for k in 4:
					Build.part(fore, Build.tube(0.004, 0.011, 0.26, 6), dark, Vector3(0.0, 1.04, (k - 1.5) * 0.045), Vector3((k - 1.5) * 13, 0, 0))
				arm.set_meta(&"phase", i * 0.9 + s * 1.4)
				_limbs.append(arm)

## Somebody has looked out long enough. Of two, both see the same one go by.
func coop_asked(_who: Player, _what: StringName, _value: Variant) -> void:
	Coop.tell(self, &"go")

func coop_told(_what: StringName, _value: Variant) -> void:
	go()

## Head first, down, taking `seconds`.
func go(seconds := 11.0) -> void:
	if passing:
		return
	passing = true
	_way = 0.0
	_length = seconds
	show()
	set_process(true)
	HouseSound.play(&"pale", self, -6.0)

func _process(delta: float) -> void:
	_way += delta / _length
	# Hand over hand: it moves, then waits.
	var steps := 9.0
	var t := (floorf(_way * steps) + smoothstep(0.15, 0.8, fposmod(_way * steps, 1.0))) / steps
	var fall := lerpf(FALL * 0.8, -FALL, t)
	for i in _spine.size():
		var u := i / 13.0
		_spine[i].position = Vector3(sin(u * 5.0 + t * 14.0) * 0.12, fall + (u - 0.5) * LONG, sin(u * 3.2 + t * 18.0) * 0.28)
	for arm in _limbs:
		arm.rotation.z = sin(_way * steps * TAU * 0.5 + float(arm.get_meta(&"phase"))) * 0.45
	if _way >= 1.0:
		passing = false
		hide()
		set_process(false)
