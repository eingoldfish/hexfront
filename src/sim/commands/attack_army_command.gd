class_name AttackArmyCommand
extends Command
## One of the current player's armies attacks a foreign army it can see, or a foreign city,
## by moving onto its tile (ADR 0012, question A; ADR 0018). The tile must be reachable by
## the normal movement rules. A city without an army in it is defended by its militia.
##
## The attacker walks up to the tile next to the defender and the battle is left open in
## GameState.pending_battle. From then on only a BattleResolvedCommand is legal. The attack
## uses up the attacker's movement points whatever the result.
##
## Like any move the approach is planned with what the player knows: if an army they had
## not seen stands in the way, the attacker stops in front of it and no battle begins.

const TYPE: StringName = &"attack_army"

var army_id: int = 0
## The defender's tile.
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
	if not is_turn_of(state, player_id):
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id or not state.map.contains(target):
		return false
	return ArmyMovement.plan_attack(state, army, target) != null


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	var defender: Army = state.army_at(target)
	var planned: MovePlan = ArmyMovement.plan_attack(state, army, target)
	# The approach is the planned path without its last tile, the defender's.
	var approach: MovePlan = MovePlan.create(planned.path.slice(0, planned.path.size() - 1), 0)
	var walk: MovePlan = ArmyMovement.walk(state, army, approach)
	army.hex = walk.path.back()
	army.movement_left = walk.movement_left
	for hex: Vector2i in walk.path:
		FogOfWar.reveal_around(state, player_id, hex, FogOfWar.army_sight_radius(state, army, hex))
	var events: Array[GameEvent] = []
	if walk.path.size() > 1:
		events.append(ArmyMovedEvent.create(army, walk.path))
	if walk.is_blocked:
		events.append(MoveBlockedEvent.create(army, walk.blocked_hex))
		return events
	if defender == null:
		defender = CityMilitia.call_up(state, state.city_at(target))
	state.pending_battle = PendingBattle.create(army, defender, state.next_battle_number)
	var fighting: Array[int] = [army.id, defender.id]
	state.pending_battle.attacker_support = RangedStrike.supporters(state, army.owner_id, target, fighting)
	state.pending_battle.defender_support = RangedStrike.supporters(state, defender.owner_id, target, fighting)
	state.next_battle_number += 1
	events.append(BattleStartedEvent.create(army, defender))
	return events


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id, "target": [target.x, target.y]}
