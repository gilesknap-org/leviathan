class_name People
# The five who are left, what can be brought back for them, and the flags that remember it.
#   saved_<who>   keep_<thing>   chat_<who>_<stage> how many conversations have been had

const NAMES := {
	&"olwen": "Olwen", &"kit": "Kit", &"lamb": "Mr Lamb", &"dobbs": "Mr Dobbs", &"anselm": "Anselm", &"tully": "Tully",
}
## Found at the Kettle from the first; the others have to be rescued.
const ALWAYS: Array[StringName] = [&"olwen", &"kit", &"lamb"]
const RESCUED: Array[StringName] = [&"dobbs", &"anselm"]
## thing: what it is called when it is picked up.
const KEEPSAKES := {
	&"record": "Jukebox record", &"darts": "Box of darts", &"sourdough": "Sourdough jar", &"wool": "Basket of wool",
	&"dominoes": "Box of dominoes", &"stamp": "Rubber stamp", &"kite": "Kit's kite", &"photo": "Photograph of the crew",
}

static func saved(who: StringName) -> bool:
	return who in ALWAYS or bool(Game.flag("saved_" + who))

## Call when someone has been got out of trouble.
static func save_person(who: StringName) -> void:
	if saved(who):
		return
	Game.set_flag("saved_" + who)
	Game.toast.emit("%s is safe. Look in at the Kettle." % NAMES[who], &"saved")
	Sfx.play(&"objective")

static func kept(thing: StringName) -> bool:
	return bool(Game.flag("keep_" + thing))

static func keepsakes_found() -> int:
	return KEEPSAKES.keys().reduce(func(n: int, id: StringName) -> int: return n + int(kept(id)), 0)

## Which part of the script applies here: the level says so with a `chatter_stage` property.
static func stage() -> StringName:
	var level := Game.level
	return level.get("chatter_stage") if is_instance_valid(level) and level.get("chatter_stage") else &"k1"

static func conversations(who: StringName, stage_: StringName) -> Array:
	return Story.script_data.get("chatter", {}).get(String(who), {}).get(String(stage_), [])

static func find(tree: SceneTree, who: StringName) -> Survivor:
	for s: Survivor in tree.get_nodes_in_group(&"survivor"):
		if s.who == who and s.is_visible_in_tree():
			return s
	return null

static var _lines := {}

## The script entry of a cutscene line, or {}.
static func scene_line(id: StringName) -> Dictionary:
	if _lines.is_empty():
		for scene: Array in Story.script_data.get("cutscenes", {}).values():
			for line: Dictionary in scene:
				_lines[line.get("id", "")] = line
	return _lines.get(String(id), {})
