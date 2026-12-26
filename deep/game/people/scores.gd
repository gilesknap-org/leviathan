class_name Scores
# The board in the Kettle. Any level may write to it: Scores.post(&"golf", 31).
# Kept in the flag "scores", so it is saved with everything else.

## What each game is called on the board, whether fewer is better, and what there is to beat.
const GAMES := {
	&"darts": {title = "Three darts", low = false, who = "Olwen", mark = 57},
	&"dominoes": {title = "Dominoes (wins)", low = false, who = "Mr Lamb", mark = 212},
	&"gallery": {title = "Shooting gallery", low = false, who = "Hogg", mark = 1850},
	&"golf": {title = "Nine Holes", low = true, who = "Petrie", mark = 34},
	&"strength": {title = "Test your strength", low = false, who = "Anselm", mark = 100},
}

## Record a result. Returns true when it is the player's best so far.
static func post(game: StringName, value: int) -> bool:
	if Coop.guest:
		# One board for both, and the host keeps it
		Coop.tale.post(game, value)
	var all: Dictionary = (Game.flags.get("scores", {}) as Dictionary).duplicate(true)
	var before: Variant = all.get(String(game))
	var low: bool = GAMES.get(game, {}).get("low", false)
	if before != null and (int(before) <= value if low else int(before) >= value):
		return false
	all[String(game)] = value
	Game.set_flag(&"scores", all)
	return true

static func best(game: StringName) -> int:
	var mine := int((Game.flags.get("scores", {}) as Dictionary).get(String(game), -1))
	# Halden Heights keeps its own, one flag to a game.
	var there: Variant = Game.flag("score_" + game)
	if there is float or there is int:
		mine = int(there) if mine < 0 else (mini(mine, int(there)) if GAMES.get(game, {}).get("low", false) else maxi(mine, int(there)))
	return mine

static func beaten(game: StringName) -> bool:
	var mine := best(game)
	if mine < 0 or not GAMES.has(game):
		return false
	return mine < int(GAMES[game].mark) if GAMES[game].low else mine > int(GAMES[game].mark)

## [title, who, value, is yours] in board order.
static func rows() -> Array[Array]:
	var out: Array[Array] = []
	for id: StringName in GAMES:
		var g: Dictionary = GAMES[id]
		var mine := best(id)
		out.append([g.title, g.who, int(g.mark), mine])
	return out
