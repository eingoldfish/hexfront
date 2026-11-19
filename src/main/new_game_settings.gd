class_name NewGameSettings
extends RefCounted
## What the player chose for a new match (ADR 0023, question D).

var map_size: MapSizePreset
var bot_count: int = 1
var game_mode: StringName = GameMode.CLASSIC
var difficulty: StringName = Difficulty.NORMAL
## What the player typed as seed; empty for a random one.
var seed_text: String = ""


## How many bots a map of this size can take: one player is the human.
static func min_bots(size: MapSizePreset) -> int:
	return maxi(size.min_players - 1, 1)


static func max_bots(size: MapSizePreset) -> int:
	return maxi(size.max_players - 1, min_bots(size))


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
