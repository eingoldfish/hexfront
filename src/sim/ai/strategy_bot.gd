class_name StrategyBot
extends RefCounted
## The bot of the world map (ADR 0024): fixed rules by rank. Each call hands out one order,
## so every order sees the result of the one before.
##
## In this order it
## - chooses improvements its cities are owed,
## - spends resources: on city upgrades, buildings, building upgrades, troops and research,
##   in the order of its bent (BotProfile),
## - refills armies standing in its cities,
## - and moves its armies: merge small ones, attack what it expects to beat, march on a city
##   it expects to take, otherwise explore. Armies with nothing to do on land and armies at
##   sea follow the rules for the sea (BotSeafaring): harbour, ship, voyage, landing.
##
## Before an attack it computes the battle on trial a few times and attacks only if it wins
## often enough. How often is enough depends on the match's difficulty and the bot's bent.
##
## It plans only with what its player knows (ADR 0002, ADR 0007), through the same rules a
## human's orders are checked with, and gives the same commands a human gives. It thinks
## without touching the state or the match's random stream.

const SPEND_UPGRADE_CITY: StringName = &"upgrade_city"
const SPEND_BUILD: StringName = &"build"
const SPEND_UPGRADE_BUILDING: StringName = &"upgrade_building"
const SPEND_TRAIN: StringName = &"train"
const SPEND_RESEARCH: StringName = &"research"
## The order a bot without a bent spends in, and the rest of the order for one with a bent.
const DEFAULT_SPEND_ORDER: Array[StringName] = [
	SPEND_UPGRADE_CITY, SPEND_BUILD, SPEND_UPGRADE_BUILDING, SPEND_TRAIN, SPEND_RESEARCH,
]
## A bot looks at this many of the nearest cities when it picks one to march on or sail to.
const CITIES_WEIGHED: int = 3
## A foreign army this close to a city keeps the army standing in it at home.
const GUARD_DISTANCE: int = 4
## How far an army looks for unexplored land, in turns of its own movement. Beyond that the
## search over the whole map would cost more than the bot's turn may take on a phone.
const EXPLORE_TURNS: int = 4

var player_id: int = 0
## Armies that are finished for the current turn (moved as far as useful, or nothing to do).
var _finished: Dictionary[int, bool] = {}
var _turn: int = -1
## True once nothing is left to spend on this turn; then spending is not looked at again
## before every order of an army.
var _spending_done: bool = false
## True if the last next_step() found no order but the turn is not over: there is more to
## think about.
var _thinking: bool = false
var _sea: BotSeafaring


func _init(bot_player_id: int) -> void:
	player_id = bot_player_id
	_sea = BotSeafaring.new(bot_player_id)


## The next order for this bot, or null if it is not its turn or the match is over. Ends
## with an EndTurnCommand. Thinks until it has an order, however long that takes; a caller
## that must not block (the game, between frames) uses next_step() instead.
func next_command(state: GameState) -> Command:
	var order: Command = next_step(state)
	while order == null and _thinking:
		order = next_step(state)
	return order


## One piece of the bot's thinking: everything there is to spend on, or one army. Returns the
## order it led to, or null. After a null, is_thinking() tells whether to ask again (that
## piece had no order, the next may have) or whether it is not this bot's turn at all.
##
## Late in a match a bot has dozens of armies, most with nothing to do; found in the run of
## 100 bot matches: looking at them all in one go took seconds, and the game froze.
##
## Every army is marked finished before its order goes out, so an order that achieves
## nothing (an unseen army stood in the way) is never retried in a loop.
func next_step(state: GameState) -> Command:
	_thinking = false
	if state.players.is_empty() or state.is_over or state.current_player().id != player_id:
		return null
	if state.turn != _turn:
		_turn = state.turn
		_finished.clear()
		_spending_done = false
		_sea.begin_turn(state)
	var profile: BotProfile = state.rules.bots.profile_of(state, player_id)
	if not _spending_done:
		var spending: Command = _spending_order(state, profile)
		if spending != null:
			return spending
		# Nothing left to pay for. The armies' orders bring no new resources this turn, so
		# this is not looked at again before each of them.
		_spending_done = true
		_thinking = true
		return null
	for army: Army in state.armies_of(player_id):
		if _finished.has(army.id) or army.is_militia:
			continue
		_finished[army.id] = true
		var order: Command = _army_order(state, army, profile)
		if order == null:
			_thinking = true
		return order
	return EndTurnCommand.create(player_id)


