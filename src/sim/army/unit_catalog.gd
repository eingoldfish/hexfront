class_name UnitCatalog
extends Resource
## All unit types of the game. Loaded from data/units/unit_catalog.tres.

const DEFAULT_PATH: String = "res://data/units/unit_catalog.tres"

@export var unit_types: Array[UnitType] = []


static func load_default() -> UnitCatalog:
	return load(DEFAULT_PATH) as UnitCatalog


## The unit type with this id, or null.
func find(type_id: StringName) -> UnitType:
	for unit_type: UnitType in unit_types:
		if unit_type.id == type_id:
			return unit_type
	return null
