class_name Attack extends RefCounted
# One attack: how it is announced, when and where it lands, and how long it leaves an opening.

var clip := &"attack_a"
var damage := 12.0
var kind := &"melee"
var force := 4.0
## Distances at which it may be started.
var near := 0.0
var far := 2.0
## What it hits when it lands: metres from the body and full angle in degrees.
var reach := 2.1
var arc := 80.0
var height := 2.2
## Seconds from the start of the tell to contact. Scaled by difficulty.
var windup := 0.5
## Seconds it stays dangerous after contact.
var active := 0.06
## Seconds from the first blow to a second one, 0 for none.
var second := 0.0
var recovery := 0.6
var cooldown := 1.6
## Forward speed over the last `lunge_time` seconds before contact and while active.
var lunge := 0.0
var lunge_time := 0.2
## Share of the windup spent turning to follow the target. After that a sidestep works.
var tracking := 0.65
var needs_token := true
var weight := 1.0
var sound := &""

static func make(values: Dictionary) -> Attack:
	var a := Attack.new()
	for key: String in values:
		a.set(key, values[key])
	return a
