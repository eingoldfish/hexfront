class_name RangedStrike
extends RefCounted
## Ranged weapons outside the battle view (ADR 0028): an army with guns fires on the world map
## at an enemy army a few tiles away, or supports a battle nearby. Each army's guns fire once
## per round. The result is computed at once.
##
## Every gun of every troop that has a ranged weapon fires one shot. It hits with the accuracy
## of the troop's attack in battle, lowered by the target's cover like in the computed battle
## (ADR 0015, A3). A hit kills one figure of a random troop of the target, more against some
## kinds of troops (UnitType.ranged_strike_kills).


## True if the army has at least one troop with a ranged weapon.
static func has_guns(army: Army, units: UnitCatalog) -> bool:
	return army.units.any(func(unit: Unit) -> bool: return units.find(unit.type_id).has_ranged_strike())


## How far the army's farthest-reaching ranged weapon fires, in tiles; 0 if it has none.
static func range_of(army: Army, units: UnitCatalog) -> int:
	var reach: int = 0
	for unit: Unit in army.units:
		var type: UnitType = units.find(unit.type_id)
		if type.has_ranged_strike():
			reach = maxi(reach, type.ranged_strike_range)
	return reach


## True if the army's guns have not fired yet this round.
static func is_loaded(state: GameState, army: Army) -> bool:
	return army.fired_in_round < state.turn


## True if the army may fire on the map now: it has guns that have not fired this round, it
## has not moved this turn (firing and moving exclude each other, ADR 0028, D) and it is on
## land. Whose turn it is, the command checks.
static func can_bombard(state: GameState, army: Army) -> bool:
	return (
		not army.is_militia and has_guns(army, state.rules.units) and is_loaded(state, army)
		and army.has_full_movement(state.rules.units) and not SeaTravel.is_at_sea(state, army)
	)


## True if `target` is an army the owner of `shooter` may fire at: someone else's, on land.
## Peace and alliances (ADR 0026) will narrow this down.
static func is_enemy(state: GameState, shooter: Army, target: Army) -> bool:
	return target.owner_id != shooter.owner_id and not target.is_militia and not SeaTravel.is_at_sea(state, target)


## The tiles of enemy armies the army can fire at now: in range of its guns and in sight of
## its owner.
static func targets(state: GameState, army: Army) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not can_bombard(state, army):
		return result
	var reach: int = range_of(army, state.rules.units)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(state, army.owner_id)
	for other: Army in state.armies:
		if visible.has(other.hex) and HexMath.distance(army.hex, other.hex) <= reach and is_enemy(state, army, other):
			result.append(other.hex)
	return result


## The figures each troop of `target` has left after the guns of `shooter` fire at it once.
## Changes nothing in the state. `cover_percent` is the target's protection by terrain.
## Only troops whose range reaches `distance` fire.
static func fire(
	shooter: Army, target: Army, distance: int, cover_percent: int, units: UnitCatalog, rng: GameRng
) -> Array[int]:
	var left: Array[int] = []
	for unit: Unit in target.units:
		left.append(unit.figures)
	for unit: Unit in shooter.units:
		var type: UnitType = units.find(unit.type_id)
		if not type.has_ranged_strike() or type.ranged_strike_range < distance:
			continue
		@warning_ignore("integer_division")
		var chance: int = type.ranged_strike_accuracy() * 100 / (100 + maxi(cover_percent, 0))
		for _gun: int in unit.figures:
			# One roll per gun, drawn even when nothing is left to hit, so the stream of random
			# numbers does not depend on who is still standing.
			var hit: bool = rng.range_int(1, 100) <= chance
			var standing: Array[int] = []
			for i: int in left.size():
				if left[i] > 0:
					standing.append(i)
			if not hit or standing.is_empty():
				continue
			var victim: int = standing[rng.pick_index(standing.size())]
			var tags: Array[StringName] = units.find(target.units[victim].type_id).battle.tags
			left[victim] = maxi(left[victim] - type.ranged_strike_kills_against(tags), 0)
	return left


## The target's protection on its tile: terrain, and a city's fortifications for whoever
## stands in it, the same as for a defender in the computed battle.
static func cover_percent(state: GameState, from: Vector2i, hex: Vector2i) -> int:
	var cover: int = AutoResolve.defender_bonus_percent(state.map, from, hex)
	var city: City = state.city_at(hex)
	if city != null:
		cover += state.rules.city.defense_bonus_percent_of(city)
	return cover


## The armies of `owner_id` whose guns can support a battle on `hex` (ADR 0028, G): in range,
## not fired this round, on land. Armies of the player whose turn it is must also not have
## moved, since firing and moving exclude each other. `except` are the armies fighting.
static func supporters(state: GameState, owner_id: int, hex: Vector2i, except: Array[int]) -> Array[int]:
	var result: Array[int] = []
	if owner_id == City.NO_OWNER:
		return result
	var in_turn: bool = not state.players.is_empty() and state.current_player().id == owner_id
	for army: Army in state.armies_of(owner_id):
		if except.has(army.id) or army.is_militia or not has_guns(army, state.rules.units):
			continue
		if not is_loaded(state, army) or SeaTravel.is_at_sea(state, army):
			continue
		if in_turn and not army.has_full_movement(state.rules.units):
			continue
		if HexMath.distance(army.hex, hex) <= range_of(army, state.rules.units):
			result.append(army.id)
	return result


## Marks the army's guns as fired this round. In its owner's own turn this also ends its
## move.
static func mark_fired(state: GameState, army: Army) -> void:
	army.fired_in_round = state.turn
	if not state.players.is_empty() and state.current_player().id == army.owner_id:
		army.movement_left = 0
