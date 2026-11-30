extends GutTest
## The bot at sea (ADR 0022, ADR 0024): two islands of grassland with a strait of shallow
## water between them (q = -1 to 1). The bot's capital stands on the west island, one tile
## from the coast; the other player's capital on the east island.

const BOT: int = 1
const OTHER: int = 2
const HOME: Vector2i = Vector2i(-3, 0)
const COAST: Vector2i = Vector2i(-2, 0)
const THEIR_CAPITAL: Vector2i = Vector2i(4, 0)
const ROUNDS: int = 12


func _islands() -> GameState:
	var state: GameState = GameState.new()
	state.rng = GameRng.new(1)
	state.players = [PlayerState.create(BOT, "Bot", true), PlayerState.create(OTHER, "Other", true)] as Array[PlayerState]
	state.map = HexMap.create(8, state.rules.terrain)
	for hex: Vector2i in state.map.all_hexes():
		state.map.set_climate(hex, &"shallow_water" if absi(hex.x) <= 1 else &"grassland")
	state.add_city(HOME, BOT, true)
	state.add_city(THEIR_CAPITAL, OTHER, true)
	state.add_army(BOT, HOME, [&"infantry", &"infantry"] as Array[StringName])
	state.research_of(BOT).researched.append(&"sailing")
	state.stockpile_of(BOT).add({&"wood": 6} as Dictionary[StringName, int])
	FogOfWar.reveal_all(state, BOT)
	FogOfWar.reveal_all(state, OTHER)
	return state


## Only the west island and the strait are known to the bot.
func _unknown_east(state: GameState) -> GameState:
	state.explored[BOT] = ExploredTiles.create(state.map.tile_count())
	for hex: Vector2i in state.map.all_hexes():
		if hex.x <= 1:
			FogOfWar.reveal_around(state, BOT, hex, 0)
	return state


## What happened while the bot played its turns: the other player only ends theirs.
class Voyage:
	var harbor_built: bool = false
	var boarded: bool = false
	var landed_east: bool = false


## Plays up to `rounds` rounds; every order of the bot must be legal.
func _play(state: GameState, rounds: int) -> Voyage:
	var seen: Voyage = Voyage.new()
	var bot: StrategyBot = StrategyBot.new(BOT)
	for _guard: int in 2000:
		if state.is_over or state.turn > rounds:
			break
		var command: Command
		if state.pending_battle != null:
			command = AutoResolve.resolve(state)
		elif state.current_player().id == BOT:
			command = bot.next_command(state)
		else:
			command = EndTurnCommand.create(OTHER)
		assert_true(command.validate(state), "illegal order: %s" % command.get_type())
		command.apply(state)
		seen.harbor_built = seen.harbor_built or state.buildings.values().has(state.rules.naval.harbor_building_id)
		for army: Army in state.armies_of(BOT):
			seen.boarded = seen.boarded or SeaTravel.is_at_sea(state, army)
			seen.landed_east = seen.landed_east or (army.hex.x >= 2 and not SeaTravel.is_at_sea(state, army))
	return seen


func test_bot_crosses_the_strait_and_takes_the_city_beyond_it() -> void:
	var state: GameState = _islands()
	var seen: Voyage = _play(state, ROUNDS)
	assert_true(seen.harbor_built, "it built a harbour")
	assert_true(seen.boarded, "it boarded")
	assert_true(seen.landed_east, "it landed on the other island")
	assert_true(state.is_over, "and took the capital beyond the water")
	assert_eq(state.winner_id, BOT)


func test_bot_sails_out_to_find_land_it_does_not_know() -> void:
	var state: GameState = _unknown_east(_islands())
	var seen: Voyage = _play(state, ROUNDS + 6)
	assert_true(seen.boarded, "nothing left to find at home, so it went to sea")
	assert_true(FogOfWar.is_explored(state, BOT, THEIR_CAPITAL), "and found the other island")
	assert_true(seen.landed_east)
	assert_eq(state.winner_id, BOT)


func test_bot_researches_sailing_first_when_its_target_lies_beyond_the_water() -> void:
	var state: GameState = _islands()
	state.research_of(BOT).researched.clear()
	state.stockpile_of(BOT).add({&"gold": 100} as Dictionary[StringName, int])
	var research: Command = null
	for command: Command in _orders_of_turn(state):
		if command is StartResearchCommand:
			research = command
	assert_not_null(research)
	assert_eq((research as StartResearchCommand).tech_id, state.rules.naval.water_access[&"shallow_water"])


