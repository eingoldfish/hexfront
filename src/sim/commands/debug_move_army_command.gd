class_name DebugMoveArmyCommand
extends Command
## Playtest tool: the current player puts any army, their own or somebody else's, on any free
## tile of the map it could stand on, however far away and whether explored or not. Costs no
## movement points. Moving a bot's army next to something shows how the bot reacts.
##
## A command like any other, because every change to the state is one (CLAUDE.md rule 3);
## so it is saved and replayed correctly. Only the debug overlay offers it, and that exists
## in debug builds only. It must be refused once matches are played against other people.

const TYPE: StringName = &"debug_move_army"

var army_id: int = 0
var target: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, moving_army_id: int, target_hex: Vector2i) -> DebugMoveArmyCommand:
	var command: DebugMoveArmyCommand = DebugMoveArmyCommand.new()
	command.player_id = issuing_player_id
	command.army_id = moving_army_id
	command.target = target_hex
	return command


static func from_dict(data: Dictionary) -> DebugMoveArmyCommand:
	var hex: Array = data["target"]
	return create(int(data["player_id"]), int(data["army_id"]), Vector2i(int(hex[0]), int(hex[1])))


static func is_valid_payload(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "army_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int_array(data, "target", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
	)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if state.players.is_empty() or state.current_player().id != player_id:
		return false
	var army: Army = state.find_army(army_id)
	if army == null or state.army_at(target) != null:
		return false
	return state.map.can_land_army_stand_on(target, army.can_enter_mountains(state.rules.units))


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var events: Array[GameEvent] = [ArmyPlacedEvent.create(army, army.hex, target)]
	army.hex = target
	# The army's owner sees its new surroundings like after any move (ADR 0007).
	var explored: Array[Vector2i] = FogOfWar.reveal_around(
		state, army.owner_id, target, army.sight_radius(state.rules.units)
	)
	if not explored.is_empty():
		events.append(TilesExploredEvent.create(army.owner_id, explored))
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "target": [target.x, target.y]}
