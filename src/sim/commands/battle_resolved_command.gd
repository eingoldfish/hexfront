class_name BattleResolvedCommand
extends Command
## Ends the pending battle with its result (ADR 0002, ADR 0012). A played battle and the
## computed one (AutoResolve) both end with this command; saves and replays keep only it,
## the battle itself is never run again.
##
## The result is the outcome and how many figures each troop of both armies has left.
## Troops without figures leave their army, armies without troops leave the map. An attacker
## who wins on the tile of a foreign city takes the city (ADR 0018). A militia goes home
## whatever the result.
##
## `player_id` is the attacker's owner: the battle happens in their turn.

const TYPE: StringName = &"battle_resolved"

## One of the BattleOutcome ids.
var outcome: StringName = &""
## Figures left per troop, in the order of the army's units.
var attacker_figures: Array[int] = []
var defender_figures: Array[int] = []
## Supporting armies whose guns fired in this battle (ADR 0028, G); they have used their
## shot for the round.
var fired_army_ids: Array[int] = []


static func create(
	attacker_owner_id: int, battle_outcome: StringName, attacker_left: Array[int], defender_left: Array[int]
) -> BattleResolvedCommand:
	var command: BattleResolvedCommand = BattleResolvedCommand.new()
	command.player_id = attacker_owner_id
	command.outcome = battle_outcome
	command.attacker_figures = attacker_left
	command.defender_figures = defender_left
	return command


static func from_dict(data: Dictionary) -> BattleResolvedCommand:
	var attacker_left: Array[int] = []
	attacker_left.assign((data["attacker_figures"] as Array).map(func(v: Variant) -> int: return int(v)))
	var defender_left: Array[int] = []
	defender_left.assign((data["defender_figures"] as Array).map(func(v: Variant) -> int: return int(v)))
	var command: BattleResolvedCommand = create(int(data["player_id"]), StringName(String(data["outcome"])), attacker_left, defender_left)
	command.fired_army_ids.assign((data.get("fired_army_ids", []) as Array).map(func(v: Variant) -> int: return int(v)))
	return command


static func is_valid_payload(data: Dictionary) -> bool:
	if not DictCheck.has_type(data, "outcome", TYPE_STRING):
		return false
	for key: String in ["attacker_figures", "defender_figures", "fired_army_ids"]:
		# Commands from before ranged strikes (ADR 0028) have no fired armies.
		if key == "fired_army_ids" and not data.has(key):
			continue
		if not DictCheck.has_type(data, key, TYPE_ARRAY):
			return false
		for value: Variant in data[key]:
			if not DictCheck.is_int_in_range(value, 0, DictCheck.MAX_SAFE_JSON_INT):
				return false
	return true


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	var battle: PendingBattle = state.pending_battle
	if battle == null or state.players.is_empty() or state.current_player().id != player_id:
		return false
	if not battle.matches(state):
		return false
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	if attacker == null or defender == null or attacker.owner_id != player_id:
		return false
	if not _fits(attacker, attacker_figures) or not _fits(defender, defender_figures):
		return false
	for army_id: int in fired_army_ids:
		if not battle.supporters().has(army_id) or state.find_army(army_id) == null:
			return false
	var attacker_alive: bool = attacker_figures.any(func(left: int) -> bool: return left > 0)
	var defender_alive: bool = defender_figures.any(func(left: int) -> bool: return left > 0)
	# The outcome must agree with who is left: a winner lives, a loser does not.
	match outcome:
		BattleOutcome.ATTACKER_WON:
			return attacker_alive and not defender_alive
		BattleOutcome.DEFENDER_WON:
			return defender_alive and not attacker_alive
		BattleOutcome.ATTACKER_RETREATED:
			return attacker_alive and defender_alive
	return false


## One entry per troop, and no troop comes out of a battle with more figures than it had.
static func _fits(army: Army, figures_left: Array[int]) -> bool:
	if figures_left.size() != army.units.size():
		return false
	for i: int in figures_left.size():
		if figures_left[i] < 0 or figures_left[i] > army.units[i].figures:
			return false
	return true


func apply(state: GameState) -> Array[GameEvent]:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	var resolved: BattleResolvedEvent = BattleResolvedEvent.create(outcome, attacker, defender, battle.hex)
	resolved.attacker_figures_lost = _apply_losses(attacker, attacker_figures)
	resolved.defender_figures_lost = _apply_losses(defender, defender_figures)
	var events: Array[GameEvent] = [resolved]
	for army_id: int in fired_army_ids:
		RangedStrike.mark_fired(state, state.find_army(army_id))
	state.pending_battle = null
	# An attack uses up the attacker's turn (ADR 0012, question E).
	attacker.movement_left = 0
	for army: Army in [defender, attacker]:
		if army.units.is_empty():
			events.append(ArmyDestroyedEvent.create(army))
			state.remove_army(army.id)
	if defender.is_militia and state.find_army(defender.id) != null:
		state.remove_army(defender.id)
	if outcome == BattleOutcome.ATTACKER_WON:
		attacker.hex = battle.hex
		FogOfWar.reveal_around(state, attacker.owner_id, attacker.hex, FogOfWar.army_sight_radius(state, attacker, attacker.hex))
		events.append(ArmyMovedEvent.create(attacker, [battle.origin_hex, battle.hex] as Array[Vector2i]))
		var city: City = ArmyMovement.foreign_city_at(state, attacker.owner_id, battle.hex)
		if city != null:
			var previous_owner_id: int = city.owner_id
			city.owner_id = attacker.owner_id
			# The people of a conquered city start at their target, conquest included.
			city.morale = City.MORALE_UNSET
			city.conquered_round = state.turn
			# The troop in training is lost with the city, unpaid for the new owner.
			city.clear_training()
			resolved.captured_city_id = city.id
			# The new owner sees what the city sees.
			FogOfWar.reveal_visible(state, attacker.owner_id)
			events.append(CityCapturedEvent.create(city, previous_owner_id))
			# A city changed hands: somebody may be out, somebody may have won.
			events.append_array(Victory.update(state))
	return events


## Sets the figures left and drops troops without any. Returns the figures lost.
static func _apply_losses(army: Army, figures_left: Array[int]) -> int:
	var lost: int = 0
	var survivors: Array[Unit] = []
	for i: int in army.units.size():
		lost += army.units[i].figures - figures_left[i]
		army.units[i].figures = figures_left[i]
		if figures_left[i] > 0:
			survivors.append(army.units[i])
	army.units = survivors
	return lost


func payload_to_dict() -> Dictionary:
	return {
		"outcome": String(outcome),
		"attacker_figures": attacker_figures.duplicate(),
		"defender_figures": defender_figures.duplicate(),
		"fired_army_ids": fired_army_ids.duplicate(),
	}
