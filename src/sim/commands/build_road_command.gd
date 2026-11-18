class_name BuildRoadCommand
extends Command
## An army of the current player builds a road on the tile it stands on (ADR 0008). This uses
## up the army's remaining movement points this turn and costs resources, more on a tile at
## a river (ADR 0019).

const TYPE: StringName = &"build_road"

var army_id: int = 0


static func create(issuing_player_id: int, building_army_id: int) -> BuildRoadCommand:
	var command: BuildRoadCommand = BuildRoadCommand.new()
	command.player_id = issuing_player_id
	command.army_id = building_army_id
	return command


static func from_dict(data: Dictionary) -> BuildRoadCommand:
	return create(int(data["player_id"]), int(data["army_id"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int(data, "army_id", 0, DictCheck.MAX_SAFE_JSON_INT)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id or army.movement_left <= 0:
		return false
	if state.map.get_climate(army.hex).is_water or state.map.has_road(army.hex):
		return false
	return state.stockpile_of(player_id).can_pay(state.rules.economy.road_cost_at(state.map, army.hex))


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	state.stockpile_of(player_id).pay(state.rules.economy.road_cost_at(state.map, army.hex))
	state.map.set_road(army.hex, true)
	army.movement_left = 0
	return [RoadBuiltEvent.create(player_id, army.hex)]


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id}
