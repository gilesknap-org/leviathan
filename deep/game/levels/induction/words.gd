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
	door = "Take one handle each and hold {interact}.",
	clip = "Look at your partner. Tap {grapple} to clip the Line between you.",
	brace = "Tap {crouch} to plant your feet and hold the Line.",
	reel = "Feet planted, push forward to let the Line out and pull back to haul it in.",
	hang = "Lean to swing. Hold {grapple} to climb, {crouch} to slip down.",
	ring = "Tap {grapple} to clip the Line to the ring.",
	unclip = "To unclip, look away and tap {grapple}.",
	fork = "Press {melee} to strike your fork.",
	trade = "Stand close, face each other and both hold {interact} to trade forks.",
}


static func said() -> Dictionary:
	var out := {}
	for id: String in SAID:
		out["ind_" + id] = {who = "loudspeaker", label = "LOUDSPEAKER", text = SAID[id]}
	return out
