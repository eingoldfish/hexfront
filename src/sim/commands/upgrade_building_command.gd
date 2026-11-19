class_name UpgradeBuildingCommand
extends Command
## The current player raises a building in the territory of one of their cities by a level
## (ADR 0021, addendum). A technology that improves a kind of building does not work by
## itself: it allows one more level, and every building is upgraded on its own and paid for.
##
## Like building, an upgrade is the one thing that happens on its tile this turn.

const TYPE: StringName = &"upgrade_building"

var hex: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, tile: Vector2i) -> UpgradeBuildingCommand:
	var command: UpgradeBuildingCommand = UpgradeBuildingCommand.new()
	command.player_id = issuing_player_id
	command.hex = tile
	return command


static func from_dict(data: Dictionary) -> UpgradeBuildingCommand:
	var tile: Array = data["hex"]
	return create(int(data["player_id"]), Vector2i(int(tile[0]), int(tile[1])))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id) or not can_upgrade(state, player_id, hex):
		return false
	return state.stockpile_of(player_id).can_pay(state.building_at(hex).upgrade_cost)


## True if this player may raise the building on `tile` now, whatever it costs: it stands in
## the territory of one of their cities, nothing else was done on the tile this turn, and
## their research allows a higher level than it has. The view offers exactly these upgrades.
static func can_upgrade(state: GameState, builder_id: int, tile: Vector2i) -> bool:
	var building: BuildingType = state.building_at(tile)
	if building == null or state.worked_tiles.has(tile):
		return false
	var city: City = state.find_city(Territory.city_by_hex(state).get(tile, -1))
	if city == null or city.owner_id != builder_id:
		return false
	return state.building_level(tile) < Research.max_building_level(state, builder_id, building)


func apply(state: GameState) -> Array[GameEvent]:
	state.stockpile_of(player_id).pay(state.building_at(hex).upgrade_cost)
	state.building_levels[hex] = state.building_level(hex) + 1
	state.worked_tiles[hex] = true
	return [BuildingUpgradedEvent.create(player_id, hex, state.building_level(hex))]


func payload_to_dict() -> Dictionary:
	return {"hex": [hex.x, hex.y]}
