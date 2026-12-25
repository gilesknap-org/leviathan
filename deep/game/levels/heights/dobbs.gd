class_name HeightsDobbs extends Node3D
# Mr Dobbs, seated. The stand-in is for checkouts without his model.

const MODEL := "res://models/people/dobbs.glb"
var _arm: Node3D
var _anim: AnimationPlayer
var _wave := 0.0

func _ready() -> void:
	if ResourceLoader.exists(MODEL):
		var real := (load(MODEL) as PackedScene).instantiate()
		# He is modelled from the floor, and this is his seat
		real.position.y = -0.46
		add_child(real)
		Lips.give(real, &"dobbs")
		var found := real.find_children("*", "AnimationPlayer", true, false)
		if found:
			_anim = found[0]
			for clip: StringName in [&"sit", &"sit_idle", &"idle"]:
				if _anim.has_animation(clip):
					_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
					_anim.play(clip)
					break
		return
	add_child(HeightsParts.part(self, "dobbs"))
	_arm = HeightsParts.part(self, "dobbs_arm")
	_arm.position = Vector3(0.24, 0.56, 0)
	add_child(_arm)

func wave(seconds := 6.0) -> void:
	_wave = seconds

func _process(delta: float) -> void:
	_wave = maxf(_wave - delta, 0.0)
	if _arm:
		var up := 1.0 if _wave > 0.0 else 0.0
		_arm.rotation.z = lerp_angle(_arm.rotation.z, up * (2.5 + sin(_wave * 9.0) * 0.35), 1.0 - exp(-8.0 * delta))
