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


## Cheapest route to `target` (start and target included) and its cost; empty route if none.
static func route(state: GameState, army: Army, target: Vector2i) -> Dictionary:
	var cost_of: Callable = step_cost(state, army)
	var path: Array[Vector2i] = HexPathfinder.find_path(army.hex, target, cost_of)
	var cost: int = 0
	for i: int in range(1, path.size()):
		cost += cost_of.call(path[i - 1], path[i])
	return {"path": path, "cost": cost}


## True if the army can reach `target` this turn.
static func can_reach(state: GameState, army: Army, target: Vector2i) -> bool:
	if target == army.hex or army.movement_left <= 0:
		return false
	if not FogOfWar.is_explored(state, army.owner_id, target):
		return false
	var found: Dictionary = route(state, army, target)
	var path: Array[Vector2i] = found["path"]
	if path.is_empty():
		return false
	return int(found["cost"]) <= army.movement_left or _full_move_step(state, army, path)


## Movement points left after moving to `target`. Expects can_reach() to be true.
static func movement_after(state: GameState, army: Army, target: Vector2i) -> int:
	var found: Dictionary = route(state, army, target)
	var cost: int = found["cost"]
	if cost > army.movement_left:
		return 0  # The full-movement single step uses up everything.
	return army.movement_left - cost


## Every tile the army can reach this turn, mapped to the movement left after getting there.
static func reachable(state: GameState, army: Army) -> Dictionary[Vector2i, int]:
	var result: Dictionary[Vector2i, int] = {}
	if army.movement_left <= 0:
		return result
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(army.hex, army.movement_left, step_cost(state, army))
	for hex: Vector2i in costs:
		if hex != army.hex and FogOfWar.is_explored(state, army.owner_id, hex):
			result[hex] = army.movement_left - costs[hex]
	if army.has_full_movement(UnitCatalog.load_default()):
		var cost_of: Callable = step_cost(state, army)
		for n: Vector2i in HexMath.neighbors(army.hex):
			var explored: bool = FogOfWar.is_explored(state, army.owner_id, n)
			if explored and not result.has(n) and int(cost_of.call(army.hex, n)) >= 0:
				result[n] = 0
	return result


static func _full_move_step(_state: GameState, army: Army, path: Array[Vector2i]) -> bool:
	return path.size() == 2 and army.has_full_movement(UnitCatalog.load_default())
