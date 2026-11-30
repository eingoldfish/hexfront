class_name BotSeafaring
extends RefCounted
## How a bot crosses water (ADR 0022, ADR 0024): the rules of StrategyBot for the sea. The
## bot asks them once its land rules have nothing for an army, and for every army at sea.
##
## A bot needs the sea when a foreign city it knows lies beyond the water, or when there is
## nothing left to find on the land of its cities but the world is not explored yet. Then it
## - researches the technologies for the water first,
## - builds a harbour where it has none: on the coast of one of its cities, at water that
##   leads somewhere and that it can sail, closest to the foreign cities beyond the sea,
## - sends armies with nothing to do on land to the harbour. One boards once it knows where
##   to go: to a coast beside a foreign city beyond the sea that it expects to take, or else
##   to water or land that is still unexplored,
## - and lands there. Ashore the land rules take over again: it marches on the city.
## An army at sea with nowhere to go lands on the land of an own city, so it can gather
## with others and sail again.
##
## Like the rest of the bot it plans only with what its player knows and only gives orders
## the game would accept from a human.

const UNKNOWN: int = -1

var player_id: int = 0
var _regions: BotRegions = null
## Whether the bot needs the sea this turn: UNKNOWN until first asked, then 0 or 1.
var _needs_sea: int = UNKNOWN
## The bot's harbours this turn that lead somewhere, and the tiles it keeps free for new
## ones; worked out when first asked.
var _harbors: Array[Vector2i] = []
var _harbors_known: bool = false
var _sites: Dictionary[Vector2i, int] = {}
var _sites_known: bool = false


func _init(bot_player_id: int) -> void:
	player_id = bot_player_id


## Forgets what it worked out before. The bot calls this when its turn begins.
func begin_turn(state: GameState) -> void:
	_regions = BotRegions.new(state, player_id)
	_needs_sea = UNKNOWN
	_harbors_known = false
	_sites_known = false


## True if the bot has a reason to go to sea this turn (see the class description).
func needs_sea(state: GameState) -> bool:
	if _needs_sea == UNKNOWN:
		_needs_sea = 1 if _works_out_needs_sea(state) else 0
	return _needs_sea == 1


func _works_out_needs_sea(state: GameState) -> bool:
	var home: Dictionary[int, bool] = _home_regions(state)
	if home.is_empty():
		return false
	for city: City in state.cities:
		if city.owner_id != player_id and FogOfWar.is_explored(state, player_id, city.hex) and not home.has(_regions.land_of(city.hex)):
			return true
	var explored: ExploredTiles = state.explored.get(player_id)
	if explored == null or explored.explored_count() >= state.map.tile_count():
		return false
	for region: int in home:
		if _regions.land_has_frontier(region):
			return false
	return true


## The land regions with a city of the bot.
func _home_regions(state: GameState) -> Dictionary[int, bool]:
	var home: Dictionary[int, bool] = {}
	for city: City in state.cities_of(player_id):
		var region: int = _regions.land_of(city.hex)
		if region != BotRegions.NONE:
			home[region] = true
	return home


## The technologies for water the bot wants before any other: those it lacks, if it needs
## the sea. Empty otherwise.
func techs_wanted(state: GameState) -> Array[StringName]:
	var wanted: Array[StringName] = []
	if not needs_sea(state):
		return wanted
	var research: PlayerResearch = state.research_of(player_id)
	for tech_id: StringName in state.rules.naval.water_access.values():
		if not research.has(tech_id) and not wanted.has(tech_id):
			wanted.append(tech_id)
	return wanted


# --- Harbours ---


## A harbour for a land of the bot's cities that has none, if the bot needs the sea and can
## pay one: on the site kept free for it. Null otherwise.
func harbor_order(state: GameState) -> Command:
	if not needs_sea(state):
		return null
	var type: BuildingType = state.rules.buildings.find(state.rules.naval.harbor_building_id)
	if type == null or not state.stockpile_of(player_id).can_pay(type.cost):
		return null
	if type.required_tech_id != &"" and not state.research_of(player_id).has(type.required_tech_id):
		return null
	var sites: Dictionary[Vector2i, int] = harbor_sites(state)
	if sites.is_empty():
		return null
	var best: Vector2i = sites.keys()[0]
	for site: Vector2i in sites:
		if sites[site] < sites[best]:
			best = site
	var command: BuildOnTileCommand = BuildOnTileCommand.create(player_id, best, type.id)
	if not command.validate(state):
		return null
	# The harbour stands once the command is carried out; then it counts.
	_harbors_known = false
	_sites_known = false
	return command