## True if the last next_step() returned null only because that piece of thinking led to no
## order: there is more to look at this turn.
func is_thinking() -> bool:
	return _thinking


## What the bot spends on next: an improvement a city is owed, then its ways of spending in
## the order of its bent. Null if there is nothing it can pay for.
func _spending_order(state: GameState, profile: BotProfile) -> Command:
	var order: Command = _improvement_order(state, profile)
	if order != null:
		return order
	for spend_id: StringName in spend_order(profile):
		order = _spend(state, spend_id)
		if order != null:
			return order
	return null


## The order this bot tries its ways of spending in: its bent's first, then the rest.
static func spend_order(profile: BotProfile) -> Array[StringName]:
	var result: Array[StringName] = []
	if profile != null:
		for spend_id: StringName in profile.spend_order:
			if DEFAULT_SPEND_ORDER.has(spend_id) and not result.has(spend_id):
				result.append(spend_id)
	for spend_id: StringName in DEFAULT_SPEND_ORDER:
		if not result.has(spend_id):
			result.append(spend_id)
	return result


func _spend(state: GameState, spend_id: StringName) -> Command:
	match spend_id:
		SPEND_UPGRADE_CITY:
			return _city_upgrade_order(state)
		SPEND_BUILD:
			return _build_order(state)
		SPEND_UPGRADE_BUILDING:
			return _building_upgrade_order(state)
		SPEND_TRAIN:
			return _training_order(state)
		SPEND_RESEARCH:
			return _research_order(state)
	return null


## True if the bot can pay `cost` and still keep what it saves for a harbour.
func _can_spend(state: GameState, cost: Dictionary[StringName, int]) -> bool:
	var saved: Dictionary[StringName, int] = _sea.savings(state)
	if saved.is_empty():
		return state.stockpile_of(player_id).can_pay(cost)
	var total: Dictionary[StringName, int] = saved.duplicate()
	for resource_id: StringName in cost:
		total[resource_id] = total.get(resource_id, 0) + cost[resource_id]
	return state.stockpile_of(player_id).can_pay(total)


# --- Cities ---


## The improvement for the first city that is owed one: the bent's favourite that is still
## open, otherwise the first open one.
func _improvement_order(state: GameState, profile: BotProfile) -> Command:
	for city: City in state.cities_of(player_id):
		if city.open_choices <= 0:
			continue
		var open: Array[CityImprovement] = state.rules.city.open_improvements(city)
		if open.is_empty():
			continue
		var choice: StringName = open[0].id
		if profile != null:
			for wanted: StringName in profile.improvement_order:
				if open.any(func(improvement: CityImprovement) -> bool: return improvement.id == wanted):
					choice = wanted
					break
		var command: ChooseImprovementCommand = ChooseImprovementCommand.create(player_id, city.id, choice)
		if command.validate(state):
			return command
	return null


func _city_upgrade_order(state: GameState) -> Command:
	for city: City in state.cities_of(player_id):
		var step: CityLevelRule = state.rules.city.next_level(city)
		if step == null or not _can_spend(state, step.cost):
			continue
		var command: UpgradeCityCommand = UpgradeCityCommand.create(player_id, city.id)
		if command.validate(state):
			return command
	return null


