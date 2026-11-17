class_name AttackArmyCommand
extends Command
## One of the current player's armies attacks a foreign army it sees (ADR 0009).
##
## The army walks up to the tile in front of the enemy and the battle opens there. From then
## on the match waits for a BattleResolvedCommand. Should an army its owner had not seen
## block the way, the attacker stops in front of that one and no battle starts
## (ADR 0007, addendum).

const TYPE: StringName = &"attack_army"

var army_id: int = 0
## The tile of the army under attack.
var target: Vector2i = Vector2i.ZERO


static func create(issuing_player_id: int, attacking_army_id: int, target_hex: Vector2i) -> AttackArmyCommand:
	var command: AttackArmyCommand = AttackArmyCommand.new()
	command.player_id = issuing_player_id
	command.army_id = attacking_army_id
	command.target = target_hex
	return command


static func from_dict(data: Dictionary) -> AttackArmyCommand:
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
	if not Command.may_act(state, player_id):
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id or not state.map.contains(target):
		return false
	return ArmyMovement.plan_attack(state, army, target) != null


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var planned: MovePlan = ArmyMovement.plan_attack(state, army, target)
	var approach: Array[Vector2i] = planned.path.slice(0, planned.path.size() - 1)
	var walked: MovePlan = ArmyMovement.walk(state, army, MovePlan.create(approach, planned.movement_left))
	var events: Array[GameEvent] = []
	army.movement_left = walked.movement_left
	army.hex = walked.path.back()
	if walked.path.size() > 1:
		events.append(ArmyMovedEvent.create(army, walked.path))
	var sight: int = army.sight_radius(state.rules.units)
	var explored: Array[Vector2i] = []
	for hex: Vector2i in walked.path:
		explored.append_array(FogOfWar.reveal_around(state, player_id, hex, sight))
	if not explored.is_empty():
		events.append(TilesExploredEvent.create(player_id, explored))
	if walked.path.size() < approach.size():
		events.append(MoveBlockedEvent.create(army, approach[walked.path.size()]))
		return events
	var defender: Army = state.army_at(target)
	state.pending_battle = PendingBattle.create(state.next_battle_id, army.id, defender.id)
	state.next_battle_id += 1
	events.append(BattleStartedEvent.create(state.pending_battle, army, defender))
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "target": [target.x, target.y]}
