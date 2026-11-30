class_name EndTurnCommand
extends Command
## The current player finishes their move; play passes to the next player, whose armies get
## their full movement points back, whose cities pay their income (ADR 0019) and whose
## troops in training and research get a turn closer to being done (ADR 0020, ADR 0021). After the last player a
## new turn (round) begins.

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
	# Players who are out are passed over (ADR 0023). The player ending the turn is still
	# in, so the search always ends.
	for _i: int in state.players.size():
		state.current_player_index += 1
		if state.current_player_index >= state.players.size():
			state.current_player_index = 0
			state.turn += 1
		if not state.current_player().is_eliminated:
			break
	for army: Army in state.armies_of(state.current_player().id):
		army.movement_left = SeaTravel.turn_movement(state, army)
	# Tiles worked on this turn are free again for whoever owns them next turn.
	state.worked_tiles.clear()
	# The morale first: a city in trouble pays less tax right away (ADR 0027).
	Morale.advance(state, state.current_player().id)
	Economy.collect(state, state.current_player().id)
	var events: Array[GameEvent] = [TurnStartedEvent.create(state.current_player().id, state.turn)]
	# After the income, so a city that repeats its training can pay for the next troop.
	events.append_array(CityTraining.advance(state, state.current_player().id))
	events.append_array(Research.advance(state, state.current_player().id))
	# A new army in a city sees from the start.
	FogOfWar.reveal_visible(state, state.current_player().id)
	return events


func payload_to_dict() -> Dictionary:
	return {}
