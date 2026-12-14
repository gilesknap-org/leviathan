extends AudioStreamPlayer

# Match the complete subtitle so a script edit can never play a stale reading.
const CUES := {
	"DISTRESS BAND   /   Iri, can you hear me?   …   The call is coming from inside that egg.": "cue_01",
	"FIELD TAG   /   Iri   ·   Keeper, field biology   ·   If you find my sunling, lead her home by light.": "cue_02",
	"IRI   /   They grow a new heart every spring. This year something underneath kept the old one beating.": "cue_03",
	"RECEIVER   /   A second signal. Below the canopy, moving against the pulse.": "cue_04",
	"IRI   /   Day 6. Pitched my tent by the red tree. Woke up three kilometres offshore.": "cue_05",
	"IRI   /   I let the little one go today. By dusk she was back with six others. They brought me fruit.": "cue_06",
	"IRI   /   Someone cut into the bone long before we came. The wound has grown around the teeth.": "cue_07",
	"IRI   /   If you can hear this, keep your hands off the teeth. One of them just turned.": "cue_08",
}
var _last_caption := ""
var _credit := Label.new()

func _ready() -> void:
	# Make the disclosure visible even to players who never open Settings.
	_credit.text = "AI-generated voice"
	_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credit.add_theme_font_size_override("font_size",15)
	_credit.add_theme_color_override("font_outline_color",Color("04141c"))
	_credit.add_theme_constant_override("outline_size",5)
	add_child(_credit)
	_credit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_credit.position += Vector2(-24,40)
	_credit.hide()
	finished.connect(_credit.hide)

func _exit_tree() -> void:
	present("", "", 0.0)

func present(region: String, caption: String, volume: float) -> void:
	if region != "grove":
		caption = ""
	var changed := caption != _last_caption
	# A hint can temporarily cover the same line. Never restart it.
	if not caption.begins_with("HINT"):
		_last_caption = caption
	if playing and (changed or volume <= 0.0):
		stop()
		_credit.hide()
	if volume <= 0.0 or caption.is_empty():
		return
	volume_linear = minf(volume,1.0)
	if not changed or caption not in CUES:
		return
	var path := "res://voice/%s.ogg" % CUES[caption]
	# A clean source checkout has raw Ogg files. Exports contain imported streams.
	stream = AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else load(path)
	play()
	_credit.show()
