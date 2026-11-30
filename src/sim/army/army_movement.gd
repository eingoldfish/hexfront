class_name ArmyMovement
extends RefCounted
## Movement rules for armies (ADR 0005), in one place: the move command validates with them
## and the view asks them which tiles to highlight, so both always agree.
##
## - Terrain costs come from HexMap.land_move_cost (water, high mountains and mountains
##   without the ability are impassable).
## - Moves are planned with what the army's owner knows and carried out against the truth
##   (ADR 0007, addendum): own armies and foreign armies in sight block a tile, a foreign army
##   out of sight does not. The army then stops in front of it, see walk().
## - Water is crossed by ship (ADR 0022, SeaTravel): an army boards on a harbour of its owner
##   by stepping onto the water next to it, sails over water its owner can sail, and lands
##   on a free tile of land. Boarding and landing each end its move for the turn.
## - Moving onto a visible foreign army is an attack, see plan_attack() (ADR 0012). Ships
##   attack only ships; nothing is attacked between water and land.
## - A city of somebody else can only be entered by attacking it (ADR 0018): its garrison or,
##   if it is empty, its militia fights. The owner knows of every city on explored land.
## - An army with full movement points may always step onto one passable neighbour, even if
##   that costs more than it has. Without this, mountains (cost 6) would be out of reach for
##   mountain units with 4 points; this way they cross them slowly, one tile per turn.
## - The target must be explored by the army's owner (ADR 0007). Otherwise the move
##   highlight would reveal what lies under the fog, and bots could aim at unknown land.


## Pathfinder step cost for this army as its owner knows the world: unexplored tiles are
## unknown and count as impassable, other armies block only where the owner knows of them.
## Players and bots plan with this one function, so neither can use what they cannot see.
static func step_cost(state: GameState, army: Army) -> Callable:
	return _step_cost(state, army, false, Vector2i.ZERO, SeaTravel.is_at_sea(state, army))


## step_cost() of this army as if it were on its ship already: over the water its owner can
## sail. A bot plans a voyage with it before the army boards.
static func sail_cost(state: GameState, army: Army) -> Callable:
	return _step_cost(state, army, false, Vector2i.ZERO, true)


## step_cost() that, for an attack, lets the army step onto the defender's tile. An army on
## land walks over land only, an army at sea sails over water only; changing between the two
## is not a step of a path but a move of its own (boarding, landing).
static func _step_cost(state: GameState, army: Army, attacks: bool, attacked_hex: Vector2i, at_sea: bool) -> Callable:
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(state, army.owner_id)
	var water_cost: int = state.rules.naval.water_move_cost
	# Looked up once: a search asks about thousands of tiles, and the state does not change
	# while it runs.
	var blocked: Dictionary[Vector2i, bool] = {}
	for other: Army in state.armies:
		if other.id != army.id and (other.owner_id == army.owner_id or visible.has(other.hex)):
			blocked[other.hex] = true
	var foreign_cities: Dictionary[Vector2i, bool] = {}
	for city: City in state.cities:
		if city.owner_id != army.owner_id:
			foreign_cities[city.hex] = true
	var explored: ExploredTiles = state.explored.get(army.owner_id)
	return func(from: Vector2i, to: Vector2i) -> int:
		var index: int = state.map.index_of(to)
		if explored == null or index < 0 or not explored.is_explored(index):
			return HexPathfinder.IMPASSABLE
		var is_attacked: bool = attacks and to == attacked_hex
		if not is_attacked and blocked.has(to):
			return HexPathfinder.IMPASSABLE
		if at_sea:
			return water_cost if SeaTravel.can_sail(state, army.owner_id, to) else HexPathfinder.IMPASSABLE
		if not is_attacked and foreign_cities.has(to):
			return HexPathfinder.IMPASSABLE
		return state.map.land_move_cost(from, to, climbs)


