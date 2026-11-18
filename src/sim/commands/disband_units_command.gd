class_name DisbandUnitsCommand
extends Command
## The current player disbands troops of one of their armies (ADR 0020, question K). There
## is no refund. An army without troops leaves the map.

const TYPE: StringName = &"disband_units"

var army_id: int = 0
## Indices into the army's troops.
var unit_indices: Array[int] = []


static func create(issuing_player_id: int, from_army_id: int, indices: Array[int]) -> DisbandUnitsCommand:
	var command: DisbandUnitsCommand = DisbandUnitsCommand.new()
	command.player_id = issuing_player_id
	command.army_id = from_army_id
	command.unit_indices = indices.duplicate()
	return command


static func from_dict(data: Dictionary) -> DisbandUnitsCommand:
	var indices: Array[int] = []
	indices.assign((data["unit_indices"] as Array).map(func(v: Variant) -> int: return int(v)))
	return create(int(data["player_id"]), int(data["army_id"]), indices)


static func is_valid_payload(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "army_id", 0, DictCheck.MAX_SAFE_JSON_INT):
		return false
	if not DictCheck.has_type(data, "unit_indices", TYPE_ARRAY):
		return false
	return (data["unit_indices"] as Array).all(
		func(value: Variant) -> bool: return DictCheck.is_int_in_range(value, 0, DictCheck.MAX_SAFE_JSON_INT)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id or army.is_militia:
		return false
	return ArmySplit.is_selection(army, unit_indices)


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var staying: Array[Unit] = []
	for i: int in army.units.size():
		if not unit_indices.has(i):
			staying.append(army.units[i])
	army.units = staying
	var events: Array[GameEvent] = [ArmyReorganizedEvent.create(player_id, army.hex)]
	if army.units.is_empty():
		events.append(ArmyDestroyedEvent.create(army))
		state.remove_army(army.id)
	else:
		army.movement_left = mini(army.movement_left, army.movement_points(state.rules.units))
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "unit_indices": unit_indices.duplicate()}
