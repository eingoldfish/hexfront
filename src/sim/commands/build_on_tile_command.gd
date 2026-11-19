class_name BuildOnTileCommand
extends Command
## The current player builds something on a tile in the territory of one of their cities, or
## carries out an action there (ADR 0019). There is no worker troop: the player picks the
## tile and pays from their stockpile.
##
## One building per tile, none on the city's own tile. Some buildings a city may have only
## once (BuildingType.max_per_city). An action (clearing, planting) needs a
## tile without a building, so a sawmill never loses its forest. A tile takes one building or
## action per turn: whoever clears a forest plants or builds there next turn at the earliest.

const TYPE: StringName = &"build_on_tile"

var hex: Vector2i = Vector2i.ZERO
var building_id: StringName = &""


static func create(issuing_player_id: int, tile: Vector2i, type_id: StringName) -> BuildOnTileCommand:
	var command: BuildOnTileCommand = BuildOnTileCommand.new()
	command.player_id = issuing_player_id
	command.hex = tile
	command.building_id = type_id
	return command


static func from_dict(data: Dictionary) -> BuildOnTileCommand:
	var tile: Array = data["hex"]
	return create(int(data["player_id"]), Vector2i(int(tile[0]), int(tile[1])), StringName(String(data["building_id"])))


static func is_valid_payload(data: Dictionary) -> bool:
	return (
		DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_type(data, "building_id", TYPE_STRING)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var type: BuildingType = state.rules.buildings.find(building_id)
	if type == null or not can_stand(state, player_id, hex, type):
		return false
	return state.stockpile_of(player_id).can_pay(type.cost)


## True if `type` may be built on `hex` by this player, whatever it costs: the tile lies in
## the territory of one of their cities, is free and has the right terrain. The view offers
## exactly these buildings.
static func can_stand(state: GameState, builder_id: int, tile: Vector2i, type: BuildingType) -> bool:
	if not state.map.contains(tile) or state.city_at(tile) != null or state.buildings.has(tile):
		return false
	if state.worked_tiles.has(tile):
		return false
	var city: City = state.find_city(Territory.city_by_hex(state).get(tile, -1))
	if city == null or city.owner_id != builder_id:
		return false
	if type.required_tech_id != &"" and not state.research_of(builder_id).has(type.required_tech_id):
		return false
	if type.max_per_city > 0 and _count_in_city(state, city.id, type.id) >= type.max_per_city:
		return false
	return type.fits_terrain(state.map, tile)


static func _count_in_city(state: GameState, city_id: int, type_id: StringName) -> int:
	var count: int = 0
	for tile: Vector2i in Territory.tiles_of(state, city_id):
		if state.buildings.get(tile, &"") == type_id:
			count += 1
	return count


func apply(state: GameState) -> Array[GameEvent]:
	var type: BuildingType = state.rules.buildings.find(building_id)
	var stockpile: Stockpile = state.stockpile_of(player_id)
	stockpile.pay(type.cost)
	stockpile.add(type.one_time_yield)
	if type.removes_forest:
		state.map.set_forest(hex, false)
	if type.plants_forest:
		state.map.set_forest(hex, true)
	if not type.is_action:
		state.buildings[hex] = type.id
	state.worked_tiles[hex] = true
	return [BuildingBuiltEvent.create(player_id, hex, type)]


func payload_to_dict() -> Dictionary:
	return {"hex": [hex.x, hex.y], "building_id": String(building_id)}
