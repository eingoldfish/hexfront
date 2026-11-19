class_name MoveUnitsCommand
extends Command
## Some troops of one of the current player's armies move on their own (ADR 0020, questions
## F and G). To a free tile they become a new army: the army is split. Onto an own army with
## room they join it; with all troops of the army that merges the two armies.
##
## The troops move by the normal rules, with their own movement less what their army has
## already used this turn. Whoever joins
## an army cannot give it movement: the army keeps the smaller amount of the two.
##
## Like any move this is planned with what the player knows. If an army they had not seen
## stands in the way, the troops stop in front of it, as an army of their own.

const TYPE: StringName = &"move_units"

var army_id: int = 0
## Indices into the army's troops.
var unit_indices: Array[int] = []
var target: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, from_army_id: int, indices: Array[int], target_hex: Vector2i) -> MoveUnitsCommand:
	var command: MoveUnitsCommand = MoveUnitsCommand.new()
	command.player_id = issuing_player_id
	command.army_id = from_army_id
	command.unit_indices = indices.duplicate()
	command.target = target_hex
	return command


static func from_dict(data: Dictionary) -> MoveUnitsCommand:
	var indices: Array[int] = []
	indices.assign((data["unit_indices"] as Array).map(func(v: Variant) -> int: return int(v)))
	var hex: Array = data["target"]
	return create(int(data["player_id"]), int(data["army_id"]), indices, Vector2i(int(hex[0]), int(hex[1])))


static func is_valid_payload(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "army_id", 0, DictCheck.MAX_SAFE_JSON_INT):
		return false
	if not DictCheck.has_int_array(data, "target", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS):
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
	if army == null or army.owner_id != player_id or not state.map.contains(target):
		return false
	return ArmySplit.plan(state, army, unit_indices, target) != null


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var part: Army = ArmySplit.detachment(state, army, unit_indices)
	var planned: MovePlan = ArmySplit.plan(state, army, unit_indices, target)
	var host: Army = state.army_at(target)
	# Onto an own army the troops walk up to the tile before it, like an attacker.
	var way: MovePlan = planned if host == null else MovePlan.create(planned.path.slice(0, planned.path.size() - 1), planned.movement_left)
	var walk: MovePlan = ArmyMovement.walk(state, part, way)
	for hex: Vector2i in walk.path:
		FogOfWar.reveal_around(state, player_id, hex, FogOfWar.army_sight_radius(state, part, hex))
	var events: Array[GameEvent] = []
	if walk.is_blocked:
		events.append(MoveBlockedEvent.create(army, walk.blocked_hex))
		# Stopped before leaving: nothing happened. Stopped on the way: a new army there.
		if walk.path.size() <= 1 or unit_indices.size() == army.units.size():
			if walk.path.size() > 1:
				army.hex = walk.path.back()
				army.movement_left = walk.movement_left
				events.push_front(ArmyMovedEvent.create(army, walk.path))
			return events
		host = null
	_take_units_out(army)
	if host != null:
		host.units.append_array(part.units)
		# The troops walked up to the host and into it; the view plays that walk.
		var joined_route: Array[Vector2i] = walk.path.duplicate()
		joined_route.append(target)
		events.append(TroopsJoinedEvent.create(player_id, host, joined_route, part.units.size()))
		host.movement_left = mini(mini(host.movement_left, planned.movement_left), host.movement_points(state.rules.units))
	else:
		var formed: Army = state.add_army(player_id, walk.path.back(), [] as Array[StringName])
		formed.units = part.units
		formed.movement_left = walk.movement_left
		# The new army walked here from the old one's tile; the view plays that walk.
		events.append(ArmyMovedEvent.create(formed, walk.path))
	if army.units.is_empty():
		state.remove_army(army.id)
	events.push_front(ArmyReorganizedEvent.create(player_id, target if host != null else walk.path.back()))
	return events


func _take_units_out(army: Army) -> void:
	var staying: Array[Unit] = []
	for i: int in army.units.size():
		if not unit_indices.has(i):
			staying.append(army.units[i])
	army.units = staying


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "unit_indices": unit_indices.duplicate(), "target": [target.x, target.y]}
