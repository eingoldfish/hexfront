class_name Unit
extends RefCounted
## One troop inside an army. For now only its type; hit points and other combat state follow
## with the combat formula ADR in Phase 2.

var type_id: StringName = &""


static func create(unit_type_id: StringName) -> Unit:
	var unit: Unit = Unit.new()
	unit.type_id = unit_type_id
	return unit


func to_dict() -> Dictionary:
	return {"type": String(type_id)}


static func is_valid_dict(data: Dictionary, units: UnitCatalog) -> bool:
	return DictCheck.has_type(data, "type", TYPE_STRING) and units.find(StringName(data["type"])) != null


static func from_dict(data: Dictionary) -> Unit:
	return create(StringName(String(data["type"])))
