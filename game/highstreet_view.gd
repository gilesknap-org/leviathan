extends "res://city_view.gd"

const TRIM := ["Rise","Level","Fall"]

func _init() -> void:
	voices = [
		"HUMAN   /   That’s the library. Those are roofs. How deep is this water?",
		"ROBOT   /   Fish in the attic! The whole garden is pulling at its lines.",
		"HUMAN   /   See the kite up there? Its string goes down into the street.",
		"ROBOT   /   The stair goes down three floors. I can see the lamps still burning.",
		"The pump house trembles. Through the door comes the sound of paper tearing."]
	pages = [
		"IRI   /   The librarians used to lend out the rooftop. On clear nights they lent us the sky.",
		"IRI   /   They put every fruit tree on one raft. The fish came of their own accord.",
		"IRI   /   My sister pinned our washing to the rigging. Nobody had clean shirts the day it rained."]

func help(tier: int) -> String:
	if not data.stage:
		if tier==1:
			return "Where do the brass lines stop? Look across the water at both green hooks."
		if tier==2:
			return "The heavy winches swing the stripe. Only Robot can take the laundry walk to the far edge."
		if data.swinging:
			return "Let the stripe settle. Robot, follow the laundry round to its far end."
		if data.angle:
			return "Robot, hook the stripe at the "+("library" if data.angle<0 else "pump")+" end of the far roof."
		return "Human, take the left amber winch. Robot, walk left along the laundry to the library hook."
	if data.stage>=2:
		return ["Which roof just came within reach?", "The garden is a walkway now.",
			"Cross the garden at its stern, then turn right through the brass hoop to the pump."][tier-1]
	if tier==1:
		return "Watch both ends of the garden. Where does the spray carry it?"
	if tier==2:
		return "Human pulls east or west. Robot sets the drift under the low pipe. Going west reverses that drift."
	if data.clock:
		return "Let the sail settle before taking another line."
	if positions[0].y>13.5:
		return "Human, cross the striped cloth and find the two winches beside the library."
	var action := data.plan()
	if data.helm!=action.y:
		return "Robot, set "+TRIM[action.y+1]+" at the "+["left","middle","right"][action.y+1]+" grip under the pipe, facing the water."
	return "Human, pull "+("east at the right" if action.x>0 else "west at the left")+" library winch once."

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.victory:
		return ""
	var p := players[role]
	var use := "[ %s ]   " % key
	if data.recording(p)>=0:
		return use+"Listen to Iri"
	var side: int = data.handle(p,role)
	if side==City.REST:
		return ""
	if not data.stage:
		if data.swinging:
			return "Awning swinging"
		if role:
			return use+"Hook the corner" if data.angle==side else "Empty hook"
		return "Line taut" if data.angle==side else use+"Swing towards "+("the library" if side<0 else "the pump")
	if data.clock:
		return "Sail full"
	if role:
		return ("Tied   /   " if data.helm==side else use+"Tie   /   ")+TRIM[side+1]
	if data.helm==City.REST:
		return "Bridle loose"
	if data.blocked*side>0:
		return "Line taut   /   Hull would touch"
	return use+"Haul "+("east" if side>0 else "west")
