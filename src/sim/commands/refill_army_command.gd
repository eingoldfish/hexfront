class_name RefillArmyCommand
extends Command
## An army of the current player standing in one of their cities gets its lost figures back
## (ADR 0018, question K). That takes the army's whole turn: it must not have moved yet and
## cannot move afterwards. Every troop costs its share of its price, by the figures missing.

const TYPE: StringName = &"refill_army"

var army_id: int = 0


static func create(issuing_player_id: int, refilled_army_id: int) -> RefillArmyCommand:
	var command: RefillArmyCommand = RefillArmyCommand.new()
	command.player_id = issuing_player_id
	command.army_id = refilled_army_id
	return command


static func from_dict(data: Dictionary) -> RefillArmyCommand:
	return create(int(data["player_id"]), int(data["army_id"]))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_int(data, "army_id", 0, DictCheck.MAX_SAFE_JSON_INT)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var army: Army = state.find_army(army_id)
	if army == null or army.owner_id != player_id or army.is_militia:
		return false
	if not can_refill_here(state, army):
		return false
	return state.stockpile_of(player_id).can_pay(cost(state, army))


## True if the army stands in a city of its owner, has not moved this turn and misses
## figures. What it costs is cost().
static func can_refill_here(state: GameState, army: Army) -> bool:
	var city: City = state.city_at(army.hex)
	if city == null or city.owner_id != army.owner_id:
		return false
	if not army.has_full_movement(state.rules.units) or army.movement_left <= 0:
		return false
	return missing_figures(state, army) > 0


static func missing_figures(state: GameState, army: Army) -> int:
	var missing: int = 0
	for unit: Unit in army.units:
		missing += state.rules.units.find(unit.type_id).full_figures() - unit.figures
	return missing


## What refilling the whole army costs: for every troop its price times the share of its
## figures that is missing, rounded up per resource.
static func cost(state: GameState, army: Army) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for unit: Unit in army.units:
		var type: UnitType = state.rules.units.find(unit.type_id)
		var full: int = type.full_figures()
		var missing: int = full - unit.figures
		if missing <= 0:
			continue
		for resource_id: StringName in type.cost:
			@warning_ignore("integer_division")
			var share: int = (type.cost[resource_id] * missing + full - 1) / full
			total[resource_id] = total.get(resource_id, 0) + share
	return total


func apply(state: GameState) -> Array[GameEvent]:
	var army: Army = state.find_army(army_id)
	state.stockpile_of(player_id).pay(cost(state, army))
	for unit: Unit in army.units:
		unit.figures = state.rules.units.find(unit.type_id).full_figures()
	army.movement_left = 0
	return [ArmyReorganizedEvent.create(player_id, army.hex)]


func payload_to_dict() -> Dictionary:
	return {"army_id": army_id}
