class_name BuildingCatalog
extends Resource
## All buildings and actions of the game, in the order they are offered. Loaded from
## data/buildings/building_catalog.tres.

const DEFAULT_PATH: String = "res://data/buildings/building_catalog.tres"

@export var building_types: Array[BuildingType] = []


static func load_default() -> BuildingCatalog:
	return load(DEFAULT_PATH) as BuildingCatalog


func find(building_id: StringName) -> BuildingType:
	for type: BuildingType in building_types:
		if type.id == building_id:
			return type
	return null