## A building the bot can pay on a tile of its territories: the one that yields the resource
## the bot earns least of, so its economy grows on every leg. Tiles kept free for a harbour
## stay free.
func _build_order(state: GameState) -> Command:
	var harbor: Command = _sea.harbor_order(state)
	if harbor != null:
		return harbor
	var research: PlayerResearch = state.research_of(player_id)
	# What the bot could build at all right now, checked once instead of per tile.
	var payable: Array[BuildingType] = state.rules.buildings.building_types.filter(func(type: BuildingType) -> bool:
		return (
			not type.is_action and not type.yield_per_turn.is_empty() and _can_spend(state, type.cost)
			and (type.required_tech_id == &"" or research.has(type.required_tech_id))
		))
	var helper: Command = _helper_building_order(state)
	if helper != null:
		return helper
	if payable.is_empty():
		return null
	var income: Dictionary[StringName, int] = Economy.income(state, player_id)
	var best_hex: Vector2i = Vector2i.ZERO
	var best_type: BuildingType = null
	var best_income: int = 0
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	var kept_free: Dictionary[Vector2i, int] = _sea.harbor_sites(state)
	for hex: Vector2i in owners:
		if state.buildings.has(hex) or state.worked_tiles.has(hex) or state.find_city(owners[hex]).owner_id != player_id:
			continue
		if kept_free.has(hex):
			continue
		if state.city_at(hex) != null:
			continue
		for type: BuildingType in payable:
			var earned: int = income.get(type.yield_per_turn.keys()[0], 0)
			if (best_type == null or earned < best_income) and type.fits_terrain(state.map, hex):
				best_hex = hex
				best_type = type
				best_income = earned
	if best_type == null:
		return null
	var command: BuildOnTileCommand = BuildOnTileCommand.create(player_id, best_hex, best_type.id)
	return command if command.validate(state) else null


## A building that helps its neighbours (a smithy beside mines), on the free tile where it
## helps the most of them. Never where it would help none.
func _helper_building_order(state: GameState) -> Command:
	var research: PlayerResearch = state.research_of(player_id)
	var helpers: Array[BuildingType] = state.rules.buildings.building_types.filter(func(type: BuildingType) -> bool:
		return (
			type.boosts_building_id != &"" and _can_spend(state, type.cost)
			and (type.required_tech_id == &"" or research.has(type.required_tech_id))
		))
	if helpers.is_empty():
		return null
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	var best: BuildOnTileCommand = null
	var best_helped: int = 0
	var kept_free: Dictionary[Vector2i, int] = _sea.harbor_sites(state)
	for hex: Vector2i in owners:
		if state.buildings.has(hex) or state.worked_tiles.has(hex) or state.find_city(owners[hex]).owner_id != player_id:
			continue
		if kept_free.has(hex):
			continue
		for type: BuildingType in helpers:
			var helped: int = 0
			for n: Vector2i in HexMath.neighbors(hex):
				if state.buildings.get(n, &"") == type.boosts_building_id and owners.has(n) and state.find_city(owners[n]).owner_id == player_id:
					helped += 1
			if helped <= best_helped:
				continue
			var command: BuildOnTileCommand = BuildOnTileCommand.create(player_id, hex, type.id)
			if command.validate(state):
				best = command
				best_helped = helped
	return best


func _building_upgrade_order(state: GameState) -> Command:
	for hex: Vector2i in state.buildings:
		var building: BuildingType = state.building_at(hex)
		# The cheap checks first: most buildings are at their highest level.
		if state.worked_tiles.has(hex) or not _can_spend(state, building.upgrade_cost):
			continue
		if state.building_level(hex) >= Research.max_building_level(state, player_id, building):
			continue
		var command: UpgradeBuildingCommand = UpgradeBuildingCommand.create(player_id, hex)
		if command.validate(state):
			return command
	return null


## An order for the first idle city, as long as the bot has fewer troops than its cities
## are meant to keep. The kind of troop changes from city to city and turn to turn, among
## those the bot can pay.
func _training_order(state: GameState) -> Command:
	var cities: Array[City] = state.cities_of(player_id)
	var troops: int = 0
	for army: Army in state.armies_of(player_id):
		if not army.is_militia:
			troops += army.units.size()
	if troops >= cities.size() * state.rules.bots.troops_per_city:
		return null
	var payable: Array[UnitType] = CityTraining.trainable_types(state, player_id).filter(
		func(type: UnitType) -> bool: return _can_spend(state, type.cost))
	if payable.is_empty():
		return null
	for city: City in cities:
		if city.is_training():
			continue
		var type: UnitType = payable[posmod(state.turn + city.id, payable.size())]
		var command: TrainUnitCommand = TrainUnitCommand.create(player_id, city.id, type.id)
		if command.validate(state):
			return command
	return null


## The first technology the bot can start and pay, if it researches nothing; those for the
## water first if it needs the sea.
func _research_order(state: GameState) -> Command:
	if state.research_of(player_id).is_researching():
		return null
	var wanted: Array[StringName] = _sea.techs_wanted(state)
	var available: Array[TechType] = Research.available(state, player_id)
	var first: Array[TechType] = available.filter(func(tech: TechType) -> bool: return wanted.has(tech.id))
	for tech: TechType in first + available:
		if not _can_spend(state, Research.price(state, player_id, tech)):
			continue
		var command: StartResearchCommand = StartResearchCommand.create(player_id, tech.id)
		if command.validate(state):
			return command
	return null