## What the bot keeps back for a harbour: its cost while the bot needs the sea, could build
## one and only lacks the resources. Its other spending leaves that much, so the harbour does
## not wait for ever. Empty otherwise.
func savings(state: GameState) -> Dictionary[StringName, int]:
	var none: Dictionary[StringName, int] = {}
	if not needs_sea(state):
		return none
	var type: BuildingType = state.rules.buildings.find(state.rules.naval.harbor_building_id)
	if type == null or state.stockpile_of(player_id).can_pay(type.cost):
		return none
	if type.required_tech_id != &"" and not state.research_of(player_id).has(type.required_tech_id):
		return none
	return type.cost if not harbor_sites(state).is_empty() else none


## The tiles the bot keeps free for a harbour, mapped to their distance to the nearest
## foreign city it knows beyond its land: one for every land of its cities that has no
## harbour yet, closest to those cities. Its other buildings leave them free, whether it
## needs the sea yet or not: by then its coasts would be built up.
func harbor_sites(state: GameState) -> Dictionary[Vector2i, int]:
	if _sites_known:
		return _sites
	_sites = {}
	_sites_known = true
	var type: BuildingType = state.rules.buildings.find(state.rules.naval.harbor_building_id)
	if type == null:
		return _sites
	var served: Dictionary[int, bool] = {}
	for harbor: Vector2i in own_harbors(state):
		served[_regions.land_of(harbor)] = true
	var targets: Array[Vector2i] = []
	for city: City in state.cities:
		if city.owner_id != player_id and FogOfWar.is_explored(state, player_id, city.hex):
			targets.append(city.hex)
	var best_of_region: Dictionary[int, Vector2i] = {}
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	for hex: Vector2i in owners:
		var region: int = _regions.land_of(hex)
		if region == BotRegions.NONE or served.has(region) or state.find_city(owners[hex]).owner_id != player_id:
			continue
		# The cheap checks first; the command checks everything once a site is built on.
		if state.buildings.has(hex) or state.worked_tiles.has(hex) or state.city_at(hex) != null:
			continue
		if not type.fits_terrain(state.map, hex) or not _leads_away(hex, region):
			continue
		var distance: int = _distance_to_nearest(hex, targets, region)
		if not best_of_region.has(region) or distance < _sites[best_of_region[region]]:
			if best_of_region.has(region):
				_sites.erase(best_of_region[region])
			best_of_region[region] = hex
			_sites[hex] = distance
	return _sites


## The bot's harbours at water that leads away from the harbour's land.
func own_harbors(state: GameState) -> Array[Vector2i]:
	if _harbors_known:
		return _harbors
	_harbors = []
	_harbors_known = true
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	var harbor_id: StringName = state.rules.naval.harbor_building_id
	for hex: Vector2i in state.buildings:
		if state.buildings[hex] != harbor_id or not owners.has(hex) or state.find_city(owners[hex]).owner_id != player_id:
			continue
		if _leads_away(hex, _regions.land_of(hex)):
			_harbors.append(hex)
	return _harbors


## True if a ship leaving from this tile of land reaches water that leads somewhere else
## than `home`: no lake. Whether the bot can sail that water yet is not asked: it researches
## what it needs once it needs the sea.
func _leads_away(hex: Vector2i, home: int) -> bool:
	for n: Vector2i in HexMath.neighbors(hex):
		if _regions.water_leads_away_from(_regions.water_of(n), home):
			return true
	return false


## Distance from `hex` to the nearest of `targets` outside the land region `home`; 0 if
## there is none.
func _distance_to_nearest(hex: Vector2i, targets: Array[Vector2i], home: int) -> int:
	var nearest: int = -1
	for target: Vector2i in targets:
		if _regions.land_of(target) == home:
			continue
		var distance: int = HexMath.distance(hex, target)
		if nearest < 0 or distance < nearest:
			nearest = distance
	return maxi(nearest, 0)


