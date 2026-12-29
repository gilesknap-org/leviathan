extends SceneTree
# LATER. Read the real scene wave exports without instantiating either level.
var errors:=0
var slots:={}

func _init() -> void:
	run.call_deferred()

func require_slot(level: String, path: String, trade: String) -> void:
	var looks: Script=load("res://enemies/creature_looks.gd")
	var choice: int=looks.choose(&"host",level,path)
	var name: String=looks.label(&"host",choice)
	if not name.begins_with(trade) or choice<11:
		print("BAD ",level," ",path," ",name)
		errors+=1
	slots[name]=true

func inspect(level: String, rooms: Array, trade: String, counts: Array) -> void:
	var scene: PackedScene=load("res://levels/%s/%s.tscn"%[level,level])
	var state:=scene.get_state()
	var scaling: Script=load("res://coop/scaling.gd")
	var encounters: Script=load("res://core/level/encounter_zone.gd")
	var actual:=[0,0]
	for node in state.get_node_count():
		var path:=String(state.get_node_path(node)).trim_prefix("./")
		if path.ends_with("RigFight") or path.ends_with("FightSeparator"):
			print("LATER checking ",path)
		if path=="Play/RigFight/Host0":
			require_slot(level,path,trade)
			actual[0]+=1
			actual[1]+=1
		if not path in rooms:
			continue
		for j in state.get_node_property_count(node):
			if state.get_node_property_name(node,j)!=&"waves":
				continue
			var waves: PackedStringArray=state.get_node_property_value(node,j)
			for k in waves.size():
				var ids: Array[StringName]=encounters.parse(waves[k])
				for pair in 2:
					var crew: Array[StringName]=scaling.wave(ids,null) if pair else ids
					var n:=0
					for id in crew:
						if id==&"host":
							n+=1
							actual[pair]+=1
							require_slot(level,"%s/wave/%d/%d"%[path,k+1,n],trade)
	print("LATER ",trade," solo and pair ",actual)
	if actual!=counts:
		errors+=1

func run() -> void:
	await process_frame
	inspect("topside",["Play/RigFight"],"storm",[4,6])
	inspect("l5_engine",["Play/FightSeparator","Play/FightSeparatorBack"],"stamp",[10,14])
	if slots.size()!=14:
		errors+=1
	print("LATER unique trades ",slots.size()," errors ",errors)
	await load("res://tests/tidy.gd").up(self)
	quit(1 if errors else 0)
