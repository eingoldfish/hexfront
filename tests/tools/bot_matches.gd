extends SceneTree
## Plays many matches among bots only and reports what went wrong (roadmap, Phase 3: 100 bot
## matches without a crash). Not a GUT test: it takes minutes. Run it headless:
##
##   godot --headless --path . -s tests/tools/bot_matches.gd -- --from=0 --count=100
##
## Optional: --rounds=N (cap per match, default 120), --seed=N (first seed, default 5000),
## --map-type=ID (only this map type, e.g. continents; default: all, one after another).
## Several runs with different --from can share the work.
##
## Every match gets its own seed, and map radius, map type, number of bots, game mode and difficulty
## cycle through all there are. A match is played the way the game plays bots: each thinks
## in steps and gives commands through the session, battles among bots are computed. The
## longest single step is reported: in the game, that is how long a frame can hang.
##
## One line per match, then a summary. The exit code is 0 only if no match had a problem:
## a bot without an order, a refused order, a turn that never ends, a save that does not
## load again, or a replay that ends up somewhere else.

## A bot that gives this many orders in one turn is stuck.
const MAX_COMMANDS_PER_TURN: int = 1000
## Land radii the matches cycle through: mostly small maps, since they play fastest.
const LAND_RADII: Array[int] = [14, 21, 14, 21, 14, 29]
const MODES: Array[StringName] = [GameMode.CLASSIC, GameMode.DOMINANCE]
## Every this many matches the whole match is replayed from its command log.
const REPLAY_EVERY: int = 10


func _initialize() -> void:
	var options: Dictionary[String, int] = {"from": 0, "count": 100, "rounds": 120, "seed": 5000}
	var only_map_type: StringName = &""
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=")
		if parts.size() == 2 and options.has(parts[0]) and parts[1].is_valid_int():
			options[parts[0]] = parts[1].to_int()
		elif parts.size() == 2 and parts[0] == "map-type":
			only_map_type = StringName(parts[1])
	var problems: int = 0
	var decided: int = 0
	var rounds_sum: int = 0
	var slowest_order_msec: int = 0
	var started: int = Time.get_ticks_msec()
	for index: int in range(options["from"], options["from"] + options["count"]):
		var result: Dictionary = _play_match(index, options["seed"] + index, options["rounds"], only_map_type)
		print(_line(result))
		problems += 1 if not (result["problems"] as Array).is_empty() else 0
		decided += 1 if result["winner"] != -1 else 0
		rounds_sum += result["rounds"]
		slowest_order_msec = maxi(slowest_order_msec, result["slowest_order_msec"])
	print("SUMMARY matches=%d problems=%d decided=%d average_rounds=%d slowest_order_msec=%d seconds=%d" % [
		options["count"], problems, decided, rounds_sum / maxi(options["count"], 1), slowest_order_msec,
		(Time.get_ticks_msec() - started) / 1000,
	])
	quit(1 if problems > 0 else 0)


