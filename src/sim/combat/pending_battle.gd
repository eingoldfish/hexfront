class_name PendingBattle
extends RefCounted
## A battle that has begun on the world map and waits for its result (ADR 0012).
##
## While GameState.pending_battle is set, the only legal command is BattleResolvedCommand.
## It is part of the save: a match saved in this state shows the choice between playing and
## computing again after loading. A half-played battle is never saved.

var attacker_army_id: int = 0
var defender_army_id: int = 0
## The defender's tile: where the battle takes place.
var hex: Vector2i = Vector2i.ZERO
## The tile the attacker stands on and attacks from, a neighbour of `hex`.
var origin_hex: Vector2i = Vector2i.ZERO
## Counts the battles of the match. Its random numbers are derived from it, so a battle
## never uses up the match's main random stream.
var number: int = 0


static func create(attacker: Army, defender: Army, battle_number: int) -> PendingBattle:
	var battle: PendingBattle = PendingBattle.new()
	battle.attacker_army_id = attacker.id
	battle.defender_army_id = defender.id
	battle.hex = defender.hex
	battle.origin_hex = attacker.hex
	battle.number = battle_number
	return battle


## The random stream of this battle, the same every time it is asked for.
func rng(state: GameState) -> GameRng:
	return state.rng.derive("battle:%d" % number)


func to_dict() -> Dictionary:
	return {
		"attacker_army_id": attacker_army_id,
		"defender_army_id": defender_army_id,
		"hex": [hex.x, hex.y],
		"origin_hex": [origin_hex.x, origin_hex.y],
		"number": number,
	}


static func is_valid_dict(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "attacker_army_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int(data, "defender_army_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_int_array(data, "origin_hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_int(data, "number", 1, DictCheck.MAX_SAFE_JSON_INT)
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> PendingBattle:
	var battle: PendingBattle = PendingBattle.new()
	battle.attacker_army_id = int(data["attacker_army_id"])
	battle.defender_army_id = int(data["defender_army_id"])
	var at: Array = data["hex"]
	battle.hex = Vector2i(int(at[0]), int(at[1]))
	var from: Array = data["origin_hex"]
	battle.origin_hex = Vector2i(int(from[0]), int(from[1]))
	battle.number = int(data["number"])
	return battle


## True if a human owns one of the two armies. Such a battle waits for that player's choice
## between playing and computing; a battle among bots is always computed (ADR 0012).
func involves_human(state: GameState) -> bool:
	for army_id: int in [attacker_army_id, defender_army_id]:
		var army: Army = state.find_army(army_id)
		var owner: PlayerState = state.find_player(army.owner_id) if army != null else null
		if owner != null and not owner.is_bot:
			return true
	return false


## True if the battle fits the armies of `state`: both exist, belong to different players
## and stand where the battle says, next to each other.
func matches(state: GameState) -> bool:
	var attacker: Army = state.find_army(attacker_army_id)
	var defender: Army = state.find_army(defender_army_id)
	if attacker == null or defender == null or attacker.owner_id == defender.owner_id:
		return false
	return attacker.hex == origin_hex and defender.hex == hex and HexMath.distance(origin_hex, hex) == 1
