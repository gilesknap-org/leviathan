extends Node

const W = preload("res://whistle.gd")
enum { REED, BIRD, TAPE }
const RATE := 16000
var clips: Array[AudioStreamWAV] = []
var last := -1
var previous := PackedInt32Array([-1,-1])
var preview_delay := [0.,0.]

func _ready() -> void:
	for voice in 3:
		clips.append(bake(voice))

# Two breath instruments on A4, plus a little worn tape. Three short
# aspirated vowels share a falling contour, a formant and an intake of air.
func bake(voice: int) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var pcm := PackedByteArray()
	var length := 1.2 if voice == TAPE else .78
	pcm.resize(roundi(RATE*length)*2)
	var phase := 0.
	var rng := RandomNumberGenerator.new()
	rng.seed = 841
	var breath := 0.
	for i in roundi(RATE*length):
		var t := float(i)/RATE
		breath = lerpf(breath,rng.randf_range(-1,1),.34)
		var s := 0.
		if voice == TAPE:
			for start: float in [.12,.37,.59,.94]:
				var a := (t-start)/.215
				if a < 0 or a > 1:
					continue
				phase += TAU*(312.-66.*a-58.*start+24.*sin(a*PI))/RATE
				var vowel := .24*sin(phase)+.21*sin(phase*3.)+.16*sin(phase*5.)+.08*sin(phase*6.)
				s += sin(PI*a)*lerpf(breath,vowel,smoothstep(.04,.39,a))
			s += .035*breath
		else:
			var bend := .004*sin(t*34.)-.052*exp(-61.*t)
			if voice == BIRD:
				bend += .14*exp(-24.*t)-.03*sin(t*19.)
			phase += TAU*440.*(1.+bend)/RATE
			var tone := .58*sin(phase)+.095*sin(2*phase)+.055*sin(3*phase)
			s = (tone+.077*breath)*smoothstep(0,.036,t)*exp(-3.7*t)
		s *= smoothstep(0,.015,minf(t,length-t))
		pcm.encode_s16(i*2,int(clampf(s,-1.,1.)*32767))
	clip.data = pcm
	return clip

func sound(voice: int, key: int, level: float, cents := 0.) -> void:
	if clips.is_empty():
		return
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = clips[voice]
	player.pitch_scale = pow(2.,(key-69+cents*.01)/12.)
	player.volume_db = level
	player.finished.connect(player.queue_free)
	player.play()

func advance(delta: float, data: W) -> void:
	for role in 2:
		preview_delay[role] -= delta
		if previous[role] == data.cursor[role] or preview_delay[role] > 0:
			continue
		previous[role] = data.cursor[role]
		if data.cursor[role] >= 0:
			if data.stage == 2:
				var lane := data.held[role]
				var note := data.value(1,0,lane)
				var slot := data.value(1,1,lane)
				if note >= 0:
					sound(REED,W.KEYS[note],-16)
				if slot >= 0:
					var bird := data.bird_note(slot)
					if bird < 0 and data.unison(slot,note) >= 0:
						bird = note
					if bird >= 0:
						sound(BIRD,W.KEYS[bird],-16)
					elif note < 0:
						sound(REED,64,-22)
			elif role == 0:
				sound(REED,W.KEYS[data.cursor[0]],-16)
			else:
				var note := data.player_note(data.bar(),data.cursor[1])
				sound(BIRD,W.KEYS[note] if note >= 0 else 64,-22)
			preview_delay[role] = .12
	var beat := data.beat_index()
	if beat == last:
		return
	last = beat
	if beat < 0 or beat >= (16 if data.stage == 3 else 8):
		return
	var b := beat/8 if data.stage == 3 else data.bar()
	var slot := beat%8
	var note := data.player_note(b,slot)
	var answer := data.answer_note(b,slot)
	if note >= 0:
		sound(REED,W.KEYS[note],-12)
		if data.stage == 3:
			sound(BIRD,W.KEYS[note]+12,-21,-7.)
			sound(REED,W.KEYS[note],-20,9.)
	if answer >= 0:
		sound(BIRD,W.KEYS[answer]+(0 if b == 1 else 12),-16)
	if data.stage == 3 and beat == 13:
		sound(TAPE,69,-18)
