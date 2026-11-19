class_name ArmySplit
extends RefCounted
## Rules for moving some troops of an army on their own (ADR 0020, questions F and G): to a
## free tile they become a new army, onto an own army they join it. With all troops of an
## army that is a merger. The command validates with these functions and the view asks them
## which tiles to mark, so both always agree.
##
## Only whole troops move: the troop a city trains is the smallest piece.


## True if `indices` name troops of the army: at least one, each once, all in range.
static func is_selection(army: Army, indices: Array[int]) -> bool:
	if indices.is_empty():
		return false
	var seen: Dictionary[int, bool] = {}
	for index: int in indices:
		if index < 0 or index >= army.units.size() or seen.has(index):
			return false
		seen[index] = true
	return true


## The selected troops as an army of their own for planning: it stands where the army
## stands and has its own troops' movement, less what the army has already used this turn.
## It carries the army's id, so the army's own tile does not block it. Never part of the
## state.
static func detachment(state: GameState, army: Army, indices: Array[int]) -> Army:
	var part: Army = Army.new()
	part.id = army.id
	part.owner_id = army.owner_id
	part.hex = army.hex
	for index: int in indices:
		part.units.append(army.units[index])
	# What the army has used up this turn its troops have used up too. Riders in an army that
	# has not moved yet can ride their full distance, not just as far as the guns beside them.
	var spent: int = maxi(army.movement_points(state.rules.units) - army.movement_left, 0)
	part.movement_left = maxi(part.movement_points(state.rules.units) - spent, 0)
	return part


## How the selected troops get to `target` this turn, or null if they cannot. The target is
## a free tile they can reach, or an own army with room for them.
static func plan(state: GameState, army: Army, indices: Array[int], target: Vector2i) -> MovePlan:
	if army.is_militia or not is_selection(army, indices) or target == army.hex:
		return null
	# One army, one ship: nothing is split or merged at sea or across the shore.
	if SeaTravel.is_at_sea(state, army) or SeaTravel.is_water(state, target):
		return null
	var part: Army = detachment(state, army, indices)
	var host: Army = state.army_at(target)
	if host == null:
		# All troops to a free tile is an ordinary move, not a split.
		if indices.size() == army.units.size():
			return null
		return ArmyMovement.plan(state, part, target)
	if host.owner_id != army.owner_id or host.is_militia:
		return null
	if host.units.size() + indices.size() > Research.max_units_per_army(state, army.owner_id):
		return null
	return ArmyMovement.plan_onto(state, part, target)


## Free tiles the selected troops can move to as a new army this turn.
static func reachable(state: GameState, army: Army, indices: Array[int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if army.is_militia or not is_selection(army, indices) or indices.size() == army.units.size():
		return result
	if SeaTravel.is_at_sea(state, army):
		return result
	for hex: Vector2i in ArmyMovement.reachable(state, detachment(state, army, indices)):
		# From a harbour the whole army could board; a part of it cannot.
		if not SeaTravel.is_water(state, hex):
			result.append(hex)
	return result


## Tiles of own armies the selected troops can join this turn.
static func joinable(state: GameState, army: Army, indices: Array[int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# Every step costs at least one point: an army farther away than the fastest troop has
	# points needs no search.
	var reach: int = 0
	for unit: Unit in army.units:
		reach = maxi(reach, state.rules.units.find(unit.type_id).movement_points)
	for other: Army in state.armies_of(army.owner_id):
		if other.id == army.id or HexMath.distance(army.hex, other.hex) > reach:
			continue
		if plan(state, army, indices, other.hex) != null:
			result.append(other.hex)
	return result


## Every index of the army's troops: the selection that stands for the whole army.
static func all_indices(army: Army) -> Array[int]:
	var indices: Array[int] = []
	indices.assign(range(army.units.size()))
	return indices
