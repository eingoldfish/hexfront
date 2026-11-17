class_name ArmyMovement
extends RefCounted
## Movement rules for armies (ADR 0005), in one place: the move command validates with them
## and the view asks them which tiles to highlight, so both always agree.
##
## - Terrain costs come from HexMap.land_move_cost (water, high mountains and mountains
##   without the ability are impassable).
## - Moves are planned with what the army's owner knows and carried out against the truth
##   (ADR 0007, addendum): unexplored tiles are closed, own armies and foreign armies in
##   sight block a tile. A foreign army the owner does not see blocks nothing in the plan;
##   the army walking there stops in front of it (walk()).
## - An army with full movement points may always step onto one passable neighbour, even if
##   that costs more than it has. Without this, mountains (cost 6) would be out of reach for
##   mountain units with 4 points; this way they cross them slowly, one tile per turn.
##
## Moving onto a foreign army the owner sees is an attack (ADR 0009): plan_attack() finds the
## way there by the same rules, and the army stops on the tile in front of the enemy.
##
## Humans and bots plan with the same function, so the highlight never gives away a hidden
## army and bots cannot aim at land they do not know.


## No tile: maps never reach this coordinate.
const NO_ATTACK: Vector2i = Vector2i(HexMap.MAX_RADIUS * 4, 0)


## Pathfinder step cost for this army as its owner knows the world. `attack_hex` is the one
## occupied tile the route may end on: the tile of the army it attacks.
static func step_cost(state: GameState, army: Army, attack_hex: Vector2i = NO_ATTACK) -> Callable:
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	var owner_id: int = army.owner_id
	var in_sight: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(state, owner_id)
	return func(from: Vector2i, to: Vector2i) -> int:
		if not FogOfWar.is_explored(state, owner_id, to):
			return HexPathfinder.IMPASSABLE
		var other: Army = state.army_at(to)
		var blocks: bool = other != null and other.id != army.id and (other.owner_id == owner_id or in_sight.has(to))
		if blocks and to != attack_hex:
			return HexPathfinder.IMPASSABLE
		return state.map.land_move_cost(from, to, climbs)


## What really happens when the army sets off on `planned`: it walks tile by tile and stops in
## front of the first tile that turns out to be occupied, i.e. by an army its owner did not
## see while planning. It then keeps the movement points it has not used.
static func walk(state: GameState, army: Army, planned: MovePlan) -> MovePlan:
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	var walked: Array[Vector2i] = [planned.path[0]]
	var cost: int = 0
	for i: int in range(1, planned.path.size()):
		if state.army_at(planned.path[i]) != null:
			return MovePlan.create(walked, maxi(army.movement_left - cost, 0))
		cost += state.map.land_move_cost(planned.path[i - 1], planned.path[i], climbs)
		walked.append(planned.path[i])
	return planned


## How the army gets to `target` this turn, or null if it cannot.
##
## The one place that decides whether a move is legal and what it costs: the move command
## validates and applies with it, and reachable() marks exactly the tiles this accepts.
## A plan is what the owner expects; walk() tells what comes of it.
static func plan(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	return _plan_with(state, army, target, step_cost(state, army))


## How the army gets at the foreign army on `target` this turn, or null if it cannot attack
## it. The path ends on the enemy's tile; the army itself goes as far as the tile before.
## Needs the same movement points as moving onto that tile would.
static func plan_attack(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	var enemy: Army = state.army_at(target)
	if enemy == null or enemy.owner_id == army.owner_id:
		return null
	if not FogOfWar.visible_hexes(state, army.owner_id).has(target):
		return null
	return _plan_with(state, army, target, step_cost(state, army, target))


## The tiles with foreign armies this army can attack this turn.
static func attackable(state: GameState, army: Army) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for hex: Vector2i in FogOfWar.visible_hexes(state, army.owner_id):
		if plan_attack(state, army, hex) != null:
			result.append(hex)
	return result


static func _plan_with(state: GameState, army: Army, target: Vector2i, cost_of: Callable) -> MovePlan:
	if target == army.hex or army.movement_left <= 0:
		return null
	if not FogOfWar.is_explored(state, army.owner_id, target):
		return null
	var path: Array[Vector2i] = HexPathfinder.find_path(army.hex, target, cost_of)
	if not path.is_empty():
		var cost: int = 0
		for i: int in range(1, path.size()):
			cost += cost_of.call(path[i - 1], path[i])
		if cost <= army.movement_left:
			return MovePlan.create(path, army.movement_left - cost)
	if army.has_full_movement(state.rules.units) and _is_passable_step(army, target, cost_of):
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
	if army.has_full_movement(state.rules.units):
		for n: Vector2i in HexMath.neighbors(army.hex):
			var explored: bool = FogOfWar.is_explored(state, army.owner_id, n)
			if explored and not result.has(n) and _is_passable_step(army, n, cost_of):
				result[n] = 0
	return result


## True if `target` is a neighbour the army may step onto, whatever that costs.
static func _is_passable_step(army: Army, target: Vector2i, cost_of: Callable) -> bool:
	return HexMath.distance(army.hex, target) == 1 and int(cost_of.call(army.hex, target)) >= 0
