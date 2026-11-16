class_name ArmyRules
extends Resource
## Rules for armies that are not tied to one unit type. Loaded from data/rules/army_rules.tres.

const DEFAULT_PATH: String = "res://data/rules/army_rules.tres"

## Most units one army may hold. Rises with research from Phase 4 on (concept decision 9).
@export var max_units_per_army: int = 0
## Units every player's first army starts with. Mountain infantry is not among them: it is
## unlocked through the tech tree (Phase 3).
@export var starting_units: Array[StringName] = []


static func load_default() -> ArmyRules:
	return load(DEFAULT_PATH) as ArmyRules
