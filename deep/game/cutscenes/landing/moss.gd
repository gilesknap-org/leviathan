class_name LandingMoss extends Node3D
# The line hand, for two: out on the foredeck once the island is up, the Line coiled and ready to throw, looking at the
# jetty and not at the sea when the wave takes the boat. Both players see these pictures through Marlow's eyes.

## Under cover of a camera outside her, so nobody sees Moss step out of the air.
const OUT := 34.8
const AT := Vector3(1.0, 1.5, -5.45)
const DOWN_AT := Vector3(0.62, 1.5, -5.75)
const JETTY := Vector3(-0.6, 2.9, -30.0)
## After the wave has the rudder: off the feet, and down.
const TAKEN := 0.55
const DOWN := 1.15

var _moss: CoopExtra
var _coil := Node3D.new()
var _wave := 0.0
var _clip := &""

func build(helm: LandingHelm, beats: Dictionary) -> void:
	_wave = beats.wave
	if not Coop.together() and Staging.stand_in < 0:
		return
	_moss = CoopExtra.new()
	helm.boat.add_child(_moss)
	_moss.setup(1, &"lookout")
	_moss.look(JETTY)
	_moss.hide()
	_moss.add_child(_coil)
	for i in 5:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.15
		ring.outer_radius = 0.185
		ring.rings = 20
		ring.ring_segments = 6
		Build.part(_coil, ring, Build.paint("8a6a3a", 0.0, 0.9), Vector3(0, (i - 2) * 0.03, 0))

func at(t: float) -> void:
	if not is_instance_valid(_moss):
		return
	_moss.visible = t >= OUT
	if not _moss.visible:
		return
	var since := t - _wave
	var fall := smoothstep(TAKEN, DOWN, since)
	_moss.position = AT.lerp(DOWN_AT, fall)
	_moss.rotation = Vector3(0.0, lerpf(0.06, -0.9, fall), 0.0)
	# The coil hangs from the left hand, and goes with it.
	var hand := _moss.suit.at(_moss.suit.info.hand_bones[1])
	_coil.global_transform = _moss.suit.bones.global_transform * Transform3D(Basis.IDENTITY, hand.origin)
	_coil.global_basis = _moss.global_basis.orthonormalized() * Basis.from_euler(Vector3(0, 0, PI * 0.5))
	_coil.position.y -= 0.17
	var clip := &"downed" if since > TAKEN + 0.25 else &"lookout"
	if clip != _clip:
		_clip = clip
		_moss.rest = clip
		_moss.play(clip)
