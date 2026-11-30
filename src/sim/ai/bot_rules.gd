class_name BotRules
extends Resource
## Values for the bots of the world map (ADR 0024). Loaded from data/rules/bot_rules.tres.
## Starting values, not balancing.

const DEFAULT_PATH: String = "res://data/rules/bot_rules.tres"

@export var difficulty_levels: Array[BotDifficultyLevel] = []
@export var profiles: Array[BotProfile] = []
## How many times a bot computes a battle on trial before it decides to attack.
@export_range(1, 50) var trial_battles: int = 6
## A bot keeps this many troops per city of its own at most; beyond that its cities stop
## training, so it has resources left for everything else.
@export_range(1, 20) var troops_per_city: int = 4
## How far a bot looks over water for where to sail, in turns of a ship's movement. Beyond
## that the search would cost more than the bot's turn may take on a phone.
@export_range(1, 20) var sail_turns: int = 4


static func load_default() -> BotRules:
	return load(DEFAULT_PATH) as BotRules


## The level with this id; the first one if the id is unknown, null if there are none.
func level(difficulty_id: StringName) -> BotDifficultyLevel:
	for candidate: BotDifficultyLevel in difficulty_levels:
		if candidate.id == difficulty_id:
			return candidate
	return difficulty_levels[0] if not difficulty_levels.is_empty() else null


## The bent of a bot in a match: fixed by the match's seed and the bot's id, so it is the
## same after loading a save. Does not use up the match's random stream.
func profile_of(state: GameState, player_id: int) -> BotProfile:
	if profiles.is_empty():
		return null
	return profiles[state.rng.derive("bot-profile:%d" % player_id).pick_index(profiles.size())]
