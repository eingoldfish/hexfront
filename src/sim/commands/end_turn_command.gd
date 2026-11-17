class_name EndTurnCommand
extends Command
## The current player finishes their move; play passes to the next player, whose armies get
## their full movement points back. After the last player a new turn (round) begins.

const TYPE: StringName = &"end_turn"


static func create(issuing_player_id: int) -> EndTurnCommand:
	var command: EndTurnCommand = EndTurnCommand.new()
	command.player_id = issuing_player_id
	return command


static func from_dict(data: Dictionary) -> EndTurnCommand:
	return create(int(data["player_id"]))


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	return not state.players.is_empty() and state.current_player().id == player_id


func apply(state: GameState) -> Array[GameEvent]:
	state.current_player_index += 1
	if state.current_player_index >= state.players.size():
		state.current_player_index = 0
		state.turn += 1
	var catalog: UnitCatalog = state.rules.units
	for army: Army in state.armies_of(state.current_player().id):
		army.movement_left = army.movement_points(catalog)
	return [TurnStartedEvent.create(state.current_player().id, state.turn)]


func payload_to_dict() -> Dictionary:
	return {}