## How the army gets to `target` this turn as far as its owner can tell, or null if it
## cannot. walk() says how far the army really gets.
##
## The one place that decides whether a move is legal and what it costs: the move command
## validates and applies with it, and reachable() marks exactly the tiles this accepts.
static func plan(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if target == army.hex or army.movement_left <= 0:
		return null
	if not FogOfWar.is_explored(state, army.owner_id, target):
		return null
	var at_sea: bool = SeaTravel.is_at_sea(state, army)
	var to_water: bool = SeaTravel.is_water(state, target)
	if at_sea and not to_water:
		return _plan_landing(state, army, target)
	if not at_sea and to_water:
		return _plan_boarding(state, army, target)
	return _plan_with(state, army, target, step_cost(state, army))


## Boarding the ship: from a harbour of the army's owner onto the water next to it. It takes
## all the movement the army has left.
static func _plan_boarding(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if HexMath.distance(army.hex, target) != 1 or not SeaTravel.has_harbor_of(state, army.owner_id, army.hex):
		return null
	if not SeaTravel.can_sail(state, army.owner_id, target) or _known_army_at(state, army, target) != null:
		return null
	return MovePlan.create([army.hex, target] as Array[Vector2i], 0)


## Landing: over water to a tile next to the target, then onto the land. The land must be
## free and nobody else's city, because nothing is attacked from the water. Landing takes
## all the movement left, and needs some left to take.
static func _plan_landing(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if not can_land_on(state, army, target):
		return null
	if HexMath.distance(army.hex, target) == 1:
		return MovePlan.create([army.hex, target] as Array[Vector2i], 0)
	var cost_of: Callable = step_cost(state, army)
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(army.hex, army.movement_left - 1, cost_of)
	var best: Vector2i = army.hex
	var best_cost: int = -1
	for neighbour: Vector2i in HexMath.neighbors(target):
		if costs.has(neighbour) and neighbour != army.hex and (best_cost < 0 or costs[neighbour] < best_cost):
			best = neighbour
			best_cost = costs[neighbour]
	if best_cost < 0:
		return null
	var path: Array[Vector2i] = HexPathfinder.find_path(army.hex, best, cost_of)
	path.append(target)
	return MovePlan.create(path, 0)


## True if the army could stand on this tile of land after leaving its ship, as far as its
## owner can tell.
static func can_land_on(state: GameState, army: Army, target: Vector2i) -> bool:
	if not state.map.can_land_army_stand_on(target, army.can_enter_mountains(state.rules.units)):
		return false
	return foreign_city_at(state, army.owner_id, target) == null and _known_army_at(state, army, target) == null


## The army on `hex` that the owner of `army` knows of: an own one, or a foreign one in sight.
static func _known_army_at(state: GameState, army: Army, hex: Vector2i) -> Army:
	var other: Army = state.army_at(hex)
	if other == null or other.id == army.id:
		return null
	if other.owner_id == army.owner_id or FogOfWar.visible_hexes(state, army.owner_id).has(hex):
		return other
	return null


## The city on `hex` if it is not `owner_id`'s (another player's or neutral), else null.
static func foreign_city_at(state: GameState, owner_id: int, hex: Vector2i) -> City:
	var city: City = state.city_at(hex)
	return city if city != null and city.owner_id != owner_id else null


## How the army attacks the foreign army or city on `target` this turn, or null if it
## cannot: the path ends on the defender's tile, which must be reachable like any other tile
## if the defender were not there. Only armies the attacker's owner sees can be attacked, so
## there are no battles by accident (ADR 0012, questions A and B). A foreign city on explored
## land can always be attacked; who defends it shows when the attacker arrives.
static func plan_attack(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if army.movement_left <= 0:
		return null
	# Ships fight ships, land fights land; nothing is attacked across the shore (ADR 0022).
	if SeaTravel.is_at_sea(state, army) != SeaTravel.is_water(state, target):
		return null
	if foreign_city_at(state, army.owner_id, target) != null:
		if not FogOfWar.is_explored(state, army.owner_id, target):
			return null
	else:
		var defender: Army = state.army_at(target)
		if defender == null or defender.owner_id == army.owner_id:
			return null
		if not FogOfWar.visible_hexes(state, army.owner_id).has(target):
			return null
	return _plan_with(state, army, target, _step_cost(state, army, true, target, SeaTravel.is_at_sea(state, army)))


## How the army gets onto `target` this turn although something stands there, or null if it
## cannot: the path ends on that tile, which must be reachable like any other tile if it
## were free. Whether the army may end there is the caller's business (ArmySplit: joining an
## own army).
static func plan_onto(state: GameState, army: Army, target: Vector2i) -> MovePlan:
	if army.movement_left <= 0 or target == army.hex:
		return null
	if not FogOfWar.is_explored(state, army.owner_id, target):
		return null
	return _plan_with(state, army, target, _step_cost(state, army, true, target, SeaTravel.is_at_sea(state, army)))


## Every tile with a foreign army or city this army can attack this turn.
static func attackable(state: GameState, army: Army) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# Every step costs at least one point, so what is farther away than the army has points
	# needs no search.
	var reach: int = maxi(army.movement_left, 1)
	for other: Army in state.armies:
		if other.owner_id == army.owner_id or HexMath.distance(army.hex, other.hex) > reach:
			continue
		if plan_attack(state, army, other.hex) != null:
			result.append(other.hex)
	for city: City in state.cities:
		if city.owner_id == army.owner_id or result.has(city.hex) or HexMath.distance(army.hex, city.hex) > reach:
			continue
		if plan_attack(state, army, city.hex) != null:
			result.append(city.hex)
	return result


static func _plan_with(state: GameState, army: Army, target: Vector2i, cost_of: Callable) -> MovePlan:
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


## Carries out a plan against the truth: the army walks the planned path tile by tile and
## stops in front of the first tile another army stands on. That can only be an army its
## owner did not see when planning. The result holds the tiles really walked and the points
## really left: the army pays only for the steps it took.
static func walk(state: GameState, army: Army, planned: MovePlan) -> MovePlan:
	var blocked_at: int = planned.path.size()
	for i: int in range(1, planned.path.size()):
		if state.army_at(planned.path[i]) != null:
			blocked_at = i
			break
	if blocked_at == planned.path.size():
		return planned
	var walked: Array[Vector2i] = planned.path.slice(0, blocked_at)
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	var at_sea: bool = SeaTravel.is_at_sea(state, army)
	var cost: int = 0
	for i: int in range(1, walked.size()):
		cost += state.rules.naval.water_move_cost if at_sea else state.map.land_move_cost(walked[i - 1], walked[i], climbs)
	return MovePlan.create(walked, army.movement_left - cost, planned.path[blocked_at])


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
	if SeaTravel.is_at_sea(state, army):
		# Every tile of land next to water the ship reaches with movement to spare.
		costs[army.hex] = 0
		for water: Vector2i in costs:
			if costs[water] >= army.movement_left:
				continue
			for n: Vector2i in HexMath.neighbors(water):
				if not result.has(n) and FogOfWar.is_explored(state, army.owner_id, n) and can_land_on(state, army, n):
					result[n] = 0
		return result
	if SeaTravel.has_harbor_of(state, army.owner_id, army.hex):
		for n: Vector2i in HexMath.neighbors(army.hex):
			if not result.has(n) and _plan_boarding(state, army, n) != null and FogOfWar.is_explored(state, army.owner_id, n):
				result[n] = 0
	if army.has_full_movement(state.rules.units):
		for n: Vector2i in HexMath.neighbors(army.hex):
			var explored: bool = FogOfWar.is_explored(state, army.owner_id, n)
			if explored and not result.has(n) and _is_passable_step(army, n, cost_of):
				result[n] = 0
	return result


## True if `target` is a neighbour the army may step onto, whatever that costs.
static func _is_passable_step(army: Army, target: Vector2i, cost_of: Callable) -> bool:
	return HexMath.distance(army.hex, target) == 1 and int(cost_of.call(army.hex, target)) >= 0