# --- Armies ---


## What an army on land does that has nothing to do there: board on the harbour it stands
## on if it knows where to go, otherwise walk to the nearest harbour of its land. Null if
## the bot does not need the sea or this land has no harbour.
func landlocked_order(state: GameState, army: Army, needed: int) -> Command:
	if army.movement_left <= 0 or not needs_sea(state):
		return null
	var home: int = _regions.land_of(army.hex)
	var harbors: Array[Vector2i] = own_harbors(state).filter(func(hex: Vector2i) -> bool: return _regions.land_of(hex) == home)
	if harbors.is_empty():
		return null
	if harbors.has(army.hex):
		var voyage: Voyage = _voyage(state, army, home, needed)
		return _move(state, army, voyage.path[1]) if voyage != null and voyage.path.size() > 1 else null
	harbors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = HexMath.distance(army.hex, a)
		var db: int = HexMath.distance(army.hex, b)
		return da < db if da != db else a < b)
	var route: Array[Vector2i] = _route_onto(state, army, harbors[0])
	return _farthest_move(state, army, route)


## What an army at sea does: land where its voyage ends if it gets there this turn, else sail
## on towards it. Null if it knows nowhere to go.
func sailing_order(state: GameState, army: Army, needed: int) -> Command:
	if army.movement_left <= 0:
		return null
	var voyage: Voyage = _voyage(state, army, BotRegions.NONE, needed)
	if voyage == null:
		voyage = _voyage_home(state, army)
	if voyage == null:
		return null
	if voyage.lands:
		var landing: Command = _move(state, army, voyage.landing)
		if landing != null:
			return landing
	return _farthest_move(state, army, voyage.path)


## Where an army sets sail for from where it stands (a harbour, or at sea): a coast beside a
## foreign city it expects to take, outside its land `home`; otherwise the nearest unexplored
## water or land. Null if there is nothing within the bot's sailing range.
func _voyage(state: GameState, army: Army, home: int, needed: int) -> Voyage:
	var costs: Dictionary[Vector2i, int] = _sea_costs(state, army)
	var target: City = _target_city(state, army, home, needed)
	if target != null:
		var voyage: Voyage = _best_landing(state, army, costs, func(hex: Vector2i) -> int:
			return HexMath.distance(hex, target.hex) if _regions.land_of(hex) == _regions.land_of(target.hex) else -1)
		if voyage != null:
			return voyage
	return _exploring_voyage(state, army, costs, home)


## The voyage to the nearest land of an own city: an army with nowhere to go joins the others.
func _voyage_home(state: GameState, army: Army) -> Voyage:
	var home: Dictionary[int, bool] = _home_regions(state)
	return _best_landing(state, army, _sea_costs(state, army), func(hex: Vector2i) -> int:
		return 0 if home.has(_regions.land_of(hex)) else -1)


## Every water tile within the bot's sailing range from where the army stands (its own tile
## too, if that is water), with what getting there costs.
func _sea_costs(state: GameState, army: Army) -> Dictionary[Vector2i, int]:
	var budget: int = state.rules.naval.ship_movement_points * state.rules.bots.sail_turns
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(army.hex, budget, ArmyMovement.sail_cost(state, army))
	# A harbour is where the voyage starts, not a tile of water on it.
	if not SeaTravel.is_at_sea(state, army):
		costs.erase(army.hex)
	return costs


## The nearest of the foreign cities the bot knows outside `home` that this army expects to
## take, among the few nearest. Null if there is none.
func _target_city(state: GameState, army: Army, home: int, needed: int) -> City:
	var known: Array[City] = state.cities.filter(func(city: City) -> bool:
		return (
			city.owner_id != player_id and FogOfWar.is_explored(state, player_id, city.hex)
			and _regions.land_of(city.hex) != home
		))
	known.sort_custom(func(a: City, b: City) -> bool:
		var da: int = HexMath.distance(army.hex, a.hex)
		var db: int = HexMath.distance(army.hex, b.hex)
		return da < db if da != db else a.id < b.id)
	for i: int in mini(known.size(), StrategyBot.CITIES_WEIGHED):
		if StrategyBot.expects_to_take(state, army, known[i].hex, needed):
			return known[i]
	return null


