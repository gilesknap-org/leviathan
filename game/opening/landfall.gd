extends RefCounted

# Keep the new readings local to the solo playtest.
const CUES := {
	"FLIGHT LOG   /   We were following a distress call. Then the ground drew breath.":
		["HUMAN   /   The signal is coming from beyond those doors. See if we can get them open.","res://opening/landfall_00.ogg"],
	"ROBOT   /   I can feel her breathing through the floor.":
		["ROBOT   /   Feel that through your boots? The arch is part of the leviathan.","res://opening/landfall_01.ogg"],
	"HUMAN   /   It moved. All that weight, and we barely touched it.":
		["HUMAN   /   The two of us, lifting a rib that size. Wait till I tell my sister.","res://opening/landfall_02.ogg"],
	"BIOSCAN   /   Something is feeding here.":
		["ROBOT   /   Something is feeding on the leviathan. Look at the four red patches.","res://opening/landfall_03.ogg"],
	"ROBOT   /   Did you feel that too? She drew a breath, right under our feet.":
		["ROBOT   /   A full breath. The leviathan can breathe freely again.","res://opening/landfall_04.ogg"],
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
