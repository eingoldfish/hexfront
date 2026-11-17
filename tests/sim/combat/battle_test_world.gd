class_name BattleTestWorld
extends RefCounted
## A small hand-made world for battle tests: grassland everywhere, two players who know the
## whole map, armies placed where a test needs them.

const RADIUS: int = 5
const ME: int = 1
const OTHER: int = 2


static func state(seed_value: int = 1, rules: GameRules = null) -> GameState:
	var result: GameState = GameState.new(rules)
	result.rng = GameRng.new(seed_value)
	result.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	result.map = HexMap.create(RADIUS, result.rules.terrain)
	for hex: Vector2i in result.map.all_hexes():
		result.map.set_climate(hex, &"grassland")
	FogOfWar.reveal_all(result, ME)
	FogOfWar.reveal_all(result, OTHER)
	return result


static func army(in_state: GameState, owner: int, hex: Vector2i, type_ids: Array) -> Army:
	var typed: Array[StringName] = []
	typed.assign(type_ids)
	return in_state.add_army(owner, hex, typed)


## Two armies next to each other with the battle between them already begun.
static func with_battle(seed_value: int, attacker_types: Array, defender_types: Array, rules: GameRules = null) -> GameState:
	var result: GameState = state(seed_value, rules)
	var attacker: Army = army(result, ME, Vector2i.ZERO, attacker_types)
	army(result, OTHER, Vector2i(1, 0), defender_types)
	AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(result)
	return result
