class_name BuildTileRoadCommand
extends Command
## The current player builds a road on a tile in the territory of one of their cities, without
## an army there (Philipp, 2026-11-19). Roads go on reliefs that allow it (flat land and
## hills) and get along with everything else on the tile: a building, a forest, the city.
## A road costs what an army's road costs (ADR 0019) and is the one thing done on that tile
## this turn.

const TYPE: StringName = &"build_tile_road"

var hex: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, tile: Vector2i) -> BuildTileRoadCommand:
	var command: BuildTileRoadCommand = BuildTileRoadCommand.new()
	command.player_id = issuing_player_id
	command.hex = tile
	return command


static func from_dict(data: Dictionary) -> BuildTileRoadCommand:
	var tile: Array = data["hex"]
	return create(int(data["player_id"]), Vector2i(int(tile[0]), int(tile[1])))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id) or not can_build(state, player_id, hex):
		return false
	return state.stockpile_of(player_id).can_pay(Research.road_cost(state, player_id, hex))


## True if this player may build a road on `tile`, whatever it costs: the tile lies in the
## territory of one of their cities, has no road yet, nothing else was done there this turn
## and its relief takes a road. The view offers the road exactly then.
static func can_build(state: GameState, builder_id: int, tile: Vector2i) -> bool:
	if not state.map.contains(tile) or state.map.has_road(tile) or state.worked_tiles.has(tile):
		return false
	if state.map.get_climate(tile).is_water or not state.map.get_relief(tile).allows_territory_road:
		return false
	var city: City = state.find_city(Territory.city_by_hex(state).get(tile, -1))
	return city != null and city.owner_id == builder_id


func apply(state: GameState) -> Array[GameEvent]:
	state.stockpile_of(player_id).pay(Research.road_cost(state, player_id, hex))
	state.map.set_road(hex, true)
	state.worked_tiles[hex] = true
	return [RoadBuiltEvent.create(player_id, hex)]


func payload_to_dict() -> Dictionary:
	return {"hex": [hex.x, hex.y]}