## The voyage to the land tile beside reachable water that `score` rates lowest (scores
## below 0 are left out); between equal scores the one closer by water.
func _best_landing(state: GameState, army: Army, costs: Dictionary[Vector2i, int], score: Callable) -> Voyage:
	var blocked: Dictionary[Vector2i, bool] = _known_armies(state)
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	var best: Voyage = null
	var best_score: int = -1
	var best_cost: int = -1
	for water: Vector2i in costs:
		for n: Vector2i in HexMath.neighbors(water):
			if blocked.has(n) or not state.map.can_land_army_stand_on(n, climbs) or state.city_at(n) != null:
				continue
			var rating: int = score.call(n)
			if rating < 0 or (best_score >= 0 and (rating > best_score or rating == best_score and costs[water] >= best_cost)):
				continue
			best = Voyage.new(water, n, true)
			best_score = rating
			best_cost = costs[water]
	return _with_path(state, army, best)


## The voyage to the cheapest water bordering unexplored tiles, or to a landing on land
## other than `home` that still has unexplored parts, whichever is closer.
func _exploring_voyage(state: GameState, army: Army, costs: Dictionary[Vector2i, int], home: int) -> Voyage:
	var blocked: Dictionary[Vector2i, bool] = _known_armies(state)
	var best: Voyage = null
	var best_cost: int = -1
	for water: Vector2i in costs:
		if best_cost >= 0 and costs[water] >= best_cost:
			continue
		for n: Vector2i in HexMath.neighbors(water):
			if not state.map.contains(n):
				continue
			if not FogOfWar.is_explored(state, player_id, n):
				best = Voyage.new(water, water, false)
				best_cost = costs[water]
				break
			var region: int = _regions.land_of(n)
			if region != home and _regions.land_has_frontier(region) and not blocked.has(n) and state.city_at(n) == null:
				best = Voyage.new(water, n, true)
				best_cost = costs[water]
				break
	return _with_path(state, army, best)


## Fills in the route over water to the voyage's last water tile; null if there is none.
func _with_path(state: GameState, army: Army, voyage: Voyage) -> Voyage:
	if voyage == null:
		return null
	voyage.path = HexPathfinder.find_path(army.hex, voyage.water, ArmyMovement.sail_cost(state, army))
	return voyage if not voyage.path.is_empty() else null


## Tiles with an army the bot knows of: its own and foreign ones in sight.
func _known_armies(state: GameState) -> Dictionary[Vector2i, bool]:
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(state, player_id)
	var result: Dictionary[Vector2i, bool] = {}
	for other: Army in state.armies:
		if other.owner_id == player_id or visible.has(other.hex):
			result[other.hex] = true
	return result


## The way over land onto `goal`, as the bot knows the world; `goal` counts as free even if
## an own army stands on it, so the army walks up to it.
func _route_onto(state: GameState, army: Army, goal: Vector2i) -> Array[Vector2i]:
	var known: Callable = ArmyMovement.step_cost(state, army)
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	return HexPathfinder.find_path(army.hex, goal, func(from: Vector2i, to: Vector2i) -> int:
		return state.map.land_move_cost(from, to, climbs) if to == goal else int(known.call(from, to)))


## The move to the farthest tile along `route` the army reaches this turn; null if it
## reaches none.
func _farthest_move(state: GameState, army: Army, route: Array[Vector2i]) -> Command:
	if route.size() < 2:
		return null
	var reachable: Dictionary[Vector2i, int] = ArmyMovement.reachable(state, army)
	for i: int in range(route.size() - 1, 0, -1):
		if reachable.has(route[i]):
			return _move(state, army, route[i])
	return null


func _move(state: GameState, army: Army, target: Vector2i) -> Command:
	var move: MoveArmyCommand = MoveArmyCommand.create(player_id, army.id, target)
	return move if move.validate(state) else null


## Where an army sails: to `water`, and from there onto `landing` if `lands`.
class Voyage:
	extends RefCounted

	var water: Vector2i
	var landing: Vector2i
	var lands: bool
	## From where the army stands to `water`, both included.
	var path: Array[Vector2i] = []

	func _init(last_water: Vector2i, landing_hex: Vector2i, goes_ashore: bool) -> void:
		water = last_water
		landing = landing_hex
		lands = goes_ashore
