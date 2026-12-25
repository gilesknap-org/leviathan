class_name Tuning
# Every difficulty number in one place. `value(key)` reads the current difficulty;
# `value(key, id)` lets an enemy override it.

enum { STORY, STANDARD, NIGHTMARE }

const NAMES: Array[String] = ["Story", "Standard", "Nightmare"]
const BLURBS: Array[String] = [
	"More ammunition. Things still bite, but it hurts less.",
	"Enemies hit hard. Keep an injector handy.",
	"Less ammunition. Faster enemies with a harder bite.",
]

const BASE: Array[Dictionary] = [
	{
		enemy_damage = 0.55, enemy_health = 0.8, player_damage = 1.15, windup = 1.3, cooldown = 1.5,
		speed = 0.9, reaction = 0.7, melee_tokens = 1, ranged_tokens = 1, attack_gap = 1.1, stagger = 0.75,
		lead = 0.3, flank = 0.3, sight = 0.85, release_chance = 0.2, injector_heal = 60.0,
		ammo_pickup = 1.4, clean_kill_ammo = 4, grace_health = 25.0,
	},
	{
		enemy_damage = 1.75, enemy_health = 1.0, player_damage = 1.0, windup = 0.95, cooldown = 0.85,
		speed = 1.0, reaction = 0.3, melee_tokens = 2, ranged_tokens = 2, attack_gap = 0.15, stagger = 1.0,
		lead = 0.9, flank = 0.75, sight = 1.0, release_chance = 0.45, injector_heal = 45.0,
		ammo_pickup = 1.0, clean_kill_ammo = 3, grace_health = 12.0,
	},
	{
		enemy_damage = 2.0, enemy_health = 1.15, player_damage = 1.0, windup = 0.82, cooldown = 0.65,
		speed = 1.1, reaction = 0.22, melee_tokens = 2, ranged_tokens = 3, attack_gap = 0.1, stagger = 1.25,
		lead = 1.0, flank = 0.9, sight = 1.2, release_chance = 0.7, injector_heal = 40.0,
		ammo_pickup = 0.7, clean_kill_ammo = 2, grace_health = 0.0,
	},
]

# Per enemy, per difficulty: [story, standard, nightmare].
const PER_ENEMY := {
	skitter = {leap_cooldown = [4.0, 1.6, 1.1], dart = [0.25, 0.55, 0.8], light_fear = [1.0, 0.8, 0.5], climb = [0.3, 0.6, 0.8]},
	host = {sprint_range = [7.0, 13.0, 18.0], sprint_time = [1.4, 2.4, 3.5], sprint_rest = [3.5, 1.5, 0.8]},
	spitter = {spit_cooldown = [5.0, 3.2, 2.2], volley = [1, 1, 2]},
	stalker = {enemy_damage = [0.55, 1.45, 2.0], feints = [0.6, 0.3, 0.25], memory = [4.0, 7.0, 11.0], retreat_time = [6.0, 3.5, 2.5], press = [0.2, 0.65, 0.95]},
	warden = {enemy_damage = [0.55, 1.45, 2.0], charge_cooldown = [8.0, 5.5, 4.0], armour = [0.3, 0.15, 0.1]},
	foreman = {summon = [1, 2, 3], vent_time = [5.0, 3.6, 2.6]},
}

static var difficulty := STANDARD

static func value(key: StringName, id: StringName = &"") -> float:
	if id and PER_ENEMY.has(id) and PER_ENEMY[id].has(key):
		return PER_ENEMY[id][key][difficulty]
	return BASE[difficulty].get(key, 1.0)
