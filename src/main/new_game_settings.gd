class_name NewGameSettings
extends RefCounted
## What the player chose for a new match (ADR 0023, question D).

## How far the land reaches (ADR 0025); the open sea around it comes on top.
var land_radius: int = 0
## A MapType id; empty for the default one.
var map_type: StringName = &""
var bot_count: int = 1
var game_mode: StringName = GameMode.CLASSIC
var difficulty: StringName = Difficulty.NORMAL
## What the player typed as seed; empty for a random one.
var seed_text: String = ""


## Every match has at least one bot.
static func min_bots() -> int:
	return 1


## How many bots a map with land of this radius can take: one player is the human.
static func max_bots(land_radius: int, map_gen: MapGenSettings) -> int:
	return maxi(map_gen.max_players(land_radius) - 1, min_bots())


## True if the player gave a seed that can be used as it is.
func has_own_seed() -> bool:
	return seed_text.strip_edges().is_valid_int()


## The seed of the match: the player's own if they gave a number, else `random_seed`. Text
## that is no number counts as none; the same text would otherwise have to give the same
## map on every device, which a hash of it could not promise across versions.
func seed_or(random_seed: int) -> int:
	return seed_text.strip_edges().to_int() if has_own_seed() else random_seed


## The players of the match: the human first, then the bots.
func players() -> Array[PlayerState]:
	var result: Array[PlayerState] = [PlayerState.create(1, "Spieler", false)]
	for i: int in bot_count:
		result.append(PlayerState.create(2 + i, "Bot %s" % char(65 + i), true))
	return result