func test_bot_builds_its_harbour_at_the_sea_and_boards_from_it() -> void:
	var state: GameState = _islands()
	var army: Army = state.armies_of(BOT)[0]
	var bot: StrategyBot = StrategyBot.new(BOT)
	var builds: Array[Command] = _orders_of_turn(state, bot).filter(func(command: Command) -> bool: return command is BuildOnTileCommand)
	assert_eq(builds.size(), 1)
	var tile: Vector2i = (builds[0] as BuildOnTileCommand).hex
	assert_eq((builds[0] as BuildOnTileCommand).building_id, state.rules.naval.harbor_building_id)
	assert_true(SeaTravel.has_harbor_of(state, BOT, tile))
	assert_eq(army.hex, tile, "the army walked onto the new harbour")
	_end_turn(state)
	_orders_of_turn(state, bot)
	assert_true(SeaTravel.is_at_sea(state, army), "and boards the next turn")


func test_bot_keeps_a_coast_tile_free_for_its_harbour() -> void:
	var state: GameState = _islands()
	state.research_of(BOT).researched.clear()
	state.stockpile_of(BOT).add({&"wood": 100, &"gold": 100, &"stone": 100, &"food": 100} as Dictionary[StringName, int])
	var sea: BotSeafaring = BotSeafaring.new(BOT)
	sea.begin_turn(state)
	var sites: Dictionary[Vector2i, int] = sea.harbor_sites(state)
	assert_eq(sites.size(), 1, "one site for the one land of its city")
	_orders_of_turn(state)
	assert_false(state.buildings.has(sites.keys()[0]), "its other buildings leave the site free")


func test_bot_saves_its_wood_for_the_harbour() -> void:
	var state: GameState = _islands()
	var harbor: BuildingType = state.rules.buildings.find(state.rules.naval.harbor_building_id)
	var short: int = harbor.cost[&"wood"] - 1
	state.stockpile_of(BOT).pay({&"wood": state.stockpile_of(BOT).amount(&"wood") - short} as Dictionary[StringName, int])
	assert_true(state.rules.buildings.building_types.any(func(type: BuildingType) -> bool:
		return type.cost.get(&"wood", 0) in range(1, short + 1) and type.required_tech_id == &""),
		"there is something else the wood would pay for")
	_orders_of_turn(state)
	assert_eq(state.stockpile_of(BOT).amount(&"wood"), short, "it keeps the wood for the harbour")


func test_bot_builds_no_harbour_at_a_lake() -> void:
	var state: GameState = _islands()
	# A new capital far from the strait, with a lake beside it.
	state.cities.erase(state.city_at(HOME))
	state.add_city(Vector2i(-6, 0), BOT, true)
	state.map.set_climate(Vector2i(-7, 1), &"shallow_water")
	var sea: BotSeafaring = BotSeafaring.new(BOT)
	sea.begin_turn(state)
	assert_true(sea.needs_sea(state), "the other capital lies beyond the strait")
	# Harbours bring gold, so the bot may build one there for its economy, but not to sail.
	assert_null(sea.harbor_order(state), "a ship on the lake would get nowhere")


func test_bot_without_a_reason_stays_ashore() -> void:
	var state: GameState = _islands()
	# The other capital stands on the bot's island; the east island is empty and known.
	state.city_at(THEIR_CAPITAL).hex = Vector2i(-6, 3)
	state.armies_of(BOT)[0].units.clear()
	state.armies_of(BOT)[0].units.append(Unit.create_full(state.rules.units.find(&"infantry")))
	state.cities_of(OTHER)[0].level = 5
	assert_false(_play(state, 4).boarded)


func test_an_army_at_sea_lands_beside_the_city_it_sails_for() -> void:
	var state: GameState = _islands()
	state.buildings[COAST] = &"harbor"
	var army: Army = state.armies_of(BOT)[0]
	army.hex = Vector2i(0, 0)
	army.movement_left = SeaTravel.turn_movement(state, army)
	_orders_of_turn(state)
	assert_false(SeaTravel.is_at_sea(state, army), "it landed")
	assert_eq(HexMath.distance(army.hex, THEIR_CAPITAL), 2, "as close to the city as the coast allows")


## Everything the bot orders in its turn, applied one after the other; the closing
## EndTurnCommand is not applied, so the state stays in the bot's turn.
func _orders_of_turn(state: GameState, bot: StrategyBot = null) -> Array[Command]:
	var orders: Array[Command] = []
	var thinker: StrategyBot = bot if bot != null else StrategyBot.new(BOT)
	for _guard: int in 200:
		var command: Command = thinker.next_command(state)
		if command == null or command is EndTurnCommand:
			return orders
		assert_true(command.validate(state), "the bot gave an illegal order: %s" % command.get_type())
		command.apply(state)
		orders.append(command)
	fail_test("the bot never ended its turn")
	return orders


## Ends the bot's turn and the other player's.
func _end_turn(state: GameState) -> void:
	EndTurnCommand.create(BOT).apply(state)
	EndTurnCommand.create(OTHER).apply(state)
