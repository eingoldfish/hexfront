class_name Army
extends RefCounted
## A group of units on one tile (concept decision 2: one army per tile). It moves as one,
## so it is as fast as its slowest unit, sees as far as its farthest-seeing unit and enters
## mountains only if every unit can.

var id: int = 0
var owner_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var units: Array[Unit] = []
var movement_left: int = 0
## A city's militia, called up for one battle (CityMilitia). It may belong to nobody.
var is_militia: bool = false
## The round in which its ranged weapons last fired, on the map or in support of a battle
## (ADR 0028); 0 if never. They fire once per round.
var fired_in_round: int = 0


## An army of full-strength troops of the given types.
static func create(
	army_id: int, owner: int, position: Vector2i, unit_type_ids: Array[StringName], catalog: UnitCatalog
) -> Army:
	var army: Army = Army.new()
	army.id = army_id
	army.owner_id = owner
	army.hex = position
	for type_id: StringName in unit_type_ids:
		army.units.append(Unit.create_full(catalog.find(type_id)))
	return army


func movement_points(catalog: UnitCatalog) -> int:
	var slowest: int = 0
	for i: int in units.size():
		var points: int = catalog.find(units[i].type_id).movement_points
		slowest = points if i == 0 else mini(slowest, points)
	return slowest


func sight_radius(catalog: UnitCatalog) -> int:
	var farthest: int = 0
	for unit: Unit in units:
		farthest = maxi(farthest, catalog.find(unit.type_id).sight_radius)
	return farthest


func can_enter_mountains(catalog: UnitCatalog) -> bool:
	return not units.is_empty() and units.all(
		func(unit: Unit) -> bool: return catalog.find(unit.type_id).can_enter_mountains
	)


## All figures of all troops together.
func figure_count() -> int:
	var total: int = 0
	for unit: Unit in units:
		total += unit.figures
	return total


func has_full_movement(catalog: UnitCatalog) -> bool:
	return movement_left == movement_points(catalog)


func to_dict() -> Dictionary:
	var unit_dicts: Array[Dictionary] = []
	for unit: Unit in units:
		unit_dicts.append(unit.to_dict())
	return {
		"id": id,
		"owner_id": owner_id,
		"hex": [hex.x, hex.y],
		"units": unit_dicts,
		"movement_left": movement_left,
		"is_militia": is_militia,
		"fired_in_round": fired_in_round,
	}


static func is_valid_dict(data: Dictionary, catalog: UnitCatalog, max_units: int) -> bool:
	if not (
		DictCheck.has_int(data, "id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int(data, "owner_id", City.NO_OWNER, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "is_militia", TYPE_BOOL)
		and DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_int(data, "movement_left", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "units", TYPE_ARRAY)
	):
		return false
	# Saves from before ranged strikes (ADR 0028) have none.
	if data.has("fired_in_round") and not DictCheck.has_int(data, "fired_in_round", 0, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var unit_dicts: Array = data["units"]
	if unit_dicts.is_empty() or unit_dicts.size() > max_units:
		return false
	return unit_dicts.all(func(u: Variant) -> bool: return u is Dictionary and Unit.is_valid_dict(u, catalog))


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> Army:
	var army: Army = Army.new()
	army.id = int(data["id"])
	army.owner_id = int(data["owner_id"])
	var position: Array = data["hex"]
	army.hex = Vector2i(int(position[0]), int(position[1]))
	army.movement_left = int(data["movement_left"])
	army.is_militia = bool(data["is_militia"])
	army.fired_in_round = int(data.get("fired_in_round", 0))
	var unit_dicts: Array = data["units"]
	for unit_data: Dictionary in unit_dicts:
		army.units.append(Unit.from_dict(unit_data))
	return army
