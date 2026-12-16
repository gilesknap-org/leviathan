extends RefCounted

# Keep the new readings local to the solo playtest.
const CUES := {
	"FLIGHT LOG   /   We were following a distress call. Then the ground drew breath.":
		["HUMAN   /   The signal is coming from beyond those doors. See if we can get them open.","res://opening/landfall_00.ogg"],
	"ROBOT   /   I can feel her breathing through the floor.":
		["ROBOT   /   Feel that through your boots? The arch is part of the Leviathan.","res://opening/landfall_01.ogg"],
	"HUMAN   /   It moved. All that weight, and we barely touched it.":
		["HUMAN   /   The two of us, lifting a rib that size. Wait till I tell my sister.","res://opening/landfall_02.ogg"],
	"BIOSCAN   /   Something is feeding here.":
		["ROBOT   /   Something is feeding on the Leviathan. Look at the four red patches.","res://opening/landfall_03.ogg"],
	"ROBOT   /   Did you feel that too? She drew a breath, right under our feet.":
		["ROBOT   /   A full breath. The Leviathan can breathe freely again.","res://opening/landfall_04.ogg"],
	"ROBOT   /   She’s lost. Can we make her a light her family will see?":
		["ROBOT   /   See that little flier? She's lost her flock. Let's give her a light they can follow.","res://opening/landfall_05.ogg"],
	"HUMAN   /   My sister and I cut moons from old maps. We hung them in our window.":
		["HUMAN   /   My sister and I cut moons from old maps. We hung them in our window.","res://opening/landfall_06.ogg"],
	"HUMAN   /   My sister and I cut stars from old maps. Four points each.":
		["HUMAN   /   My sister and I cut stars from old maps. Four points each.","res://opening/landfall_07.ogg"],
	"ROBOT   /   Look back at the nests. She’s got company.":
		["ROBOT   /   There! More fliers. They're coming towards the light.","res://opening/landfall_08.ogg"],
	"ROBOT   /   If you lost me, how long would you look?":
		["ROBOT   /   If you lost me, how long would you look?","res://opening/landfall_09.ogg"],
	"HUMAN   /   Until I found you.":
		["HUMAN   /   Until I found you.","res://opening/landfall_10.ogg"],
	"ROBOT   /   There she goes.":
		["ROBOT   /   Look up. She's back with her family.","res://opening/landfall_11.ogg"],
}


# These lines share the campaign subtitles. Only solo uses this cast.
const READINGS := {
	"passage": {
		"ARCHIVE   /   Iri. I taught her to call my name when she was afraid. I never taught her when to stop.": "res://opening/archive.ogg",
	},
	"grove": {
		"DISTRESS BAND   /   Iri, can you hear me?   …   The call is coming from inside that egg.": "res://opening/cue_01.ogg",
		"FIELD TAG   /   Iri   ·   Keeper, field biology   ·   If you find my sunling, lead her home by light.": "res://opening/cue_02.ogg",
		"IRI   /   They grow a new heart every spring. This year something underneath kept the old one beating.": "res://opening/cue_03.ogg",
		"RECEIVER   /   A second signal. Below the canopy, moving against the pulse.": "res://opening/cue_04.ogg",
		"IRI   /   Day 6. Pitched my tent by the red tree. Woke up three kilometres offshore.": "res://opening/cue_05.ogg",
		"IRI   /   I let the little one go today. By dusk she was back with six others. They brought me fruit.": "res://opening/cue_06.ogg",
		"IRI   /   Someone cut into the bone long before we came. The wound has grown around the teeth.": "res://opening/cue_07.ogg",
		"IRI   /   If you can hear this, keep your hands off the teeth. One of them just turned.": "res://opening/cue_08.ogg",
	},
	"rain": {
		"ROBOT   /   I thought it was raining. Then a drop went up my sleeve.": "res://opening/rain_01.ogg",
		"HUMAN   /   She hung her washing out. She meant to be back by now.": "res://opening/rain_02.ogg",
		"ROBOT   /   Little stitches in the cuffs. Somebody’s let them out twice.": "res://opening/rain_03.ogg",
		"HUMAN   /   Look through the glass. Those little lights are swimming.": "res://opening/rain_04.ogg",
		"ROBOT   /   There. Two again.    HUMAN   /   You even matched the stripes.": "res://opening/rain_05.ogg",
		"ROBOT   /   I can see the soles of our shoes.    HUMAN   /   They can see us too.": "res://opening/rain_06.ogg",
	},
}

static func install(catalog: Dictionary) -> void:
	for cue in CUES.values():
		catalog.passage[cue[0]] = cue[1]
	for region in READINGS:
		if region not in catalog:
			catalog[region] = {}
		catalog[region].merge(READINGS[region],true)
