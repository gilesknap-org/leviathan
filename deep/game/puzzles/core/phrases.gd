class_name Phrases
# The five phrases and what the player knows of them. The notes themselves are in phrases.json.
#   Phrases.learn(&"hello")            after a listening post; kept in the save as a flag
#   Phrases.known() / Phrases.knows()  what has been learned
#   Phrases.notes(&"hello")            [&"D", &"A", ...]
# To hear, listen for and answer them, see PhraseVoice.

const FILE := "res://puzzles/phrases.json"
const WORDS: Array[StringName] = [&"hello", &"here", &"please", &"go", &"thank_you"]
## Lowest to highest. "F#" is the note Vance never had.
const SCALE: Array[StringName] = [&"D", &"F", &"F#", &"G", &"A", &"Bb", &"C", &"D2"]
const MISSING := &"F#"

static var _data := {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data

static func beat() -> float:
	return data().beat

static func notes(word: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for n: Array in data().words[String(word)].notes:
		out.append(StringName(n[0]))
	return out

## Lengths in beats, matching notes().
static func lengths(word: StringName) -> Array[float]:
	var out: Array[float] = []
	for n: Array in data().words[String(word)].notes:
		out.append(float(n[1]))
	return out

## The word in capitals. Do not show it before the laboratory.
static func text(word: StringName) -> String:
	return data().words[String(word)].text

## Beats after the thump at which the phrase belongs.
static func offset(word: StringName) -> float:
	return data().words[String(word)].at

static func seconds(word: StringName, pace := 1.0) -> float:
	var total := 0.0
	for n in lengths(word):
		total += n
	return total * beat() / pace

static func color(note: StringName) -> Color:
	return Color(data().notes[String(note)].color)

static func shape(note: StringName) -> StringName:
	return StringName(data().notes[String(note)].shape)

static func midi(note: StringName) -> int:
	return int(data().notes[String(note)].midi)

## 0 for the lowest note, 1 for the highest: how high up it is drawn, hung or grown.
static func height(note: StringName) -> float:
	return (midi(note) - 62) / 12.0

# ---- what the player knows ---------------------------------------------

static func learn(word: StringName) -> void:
	Game.set_flag("phrase_" + word)

static func knows(word: StringName) -> bool:
	return bool(Game.flag("phrase_" + word))

static func known() -> Array[StringName]:
	return WORDS.filter(func(w: StringName) -> bool: return knows(w))

# ---- listening ---------------------------------------------------------

## The phrase that ends this run of notes, longest first, or &"". `among` limits what is listened for.
static func recognise(run: Array[StringName], among: Array[StringName] = WORDS) -> StringName:
	var best := &""
	var length := 0
	for word in among:
		var want := notes(word)
		if want.size() > length and run.size() >= want.size() and run.slice(run.size() - want.size()) == want:
			best = word
			length = want.size()
	return best

## How many notes at the end of the run are the beginning of the phrase.
static func progress(run: Array[StringName], word: StringName) -> int:
	var want := notes(word)
	for n in range(mini(run.size(), want.size()), 0, -1):
		if run.slice(run.size() - n) == want.slice(0, n):
			return n
	return 0
