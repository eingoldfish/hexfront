class_name Unit
extends RefCounted
## One troop inside an army: its type and how many of its figures are left. Between battles
## only the number of figures is kept; a surviving figure is fit again (ADR 0012, question D).

var type_id: StringName = &""
## Figures still alive, 1 up to the full number of the unit type. A troop that loses its last
## figure is removed from its army.
var figures: int = 1


## A troop of this type with `figure_count` figures.
static func create(unit_type_id: StringName, figure_count: int) -> Unit:
	var unit: Unit = Unit.new()
	unit.type_id = unit_type_id
	unit.figures = figure_count
	return unit


## A troop at full strength.
static func create_full(unit_type: UnitType) -> Unit:
	return create(unit_type.id, unit_type.full_figures())


func to_dict() -> Dictionary:
	return {"type": String(type_id), "figures": figures}


static func is_valid_dict(data: Dictionary, units: UnitCatalog) -> bool:
	if not DictCheck.has_type(data, "type", TYPE_STRING):
		return false
	var unit_type: UnitType = units.find(StringName(data["type"]))
	return unit_type != null and DictCheck.has_int(data, "figures", 1, unit_type.full_figures())


static func from_dict(data: Dictionary) -> Unit:
	return create(StringName(String(data["type"])), int(data["figures"]))
