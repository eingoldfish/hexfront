class_name ResourceCatalog
extends Resource
## All resources of the game, in the order they are shown. Loaded from
## data/resources/resource_catalog.tres.

const DEFAULT_PATH: String = "res://data/resources/resource_catalog.tres"

@export var resource_types: Array[ResourceType] = []


static func load_default() -> ResourceCatalog:
	return load(DEFAULT_PATH) as ResourceCatalog


func find(resource_id: StringName) -> ResourceType:
	for type: ResourceType in resource_types:
		if type.id == resource_id:
			return type
	return null


func has(resource_id: StringName) -> bool:
	return find(resource_id) != null


## True if every key of an amount list (a cost, a yield) is a known resource and no amount
## is negative.
func is_amount_list(amounts: Dictionary[StringName, int]) -> bool:
	for resource_id: StringName in amounts:
		if not has(resource_id) or amounts[resource_id] < 0:
			return false
	return true
