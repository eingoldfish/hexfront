class_name EndTurnCommand
extends Command
## The current player finishes their move; play passes to the next player, whose armies get
## their full movement points back and whose cities pay their income (ADR 0019). After the
## last player a new turn (round) begins.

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
	return is_turn_of(state, player_id)


func apply(state: GameState) -> Array[GameEvent]:
	state.current_player_index += 1
	if state.current_player_index >= state.players.size():
		state.current_player_index = 0
		state.turn += 1
	var catalog: UnitCatalog = state.rules.units
	for army: Army in state.armies_of(state.current_player().id):
		army.movement_left = army.movement_points(catalog)
	# Tiles worked on this turn are free again for whoever owns them next turn.
	state.worked_tiles.clear()
	Economy.collect(state, state.current_player().id)
	return [TurnStartedEvent.create(state.current_player().id, state.turn)]


func payload_to_dict() -> Dictionary:
	return {}