# --- Armies ---


## What this army does this turn, or null if it stays where it is.
func _army_order(state: GameState, army: Army, profile: BotProfile) -> Command:
	var needed: int = win_percent_needed(state, profile)
	var at_sea: bool = SeaTravel.is_at_sea(state, army)
	var refill: RefillArmyCommand = RefillArmyCommand.create(player_id, army.id)
	if not at_sea and refill.validate(state):
		return refill
	# At sea it only meets ships (ADR 0022).
	var victim: Vector2i = _attack_target(state, army, needed)
	if victim != army.hex:
		return AttackArmyCommand.create(player_id, army.id, victim)
	if at_sea:
		return _sea.sailing_order(state, army, needed)
	var host: Vector2i = _army_to_join(state, army)
	if host != army.hex:
		return MoveUnitsCommand.create(player_id, army.id, ArmySplit.all_indices(army), host)
	if _guards_its_city(state, army):
		return null
	var target: Vector2i = _march_step(state, army, needed)
	if target == army.hex:
		target = _step_target(state, army)
	if target != army.hex:
		var move: MoveArmyCommand = MoveArmyCommand.create(player_id, army.id, target)
		if move.validate(state):
			return move
	return _sea.landlocked_order(state, army, needed)


## The share of trial battles this bot wants to win before it attacks, in percent: the
## difficulty's, moved by the bot's bent.
static func win_percent_needed(state: GameState, profile: BotProfile) -> int:
	var level: BotDifficultyLevel = state.rules.bots.level(state.difficulty)
	var needed: int = level.attack_win_percent if level != null else 60
	if profile != null:
		needed += profile.attack_win_percent_offset
	return clampi(needed, 5, 100)


## Who would defend `hex` against the player `attacker_id` as far as they can tell: the army
## they see there, otherwise the militia of the city. A garrison out of sight stays a
## surprise. Null if nobody.
static func expected_defender(state: GameState, attacker_id: int, hex: Vector2i) -> Army:
	var other: Army = state.army_at(hex)
	if other != null and other.owner_id != attacker_id and FogOfWar.visible_hexes(state, attacker_id).has(hex):
		return other
	var city: City = state.city_at(hex)
	return CityMilitia.as_army(city, state.rules) if city != null else null


## True if the army wins at least `needed` percent of the trial battles against whoever the
## bot expects to defend the city on `city_hex`, attacking from where it stands.
static func expects_to_take(state: GameState, army: Army, city_hex: Vector2i, needed: int) -> bool:
	var defender: Army = expected_defender(state, army.owner_id, city_hex)
	return AutoResolve.estimate_win_percent(state, army, defender, army.hex, city_hex, state.rules.bots.trial_battles) >= needed


## The tile this army attacks this turn: the target in reach it wins most trial battles
## against, if that is often enough; its own tile if there is none.
func _attack_target(state: GameState, army: Army, needed: int) -> Vector2i:
	var best: Vector2i = army.hex
	var best_percent: int = -1
	for hex: Vector2i in ArmyMovement.attackable(state, army):
		var defender: Army = expected_defender(state, player_id, hex)
		var plan: MovePlan = ArmyMovement.plan_attack(state, army, hex)
		if defender == null or plan == null:
			continue
		var origin: Vector2i = plan.path[plan.path.size() - 2]
		var percent: int = AutoResolve.estimate_win_percent(state, army, defender, origin, hex, state.rules.bots.trial_battles)
		if percent >= needed and percent > best_percent:
			best = hex
			best_percent = percent
	return best


## The tile of an own army in reach this army joins: one with room that is at least as big,
## so small armies gather into big ones and two armies never swap back and forth. Its own
## tile if there is none.
func _army_to_join(state: GameState, army: Army) -> Vector2i:
	for hex: Vector2i in ArmySplit.joinable(state, army, ArmySplit.all_indices(army)):
		var host: Army = state.army_at(hex)
		if host.units.size() > army.units.size() or (host.units.size() == army.units.size() and host.id < army.id):
			return hex
	return army.hex


