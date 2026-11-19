class_name DemolishBuildingCommand
extends Command
## The current player tears down a building in the territory of one of their cities
## (Philipp, 2026-11-19): a field, a sawmill, a harbour, anything that stands. It costs a
## little (EconomyRules.demolish_cost) and gives nothing back. The tile is free again from
## the next turn on: like building, tearing down is the one thing done on a tile in a turn.
##
## A forest and a road on the tile stay.

const TYPE: StringName = &"demolish_building"

var hex: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, tile: Vector2i) -> DemolishBuildingCommand:
	var command: DemolishBuildingCommand = DemolishBuildingCommand.new()
	command.player_id = issuing_player_id
	command.hex = tile
	return command


static func from_dict(data: Dictionary) -> DemolishBuildingCommand:
	var tile: Array = data["hex"]
	return create(int(data["player_id"]), Vector2i(int(tile[0]), int(tile[1])))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id) or not can_demolish(state, player_id, hex):
		return false
	return state.stockpile_of(player_id).can_pay(state.rules.economy.demolish_cost)


## True if this player may tear down what stands on `tile`, whatever it costs: a building in
## the territory of one of their cities, on a tile where nothing else was done this turn.
## The view offers it exactly then.
static func can_demolish(state: GameState, builder_id: int, tile: Vector2i) -> bool:
	if not state.buildings.has(tile) or state.worked_tiles.has(tile):
		return false
	var city: City = state.find_city(Territory.city_by_hex(state).get(tile, -1))
	return city != null and city.owner_id == builder_id


func apply(state: GameState) -> Array[GameEvent]:
	var type: BuildingType = state.building_at(hex)
	state.stockpile_of(player_id).pay(state.rules.economy.demolish_cost)
	state.buildings.erase(hex)
	state.building_levels.erase(hex)
	state.worked_tiles[hex] = true
	return [BuildingDemolishedEvent.create(player_id, hex, type)]


func payload_to_dict() -> Dictionary:
	return {"hex": [hex.x, hex.y]}
