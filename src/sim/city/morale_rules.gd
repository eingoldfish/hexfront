class_name MoraleRules
extends Resource
## Values for the morale of cities (ADR 0027). Loaded from data/rules/morale_rules.tres.
## Starting values, not balancing.

const DEFAULT_PATH: String = "res://data/rules/morale_rules.tres"

@export_group("Scale")
@export var min_morale: int = 0
@export var max_morale: int = 100
## Morale moves towards its target by at most this much per round (question A).
@export var drift_per_round: int = 5

@export_group("Factors")
## The target before any factor (question B).
@export var base: int = 60
## A conquered city starts this much lower …
@export var conquered_penalty: int = 30
## … and gets over it by this much each round.
@export var conquered_recovery_per_round: int = 3
@export var capital_bonus: int = 15
## While the owner has none of this resource left, every city of theirs suffers.
@export var hunger_resource_id: StringName = &"food"
@export var hunger_penalty: int = 20
## While an army of another player stands in the city's territory.
@export var enemy_in_territory_penalty: int = 10
## Every so many tiles to the owner's capital cost this much, up to the maximum. A player
## without a capital pays the maximum.
@export var distance_step_tiles: int = 5
@export var distance_penalty_per_step: int = 2
@export var distance_penalty_max: int = 15

@export_group("Garrison")
## Below each of these values one more troop must stand in the city (question C): with
## [70, 50, 30], 1 troop below 70, 2 below 50, 3 below 30.
@export var garrison_thresholds: Array[int] = []
## Every troop missing from the garrison costs this much each round, even below the target.
@export var unrest_penalty_per_missing_troop: int = 5

@export_group("Effects")
## Below this morale the inhabitants pay only part of their tax (question D) …
@export var low_morale_below: int = 30
## … this share of it, in percent.
@export var low_morale_tax_percent: int = 50


static func load_default() -> MoraleRules:
	return load(DEFAULT_PATH) as MoraleRules


## Troops that must stand in a city with this morale.
func required_garrison(morale: int) -> int:
	var troops: int = 0
	for threshold: int in garrison_thresholds:
		if morale < threshold:
			troops += 1
	return troops
