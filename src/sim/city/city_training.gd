class_name CityTraining
extends RefCounted
## How cities turn orders into troops (ADR 0020). A city trains one troop of one kind at a
## time. When it is done the troop stands in the city: it joins the owner's army there, or
## becomes an army of its own. If the army in the city is full, the troop waits and the city
## trains nothing new until there is room.


## The troops this player may order, in the order of the catalog.
static func trainable_types(state: GameState, _player_id: int) -> Array[UnitType]:
	# Until the tech tree unlocks troops (ADR 0021), everything trainable is open to all.
	return state.rules.units.unit_types.filter(func(type: UnitType) -> bool: return type.is_trainable)


## Moves the training of all cities of a player one turn on. The end-turn command calls this
## for the player whose turn begins, after their income was paid.
static func advance(state: GameState, player_id: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	for city: City in state.cities_of(player_id):
		if not city.is_training():
			continue
		city.training_turns_left = maxi(city.training_turns_left - 1, 0)
		if city.training_turns_left > 0:
			continue
		var army: Army = _place(state, city)
		if army == null:
			continue
		events.append(UnitTrainedEvent.create(city, army, city.training_unit_id))
		_start_next(state, city)
	return events


## Puts the finished troop on the city's tile. Returns the army it is in now, or null if the
## army standing there has no room.
static func _place(state: GameState, city: City) -> Army:
	var type: UnitType = state.rules.units.find(city.training_unit_id)
	var army: Army = state.army_at(city.hex)
	if army == null:
		return state.add_army(city.owner_id, city.hex, [type.id] as Array[StringName])
	if army.owner_id != city.owner_id or army.units.size() >= state.rules.army.max_units_per_army:
		return null
	army.units.append(Unit.create_full(type))
	# A slower troop slows the army down at once.
	army.movement_left = mini(army.movement_left, army.movement_points(state.rules.units))
	return army


## Orders the same troop again if the city repeats and its owner can pay; otherwise the city
## is idle.
static func _start_next(state: GameState, city: City) -> void:
	var type: UnitType = state.rules.units.find(city.training_unit_id)
	var stockpile: Stockpile = state.stockpile_of(city.owner_id)
	if city.repeat_training and stockpile.can_pay(type.cost):
		stockpile.pay(type.cost)
		city.training_turns_left = maxi(type.training_turns, 1)
	else:
		city.clear_training()
