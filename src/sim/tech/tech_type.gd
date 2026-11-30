class_name TechType
extends Resource
## One technology of the tech tree (ADR 0021). What it does is data: a technology mixes the
## effects below, so a new one that only uses these needs no new code.

@export var id: StringName = &""
@export var display_name: String = ""
## The branch of the tree it belongs to (TechCatalog.branch_names).
@export var branch: StringName = &""
## Resource id -> amount for a player with one city; more cities make it dearer
## (TechCatalog.price_for).
@export var cost: Dictionary[StringName, int] = {}
## Turns from the start of the research until it is done, at least 1.
@export var research_turns: int = 1
## Technologies that must be researched first.
@export var requires: Array[StringName] = []

@export_group("Effects")
## Troops (UnitType ids) cities can train once this is researched. A troop no technology
## names is open from the start.
@export var unlocks_unit_ids: Array[StringName] = []
## City improvements (CityImprovement ids) that can be chosen once this is researched. An
## improvement no technology names is open from the start.
@export var unlocks_improvement_ids: Array[StringName] = []
## Armies may hold this many troops more.
@export var army_size_bonus: int = 0
## Building id -> (resource id -> amount): buildings of that kind can be raised one more
## level, and a building at that level yields that much more. The technology alone changes
## no building; each is upgraded on its own (UpgradeBuildingCommand).
@export var building_yield_bonus: Dictionary[StringName, Dictionary] = {}
## Roads on tiles at a river cost no more than other roads.
@export var builds_bridges: bool = false
