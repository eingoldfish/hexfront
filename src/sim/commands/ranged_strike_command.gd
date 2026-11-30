class_name RangedStrikeCommand
extends Command
## One of the current player's armies fires its guns at an enemy army it sees within range
## (ADR 0028, questions B to E). The damage is computed at once from the match's random
## stream; there is no battle view. The army may not have moved this turn and may not move
## after firing, and its guns fire once per round.

const TYPE: StringName = &"ranged_strike"

var army_id: int = 0
## The tile of the army fired at.
var target: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, firing_army_id: int, target_hex: Vector2i) -> RangedStrikeCommand:
	var command: RangedStrikeCommand = RangedStrikeCommand.new()
	command.player_id = issuing_player_id
	command.army_id = firing_army_id
	command.target = target_hex
	return command


static func from_dict(data: Dictionary) -> RangedStrikeCommand:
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
	if not is_turn_of(state, player_id) or state.pending_battle != null:
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id:
		return false
	return RangedStrike.targets(state, army).has(target)


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var victim: Army = state.army_at(target)
	var left: Array[int] = RangedStrike.fire(
		army, victim, HexMath.distance(army.hex, target), RangedStrike.cover_percent(state, army.hex, target),
		state.rules.units, state.rng
	)
	var lost: int = 0
	var survivors: Array[Unit] = []
	for i: int in victim.units.size():
		lost += victim.units[i].figures - left[i]
		victim.units[i].figures = left[i]
		if left[i] > 0:
			survivors.append(victim.units[i])
	victim.units = survivors
	RangedStrike.mark_fired(state, army)
	var events: Array[GameEvent] = [RangedStrikeEvent.create(army, victim, lost)]
	if victim.units.is_empty():
		events.append(ArmyDestroyedEvent.create(victim))
		state.remove_army(victim.id)
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "target": [target.x, target.y]}
