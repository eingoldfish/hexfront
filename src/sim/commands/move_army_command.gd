class_name MoveArmyCommand
extends Command
## Moves one of the current player's armies to a tile it can reach this turn. The route is
## the cheapest path, recomputed in apply(), so the command only stores the target and stays
## valid for replays as long as the rules do not change.
##
## The move is planned with what the player knows. If an army they had not seen stands on
## the route, the army stops in front of it and keeps the points it did not use (ADR 0007,
## addendum). Events: ArmyMovedEvent with the tiles really walked, MoveBlockedEvent if stopped.

const TYPE: StringName = &"move_army"

var army_id: int = 0
var target: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, moving_army_id: int, target_hex: Vector2i) -> MoveArmyCommand:
	var command: MoveArmyCommand = MoveArmyCommand.new()
	command.player_id = issuing_player_id
	command.army_id = moving_army_id
	command.target = target_hex
	return command


static func from_dict(data: Dictionary) -> MoveArmyCommand:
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
	if army == null or army.owner_id != player_id or not state.map.contains(target):
		return false
	return ArmyMovement.plan(state, army, target) != null


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var walk: MovePlan = ArmyMovement.walk(state, army, ArmyMovement.plan(state, army, target))
	var route: Array[Vector2i] = walk.path
	army.movement_left = walk.movement_left
	army.hex = route.back()
	# Everything the army sees along the way becomes explored (ADR 0007).
	var sight: int = army.sight_radius(state.rules.units)
	for hex: Vector2i in route:
		FogOfWar.reveal_around(state, player_id, hex, sight)
	var events: Array[GameEvent] = []
	if route.size() > 1:
		events.append(ArmyMovedEvent.create(army, route))
	if walk.is_blocked:
		events.append(MoveBlockedEvent.create(army, walk.blocked_hex))
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "target": [target.x, target.y]}
