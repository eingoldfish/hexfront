class_name NavalRules
extends Resource
## Values for moving armies over water (ADR 0022). Loaded from data/rules/naval_rules.tres.
## Starting values, not balancing.

const DEFAULT_PATH: String = "res://data/rules/naval_rules.tres"

## The building an army boards its ship from.
@export var harbor_building_id: StringName = &""
## Movement points an army has per turn while it is on water: the small ship's, the same for
## every army and more than on land.
@export var ship_movement_points: int = 0
## What one tile of water costs.
@export var water_move_cost: int = 1
## Water climate id -> technology (TechType id) a player needs to sail on it. Water that is
## not listed cannot be sailed at all.
@export var water_access: Dictionary[StringName, StringName] = {}


static func load_default() -> NavalRules:
	return load(DEFAULT_PATH) as NavalRules