## True if this army stands in a city of its owner and a foreign army is in sight close by:
## then it stays and the militia does not have to fight alone.
func _guards_its_city(state: GameState, army: Army) -> bool:
	var city: City = state.city_at(army.hex)
	if city == null or city.owner_id != player_id:
		return false
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(state, player_id)
	for other: Army in state.armies:
		if other.owner_id != player_id and visible.has(other.hex) and HexMath.distance(other.hex, city.hex) <= GUARD_DISTANCE:
			return true
	return false


## The tile this army moves to this turn on its way to a city it expects to take: the
## nearest of the foreign cities it knows whose defenders it beats often enough. Its own
## tile if there is no such city or no way to it.
func _march_step(state: GameState, army: Army, needed: int) -> Vector2i:
	if army.movement_left <= 0:
		return army.hex
	var known: Array[City] = state.cities.filter(func(city: City) -> bool:
		return city.owner_id != player_id and FogOfWar.is_explored(state, player_id, city.hex))
	known.sort_custom(func(a: City, b: City) -> bool:
		var da: int = HexMath.distance(army.hex, a.hex)
		var db: int = HexMath.distance(army.hex, b.hex)
		return da < db if da != db else a.id < b.id)
	var reachable: Dictionary[Vector2i, int] = {}
	for i: int in mini(known.size(), CITIES_WEIGHED):
		var city: City = known[i]
		if not expects_to_take(state, army, city.hex, needed):
			continue
		var route: Array[Vector2i] = _route_to(state, army, city.hex)
		if route.size() < 3:
			continue
		if reachable.is_empty():
			reachable = ArmyMovement.reachable(state, army)
		# The farthest tile along the route, short of the city itself, the army reaches now.
		for step: int in range(route.size() - 2, 0, -1):
			if reachable.has(route[step]):
				return route[step]
	return army.hex


## The way to a tile the army cannot simply enter (a foreign city), as its owner knows the
## world: the last step is taken as if the tile were free.
func _route_to(state: GameState, army: Army, goal: Vector2i) -> Array[Vector2i]:
	var known: Callable = ArmyMovement.step_cost(state, army)
	var climbs: bool = army.can_enter_mountains(state.rules.units)
	return HexPathfinder.find_path(army.hex, goal, func(from: Vector2i, to: Vector2i) -> int:
		return state.map.land_move_cost(from, to, climbs) if to == goal else int(known.call(from, to)))


## The tile this army should move to this turn; its own tile if there is nothing to explore.
func _step_target(state: GameState, army: Army) -> Vector2i:
	if army.movement_left <= 0:
		return army.hex
	var frontier: Vector2i = _closest_frontier(state, army)
	if frontier == army.hex:
		return army.hex
	var route: Array[Vector2i] = HexPathfinder.find_path(army.hex, frontier, ArmyMovement.step_cost(state, army))
	var reachable: Dictionary[Vector2i, int] = ArmyMovement.reachable(state, army)
	# The farthest tile along the route that the army can reach this turn.
	for i: int in range(route.size() - 1, 0, -1):
		if reachable.has(route[i]):
			return route[i]
	return army.hex


## Cheapest-to-reach explored tile that touches unexplored land, within a few turns of
## marching; the army's tile if there is none.
func _closest_frontier(state: GameState, army: Army) -> Vector2i:
	# Nothing left to find: no search.
	var tiles: ExploredTiles = state.explored.get(player_id)
	if tiles != null and tiles.explored_count() >= state.map.tile_count():
		return army.hex
	var budget: int = maxi(army.movement_points(state.rules.units), 1) * EXPLORE_TURNS
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(army.hex, budget, ArmyMovement.step_cost(state, army))
	var best: Vector2i = army.hex
	var best_cost: int = -1
	for hex: Vector2i in costs:
		if hex == army.hex or not _borders_unexplored(state, hex):
			continue
		if best_cost < 0 or costs[hex] < best_cost:
			best = hex
			best_cost = costs[hex]
	return best


func _borders_unexplored(state: GameState, hex: Vector2i) -> bool:
	for n: Vector2i in HexMath.neighbors(hex):
		if state.map.contains(n) and not FogOfWar.is_explored(state, player_id, n):
			return true
	return false
