extends "res://city_view.gd"

const STEER := ["Port","Straight","Starboard"]

func _init() -> void:
	voices = [
		"ROBOT   /   The lamps are out of the water. All the way to the square.",
		"HUMAN   /   Our garden landed on its wheels. The canal is still full.",
		"ROBOT   /   The kite! Two girls are holding it. The tall one has a whistle.",
		"HUMAN   /   The keel is on the slip. Both of us off, now.",
		"The little trees dip, then right themselves. A school of gold follows them out of the city."]
	pages = [
		"IRI   /   I thought the tide would take the chalk off the walls.",
		"IRI   /   We learnt to turn here. A broken window cost us a whole summer of sweeping.",
		"IRI   /   She drew me taller. She said I’d grow into it."]

func help(tier: int) -> String:
	if not data.stage:
		return ["Can you see the old waterline?", "Follow the spiral to the garden’s wheels.",
			"Descend the whole spiral. Both walk along the short pier to the stern."][tier-1]
	if data.stage==3:
		return ["What’s still on the trolley?", "The launch ways are waiting for the deck to clear.",
			"Both step onto the wooden quay along the starboard side, to the right facing the canal."][tier-1]
	if tier==1:
		return "The bow looks clear. What space does the stern need?"
	if tier==2:
		return "Rear steering swings the stern wide. Reverse with the same setting to undo a turn. Aim the bow west."
	if data.clock:
		if not data.helm and not data.brake:
			return "Either of you can brake at the next paving joint. Otherwise the trolley stops at the first turn."
		return "Wait for the wheels to settle."
	var action := data.plan()
	if data.helm!=action.y or data.handle(positions[1],1)==City.REST:
		return "Robot, go under the deck to the "+["bow","middle","stern"][action.y+1]+" pair of lines. Set "+STEER[action.y+1]+"."
	return "Human, face the bow from the rear platform. Use the "+("left bar to push." if action.x>0 else "right bar to reverse.")

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.victory or data.launch:
		return ""
	var use := "[ %s ]   " % key
	if data.clock:
		if data.helm:
			return "Turning   /   "+STEER[data.helm+1]
		if data.brake:
			return "Braking   /   Stopping at the next joint"
		return use+"Brake   /   Either rider can stop the trolley"
	var p := players[role]
	var side: int = data.handle(p,role)
	if side==City.REST:
		return use+"Listen to Iri" if data.recording(p)>=0 else ""
	if role:
		return ("Locked   /   " if side==data.helm else use+"Steer   /   ")+STEER[side+1]
	if data.handle(players[1],1)==City.REST:
		return "Steering bay empty"
	if data.helm==City.REST:
		return "Wheels loose"
	if data.blocked*side>0:
		return "Brake caught   /   No clearance"
	return use+("Push" if side>0 else "Reverse")
