class_name Unit
extends RefCounted
## One troop inside an army: its type and how many hit points its squad has left. Losses from
## a battle stay with it on the world map (ADR 0010).

var type_id: StringName = &""
var hit_points: int = 0


## A fresh troop of this type at full strength.
static func create(type: UnitType) -> Unit:
	var unit: Unit = Unit.new()
	unit.type_id = type.id
	unit.hit_points = type.max_hit_points()
	return unit


func to_dict() -> Dictionary:
	return {"type": String(type_id), "hp": hit_points}


## A saved troop must be of a known type and alive, with no more hit points than a full squad.
static func is_valid_dict(data: Dictionary, units: UnitCatalog) -> bool:
	if not DictCheck.has_type(data, "type", TYPE_STRING):
		return false
	var type: UnitType = units.find(StringName(data["type"]))
	return type != null and DictCheck.has_int(data, "hp", 1, type.max_hit_points())


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> Unit:
	var unit: Unit = Unit.new()
	unit.type_id = StringName(String(data["type"]))
	unit.hit_points = int(data["hp"])
	return unit
