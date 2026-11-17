class_name ExplorerBot
extends RefCounted
## Phase 1 bot: explores the map with its armies, nothing else.
##
## Each army heads for the closest explored tile that borders unexplored land ("frontier"),
## measured in movement cost, and walks as far along that route as its points allow.
##
## It plans only with what its player knows (ADR 0002, ADR 0007), through the same movement
## rules as a human: unexplored tiles are closed and foreign armies only block tiles they are
## seen on. Its orders are the same
## commands a human uses, handed out one at a time so every order sees the result of the
## previous one.

var player_id: int = 0
## Armies that are finished for the current turn (moved as far as useful, or nothing to do).
var _finished: Dictionary[int, bool] = {}
var _turn: int = -1


func _init(bot_player_id: int) -> void:
	player_id = bot_player_id


## The next order for this bot, or null if it is not its turn. Ends with an EndTurnCommand.
## Every army is marked finished before its order goes out, so an order that achieves nothing
## (an unseen army stood in the way) is never repeated in a loop.
func next_command(state: GameState) -> Command:
	if state.players.is_empty() or state.current_player().id != player_id:
		return null
	if state.turn != _turn:
		_turn = state.turn
		_finished.clear()
	for army: Army in state.armies_of(player_id):
		if _finished.has(army.id):
			continue
		_finished[army.id] = true
		var target: Vector2i = _step_target(state, army)
		if target != army.hex:
			return MoveArmyCommand.create(player_id, army.id, target)
	return EndTurnCommand.create(player_id)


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
