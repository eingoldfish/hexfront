class_name EconomyRules
extends Resource
## Values of the economy that belong to no single building (ADR 0019). Loaded from
## data/rules/economy_rules.tres. Starting values, not balancing.

const DEFAULT_PATH: String = "res://data/rules/economy_rules.tres"

@export_group("Population")
## Inhabitants of a city without any building.
@export var base_population: int = 0
## The resource a city's population pays as tax …
@export var tax_resource_id: StringName = &""
## … and how much of it per inhabitant and turn.
@export var tax_per_population: int = 0

@export_group("Start")
## Resource id -> amount every player starts with.
@export var starting_stockpile: Dictionary[StringName, int] = {}

@export_group("Buildings")
## Resource id -> amount for tearing down a building (DemolishBuildingCommand).
@export var demolish_cost: Dictionary[StringName, int] = {}

@export_group("Debug")
## How much of every resource the playtest switch "unlimited resources" keeps in the
## stockpile (DebugFillStockpileCommand).
@export var debug_fill_amount: int = 0

@export_group("Roads")
## Resource id -> amount for one tile of road …
@export var road_cost: Dictionary[StringName, int] = {}
## … and what a tile next to a river costs on top (the bridge).
@export var road_river_extra_cost: Dictionary[StringName, int] = {}


static func load_default() -> EconomyRules:
	return load(DEFAULT_PATH) as EconomyRules


## What a road on `hex` costs.
func road_cost_at(map: HexMap, hex: Vector2i) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = road_cost.duplicate()
	for neighbour: Vector2i in HexMath.neighbors(hex):
		if map.contains(neighbour) and map.has_river(hex, neighbour):
			for resource_id: StringName in road_river_extra_cost:
				total[resource_id] = total.get(resource_id, 0) + road_river_extra_cost[resource_id]
			break
	return total