func _play_match(index: int, seed_value: int, max_rounds: int, only_map_type: StringName) -> Dictionary:
	var map_gen: MapGenSettings = MapGenSettings.load_default()
	var land_radius: int = LAND_RADII[index % LAND_RADII.size()]
	var min_players: int = NewGameSettings.min_bots() + 1
	var max_players: int = map_gen.max_players(land_radius)
	# All player counts the radius allows, one after another.
	var player_count: int = min_players + (index / LAND_RADII.size()) % (max_players - min_players + 1)
	var players: Array[PlayerState] = []
	for i: int in player_count:
		players.append(PlayerState.create(i + 1, "Bot %d" % (i + 1), true))
	var map_type: StringName = only_map_type
	if map_type == &"":
		map_type = map_gen.map_types[index % map_gen.map_types.size()].id
	var mode: StringName = MODES[index % MODES.size()]
	var difficulty: StringName = Difficulty.all()[index % Difficulty.all().size()]
	var session: GameSession = GameSession.start(seed_value, players, map_gen.map_radius(land_radius), null, mode, difficulty, map_type)
	var bots: Dictionary[int, StrategyBot] = {}
	for player: PlayerState in players:
		bots[player.id] = StrategyBot.new(player.id)
	var problems: Array[String] = []
	var orders: int = 0
	var orders_this_turn: int = 0
	var slowest: int = 0
	var slowest_what: String = ""
	var match_started: int = Time.get_ticks_msec()
	var state: GameState = session.state
	while state.turn <= max_rounds and not state.is_over and problems.is_empty():
		var player_id: int = state.current_player().id
		var before: int = Time.get_ticks_msec()
		# One piece of thinking at a time, as the game asks for it between frames.
		var command: Command = AutoResolve.resolve(state) if state.pending_battle != null else bots[player_id].next_step(state)
		var took: int = Time.get_ticks_msec() - before
		if took > slowest:
			slowest = took
			slowest_what = "%s in round %d" % [command.get_type() if command != null else &"no order", state.turn]
		if command == null and bots[player_id].is_thinking():
			continue
		if command == null:
			problems.append("round %d: bot %d gave no order" % [state.turn, player_id])
			break
		var type: StringName = command.get_type()
		if not session.submit(command):
			problems.append("round %d: order %s of bot %d was refused" % [state.turn, type, player_id])
			break
		orders += 1
		orders_this_turn = 0 if command is EndTurnCommand else orders_this_turn + 1
		if orders_this_turn > MAX_COMMANDS_PER_TURN:
			problems.append("round %d: bot %d does not end its turn (last order %s)" % [state.turn, player_id, type])
	if problems.is_empty():
		problems.append_array(_check_save(session))
		if index % REPLAY_EVERY == 0:
			problems.append_array(_check_replay(session))
	return {
		"index": index, "seed": seed_value, "size": "%s radius=%d" % [map_type, land_radius], "players": player_count, "mode": mode,
		"difficulty": difficulty, "rounds": state.turn, "orders": orders,
		"winner": state.winner_id if state.is_over else -1,
		"cities": state.cities.size(), "armies": state.armies.size(), "buildings": state.buildings.size(),
		"slowest_order_msec": slowest, "slowest_order": slowest_what, "seconds": (Time.get_ticks_msec() - match_started) / 1000,
		"problems": problems,
	}


## The match as a save: it must be accepted and come back the same.
func _check_save(session: GameSession) -> Array[String]:
	var saved: Dictionary = session.state.to_dict()
	# Through text, as a save file goes.
	var parsed: Variant = JSON.parse_string(JSON.stringify(saved))
	if not parsed is Dictionary or not GameState.is_valid_dict(parsed):
		return ["the final state is not a valid save"]
	var loaded: GameState = GameState.from_dict(parsed)
	if loaded == null or JSON.stringify(loaded.to_dict()) != JSON.stringify(saved):
		return ["the final state changes when saved and loaded"]
	return []


## The match played again from its start and its command log must end in the same state.
func _check_replay(session: GameSession) -> Array[String]:
	var replayed: GameSession = GameSession.replay(session.get_initial_state(), session.get_history())
	if replayed == null:
		return ["the command log does not replay"]
	if JSON.stringify(replayed.state.to_dict()) != JSON.stringify(session.state.to_dict()):
		return ["the replay ends in another state"]
	return []


func _line(result: Dictionary) -> String:
	var problems: Array = result["problems"]
	return "MATCH %03d seed=%d %s players=%d %s %s rounds=%d orders=%d winner=%d cities=%d armies=%d buildings=%d slowest_step=%dms (%s) %ds %s" % [
		result["index"], result["seed"], result["size"], result["players"], result["mode"], result["difficulty"],
		result["rounds"], result["orders"], result["winner"], result["cities"], result["armies"], result["buildings"],
		result["slowest_order_msec"], result["slowest_order"], result["seconds"], "OK" if problems.is_empty() else "PROBLEM: " + "; ".join(problems),
	]
