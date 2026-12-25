class_name SurvivorMark extends Node3D
# A place on the beach for one of Kettle's people. What they say about Biscuit is kept back until there is a Biscuit, and then
# comes first; Mr Lamb's turn with the tape measure comes last, or at once if Biscuit is standing there.

## olwen, kit, lamb, dobbs or anselm
@export var who := &"olwen"
@export_enum("idle", "work", "listen") var pastime := "idle"
## How far round they turn to talk, in degrees.
@export var turn := 70.0

const STAGE := &"camp"
const ABOUT := ["Biscuit", "little one"]

var person: Survivor
var _before := &""
var _after := &""

func _ready() -> void:
	_sort_words()
	person = (load("res://people/%s.tscn" % who) as PackedScene).instantiate()
	person.stage = STAGE
	person.pastime = pastime
	person.turn = turn
	person.section = _section()
	add_child(person)
	person.talked_out.connect(_on_talked_out)

func _process(_delta: float) -> void:
	if not Chat.busy():
		person.section = _section()

## Two lists out of one, under names of their own in the script as it is held in memory.
func _sort_words() -> void:
	var chatter: Dictionary = Story.script_data.get("chatter", {})
	var sets: Array = chatter.get(String(who), {}).get(String(STAGE), [])
	var about := func(talk: Array) -> bool:
		return talk.any(func(e: Dictionary) -> bool: return ABOUT.any(func(w: String) -> bool: return w in str(e.text)))
	_before = StringName("%s_before" % who)
	_after = StringName("%s_after" % who) if who != &"lamb" else &"measure"
	chatter[String(_before)] = {String(STAGE): sets.filter(func(t: Array) -> bool: return not about.call(t))}
	if who != &"lamb":
		chatter[String(_after)] = {String(STAGE): sets.filter(about)}

func _section() -> StringName:
	if not Game.flag(&"topside_biscuit") or not _left(_after):
		return _before
	if who == &"lamb" and _left(_before) and not _biscuit_is_here():
		return _before
	return _after

func _left(section: StringName) -> bool:
	return People.conversations(section, STAGE).size() > int(Game.flag(StringName("chat_%s_%s" % [section, STAGE])))

func _biscuit_is_here() -> bool:
	return get_tree().get_nodes_in_group(&"biscuit").any(func(b: Node3D) -> bool: return b.global_position.distance_to(global_position) < 4.0)

func _on_talked_out() -> void:
	if person.section == &"measure":
		Game.measure(&"island")
		Game.measure(&"biscuit")
