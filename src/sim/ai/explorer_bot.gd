class_name ExplorerBot
extends RefCounted
## Placeholder bot: explores the map with its armies, attacks what it can beat, keeps its
## cities training troops and researches whatever it can pay.
##
## An army attacks a foreign army it sees, or a foreign city, that it can reach this turn if
## it has at least as many figures as the defenders (ADR 0012); among several it picks the
## weakest. That is all the judgement it has;
## a bot that weighs troop types and terrain follows in Phase 3.
##
## Each army heads for the closest explored tile that borders unexplored land ("frontier"),
## measured in movement cost, and walks as far along that route as its points allow.
##
## It plans only with what its player knows (ADR 0002, ADR 0007), through the same
## ArmyMovement functions a human's moves use. Its orders are the same commands a human uses,
## handed out one at a time so every order sees the result of the previous one.

var player_id: int = 0
## Armies that are finished for the current turn (moved as far as useful, or nothing to do).
var _finished: Dictionary[int, bool] = {}
var _turn: int = -1


func _init(bot_player_id: int) -> void:
	player_id = bot_player_id


## The next order for this bot, or null if it is not its turn. Ends with an EndTurnCommand.
## Every army is marked finished before its order goes out, so an order that achieves nothing
## (an unseen army stood in the way) is never retried in a loop.
func next_command(state: GameState) -> Command:
	if state.players.is_empty() or state.is_over or state.current_player().id != player_id:
		return null
	if state.turn != _turn:
		_turn = state.turn
		_finished.clear()
	# Troops first: what is left over goes into research.
	var order: Command = _training_order(state)
	if order != null:
		return order
	var study: Command = _research_order(state)
	if study != null:
		return study
	for army: Army in state.armies_of(player_id):
		if _finished.has(army.id):
			continue
		_finished[army.id] = true
		var victim: Vector2i = _attack_target(state, army)
		if victim != army.hex:
			return AttackArmyCommand.create(player_id, army.id, victim)
		var target: Vector2i = _step_target(state, army)
		if target != army.hex:
			return MoveArmyCommand.create(player_id, army.id, target)
	return EndTurnCommand.create(player_id)


## The first technology the bot can start and pay, if it researches nothing. Placeholder
## until the bot of Phase 3 (ADR 0024) weighs what it needs.
func _research_order(state: GameState) -> Command:
	if state.research_of(player_id).is_researching():
		return null
	for tech: TechType in Research.available(state, player_id):
		var command: StartResearchCommand = StartResearchCommand.create(player_id, tech.id)
		if command.validate(state):
			return command
	return null


## An order for the first idle city that can afford a troop: the first trainable kind the
## bot can pay, set to repeat. Placeholder until the bot of Phase 3 (ADR 0024) weighs what
## it needs.
func _training_order(state: GameState) -> Command:
	var stockpile: Stockpile = state.stockpile_of(player_id)
	for city: City in state.cities_of(player_id):
		if city.is_training():
			continue
		for type: UnitType in CityTraining.trainable_types(state, player_id):
			if stockpile.can_pay(type.cost):
				return TrainUnitCommand.create(player_id, city.id, type.id, true)
	return null


## The tile of the weakest defenders this army can attack this turn and is not outnumbered
## by; its own tile if there are none.
func _attack_target(state: GameState, army: Army) -> Vector2i:
	var own_figures: int = army.figure_count()
	var best: Vector2i = army.hex
	var best_figures: int = -1
	for hex: Vector2i in ArmyMovement.attackable(state, army):
		var figures: int = _defender_figures(state, hex)
		if figures > own_figures:
			continue
		if best_figures < 0 or figures < best_figures:
			best = hex
			best_figures = figures
	return best


## Figures defending an attackable tile as far as the bot can tell: the army it sees there,
## otherwise the militia of the city. A garrison out of sight stays a surprise.
func _defender_figures(state: GameState, hex: Vector2i) -> int:
	var other: Army = state.army_at(hex)
	if other != null and FogOfWar.visible_hexes(state, player_id).has(hex):
		return other.figure_count()
	return CityMilitia.figure_count(state.city_at(hex), state.rules)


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


## Cheapest-to-reach explored tile that touches unexplored land; the army's tile if none.
func _closest_frontier(state: GameState, army: Army) -> Vector2i:
	var costs: Dictionary[Vector2i, int] = HexPathfinder.reachable(
		army.hex, HexPathfinder.MAX_EXPANSIONS, ArmyMovement.step_cost(state, army)
	)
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
