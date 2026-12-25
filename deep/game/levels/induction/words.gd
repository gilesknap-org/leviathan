class_name InductionWords
# Every line the course says or shows, in one place. Read by a person first: deep/docs/levels/induction.md.

const OBJECTIVE := "Pass the induction together"

## The loudspeaker. One line on the way into each stretch, at most.
const SAID := {
	"arrivals": "Welcome to your induction. It is compulsory, and you will enjoy it.",
	"2": "Room one: speaking to a colleague. Please allow extra time.",
	"line": "Please take one Line between two. Budgets are what they are.",
	"1": "This window was last cleaned by a pair. We still have one of the buckets.",
	"3": "The water in here is perfectly safe. So is the electricity.",
	"5": "You have both been weighed. We have agreed not to say.",
	"4": "The crane has passed its inspection. The inspector is resting.",
	"6": "Swinging on company equipment is forbidden. Please swing.",
	"7": "After you. No, after you.",
	"forks": "Tuning forks are for testing damp. The damp has come on a great deal.",
	"8": "Mind the floor. It is mostly damp.",
	"9": "Whistling underground is bad luck. Forks have not been ruled on.",
	"10": "You must finish together. Nobody has ever come first.",
	"end": "Smile for the photograph. Your certificate expired this morning.",
}

## Controls, shown once each when they first matter.
const COACH := {
	door = "Take a handle each and both hold {interact}.",
	clip = "Look at your partner and tap {grapple} to clip on.",
	brace = "Press {crouch} on the ground to brace.",
	reel = "Braced, pull back to haul in and push forward to let out.",
	hang = "Lean to swing. Hold {grapple} to climb, {crouch} to slip down.",
	ring = "Aim at a ring and tap {grapple} to clip on.",
	unclip = "Aim clear and tap {grapple} to unclip.",
	fork = "Aim at a frill and press {melee} to strike your fork.",
	trade = "Face each other and both hold {interact} to swap forks.",
}

## Over the camera at the end.
const BANNER := "WELL DONE BOTH"

## The last screen.
const CERTIFICATE := {
	company = "HALDEN DEEP",
	title = "Certificate of Induction",
	who = "This is to certify that",
	names = "Marlow and Moss",
	what = "have been inducted, together, as is compulsory",
	time = "Time taken",
	fell = "Falls, %s",
	valid = "Valid until this morning",
}
const GO_ON := "Go on"

static func said() -> Dictionary:
	var out := {}
	for id: String in SAID:
		out["ind_" + id] = {who = "loudspeaker", label = "LOUDSPEAKER", text = SAID[id]}
	return out
