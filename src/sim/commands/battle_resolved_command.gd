class_name BattleResolvedCommand
extends Command
## The result of the open battle, written back to the world map (ADR 0002, ADR 0009).
##
## It carries the outcome, not the course of the battle: a played battle and a computed one
## both end in this command, and saves and replays use the result as it is.
##
## - Attacker wins: the defending army is gone and the attacker moves onto its tile.
## - Defender wins: the attacking army is destroyed, or it retreated and stays where it was.
## - Surviving troops keep their losses; the attacker has no movement points left.

const TYPE: StringName = &"battle_resolved"

var winner_side: int = BattleSim.DEFENDER
var attacker_retreated: bool = false
## Hit points left per troop, in the order of the army's units; 0 for a destroyed troop.
var attacker_hit_points: Array[int] = []
var defender_hit_points: Array[int] = []


static func create(
	issuing_player_id: int, winning_side: int, retreated: bool, attacker_hp: Array[int], defender_hp: Array[int]
) -> BattleResolvedCommand:
	var command: BattleResolvedCommand = BattleResolvedCommand.new()
	command.player_id = issuing_player_id
	command.winner_side = winning_side
	command.attacker_retreated = retreated
	command.attacker_hit_points = attacker_hp
	command.defender_hit_points = defender_hp
	return command


static func from_dict(data: Dictionary) -> BattleResolvedCommand:
	var attacker_hp: Array[int] = []
	for value: Variant in data["attacker_hp"]:
		attacker_hp.append(int(value))
	var defender_hp: Array[int] = []
	for value: Variant in data["defender_hp"]:
		defender_hp.append(int(value))
	return create(int(data["player_id"]), int(data["winner_side"]), bool(data["attacker_retreated"]), attacker_hp, defender_hp)


static func is_valid_payload(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "winner_side", BattleSim.ATTACKER, BattleSim.DEFENDER):
		return false
	if not DictCheck.has_type(data, "attacker_retreated", TYPE_BOOL):
		return false
	for key: String in ["attacker_hp", "defender_hp"]:
		if not DictCheck.has_type(data, key, TYPE_ARRAY):
			return false
		for value: Variant in data[key]:
			if not DictCheck.is_int_in_range(value, 0, DictCheck.MAX_SAFE_JSON_INT):
				return false
	return true


func get_type() -> StringName:
	return TYPE


## The result must fit the open battle: one value per troop, nobody gains hit points, and
## the winner and the losses agree with each other.
func validate(state: GameState) -> bool:
	if state.players.is_empty() or state.current_player().id != player_id or state.pending_battle == null:
		return false
	var attacker: Army = state.find_army(state.pending_battle.attacker_army_id)
	var defender: Army = state.find_army(state.pending_battle.defender_army_id)
	if attacker == null or defender == null or attacker.owner_id != player_id:
		return false
	if not _fits(attacker, attacker_hit_points) or not _fits(defender, defender_hit_points):
		return false
	var attacker_alive: bool = attacker_hit_points.any(func(hp: int) -> bool: return hp > 0)
	var defender_alive: bool = defender_hit_points.any(func(hp: int) -> bool: return hp > 0)
	if winner_side == BattleSim.ATTACKER:
		return attacker_alive and not defender_alive and not attacker_retreated
	if winner_side != BattleSim.DEFENDER:
		return false
	# The attack failed. Either the attacker was wiped out (in rare cases together with the
	# last defender, when both fall in the same moment), or it got away with survivors.
	if not attacker_alive:
		return not attacker_retreated
	return attacker_retreated and defender_alive


func apply(state: GameState) -> Array[GameEvent]:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	var catalog: UnitCatalog = state.rules.units
	var report: BattleResolvedEvent = BattleResolvedEvent.new()
	report.battle_id = battle.id
	report.hex = defender.hex
	report.attacker_owner_id = attacker.owner_id
	report.defender_owner_id = defender.owner_id
	report.attacker_retreated = attacker_retreated
	report.winner_id = attacker.owner_id if winner_side == BattleSim.ATTACKER else defender.owner_id
	report.attacker_figures_lost = _take_losses(attacker, attacker_hit_points, catalog)
	report.defender_figures_lost = _take_losses(defender, defender_hit_points, catalog)
	state.pending_battle = null
	var events: Array[GameEvent] = [report]
	for army: Army in [attacker, defender]:
		if army.units.is_empty():
			events.append(ArmyDestroyedEvent.create(army))
			state.remove_army(army.id)
	if winner_side == BattleSim.ATTACKER:
		# The victor takes the field.
		var route: Array[Vector2i] = [attacker.hex, defender.hex]
		attacker.hex = defender.hex
		events.append(ArmyMovedEvent.create(attacker, route))
		var explored: Array[Vector2i] = FogOfWar.reveal_around(
			state, attacker.owner_id, attacker.hex, attacker.sight_radius(catalog)
		)
		if not explored.is_empty():
			events.append(TilesExploredEvent.create(attacker.owner_id, explored))
	attacker.movement_left = 0
	return events


func payload_to_dict() -> Dictionary:
	return {
		"winner_side": winner_side,
		"attacker_retreated": attacker_retreated,
		"attacker_hp": attacker_hit_points,
		"defender_hp": defender_hit_points,
	}


static func _fits(army: Army, hit_points: Array[int]) -> bool:
	if hit_points.size() != army.units.size():
		return false
	for i: int in hit_points.size():
		if hit_points[i] < 0 or hit_points[i] > army.units[i].hit_points:
			return false
	return true


## Sets the troops' hit points, removes the destroyed ones and returns the figures lost.
static func _take_losses(army: Army, hit_points: Array[int], catalog: UnitCatalog) -> int:
	var figures_lost: int = 0
	var survivors: Array[Unit] = []
	for i: int in army.units.size():
		var unit: Unit = army.units[i]
		var type: UnitType = catalog.find(unit.type_id)
		figures_lost += type.figures_alive(unit.hit_points) - type.figures_alive(hit_points[i])
		unit.hit_points = hit_points[i]
		if unit.hit_points > 0:
			survivors.append(unit)
	army.units = survivors
	return figures_lost
