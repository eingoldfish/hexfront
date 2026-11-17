class_name ArmyMovement
extends RefCounted
## Movement rules for armies (ADR 0005), in one place: the move command validates with them
## and the view asks them which tiles to highlight, so both always agree.
##
## - Terrain costs come from HexMap.land_move_cost (water, high mountains and mountains
##   without the ability are impassable).
## - Other armies block a tile; moving onto an enemy (battle) follows in Phase 2.
## - An army with full movement points may always step onto one passable neighbour, even if
##   that costs more than it has. Without this, mountains (cost 6) would be out of reach for
##   mountain units with 4 points; this way they cross them slowly, one tile per turn.
## - The target must be explored by the army's owner (ADR 0007). Otherwise the move
##   highlight would reveal what lies under the fog, and bots could aim at unknown land.


## Pathfinder step cost for this army in the current state.
static func step_cost(state: GameState, army: Army) -> Callable:
	var climbs: bool = army.can_enter_mountains(UnitCatalog.load_default())
	return func(from: Vector2i, to: Vector2i) -> int:
		if state.army_at(to) != null:
			return HexPathfinder.IMPASSABLE
		return state.map.land_move_cost(from, to, climbs)


## How the army gets to `target` this turn, or null if it cannot.
##
## The one place that decides whether a move is legal and what it costs: the move command
## validates and applies with it, and reachable() marks exactly the tiles this accepts.
static func plan(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if target == army.hex or army.movement_left <= 0:
		return null
	if not FogOfWar.is_explored(state, army.owner_id, target):
		return null
	var cost_of: Callable = step_cost(state, army)
	var path: Array[Vector2i] = HexPathfinder.find_path(army.hex, target, cost_of)
	if not path.is_empty():
		var cost: int = 0
		for i: int in range(1, path.size()):
			cost += cost_of.call(path[i - 1], path[i])
		if cost <= army.movement_left:
			return MovePlan.create(path, army.movement_left - cost)
	if _has_full_movement(army) and _is_passable_step(army, target, cost_of):
		# The single step uses up everything. It goes straight to the neighbour: the cheapest
		# route may be a detour (over a road), which was just found to be too expensive.
		return MovePlan.create([army.hex, target] as Array[Vector2i], 0)
	return null


## True if the army can reach `target` this turn.
static func can_reach(state: GameState, army: Army, target: Vector2i) -> bool:
	return plan(state, army, target) != null


## Every tile the army can reach this turn, mapped to the movement left after getting there.
## Agrees with plan() tile by tile (tested), but needs one search instead of one per tile.
static func reachable(state: GameState, army: Army) -> Dictionary[Vector2i, int]:
	var result: Dictionary[Vector2i, int] = {}
	if army.movement_left <= 0:
		return result
	var cost_of: Callable = step_cost(state, army)
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(army.hex, army.movement_left, cost_of)
	for hex: Vector2i in costs:
		if hex != army.hex and FogOfWar.is_explored(state, army.owner_id, hex):
			result[hex] = army.movement_left - costs[hex]
	if _has_full_movement(army):
		for n: Vector2i in HexMath.neighbors(army.hex):
			var explored: bool = FogOfWar.is_explored(state, army.owner_id, n)
			if explored and not result.has(n) and _is_passable_step(army, n, cost_of):
				result[n] = 0
	return result


static func _has_full_movement(army: Army) -> bool:
	return army.has_full_movement(UnitCatalog.load_default())


## True if `target` is a neighbour the army may step onto, whatever that costs.
static func _is_passable_step(army: Army, target: Vector2i, cost_of: Callable) -> bool:
	return HexMath.distance(army.hex, target) == 1 and int(cost_of.call(army.hex, target)) >= 0
