class_name BattleRules
extends Resource
## Rules of a battle that are not tied to one unit type (ADR 0009, ADR 0010). Loaded from
## data/rules/battle_rules.tres. Distances are centimetres, times are battle steps.

const DEFAULT_PATH: String = "res://data/rules/battle_rules.tres"

@export_group("Time and space")
## Battle steps per second of normal play. The view runs more per second when fast-forwarding.
@export var steps_per_second: int = 0
@export var arena_width: int = 0
@export var arena_height: int = 0

@export_group("Arena from the world map tile")
## Where the two sides line up, in percent of the arena width from the attacker's edge.
@export var attacker_deploy_percent: int = 0
@export var defender_deploy_percent: int = 0
## Clumps of trees on a forest tile and on open ground ("a few places to take cover").
@export var forest_clumps: int = 0
@export var open_ground_clumps: int = 0
@export var clump_radius_min: int = 0
@export var clump_radius_max: int = 0
## Hills on a hilly tile; they lie around the defender, who holds the high ground.
@export var hill_count: int = 0
@export var hill_radius: int = 0
## A river on the edge the attacker crosses runs across the arena between the two sides.
@export var river_width: int = 0
@export var river_position_percent: int = 0

@export_group("Fire")
## Shots at targets farther away than this share of the weapon's range are less accurate…
@export var long_range_start_percent: int = 0
## …and hit with this share of the normal accuracy.
@export var long_range_accuracy_percent: int = 0
## Steps an artillery shell flies before it lands where the target stood when it was fired.
@export var shell_flight_steps: int = 0

@export_group("Terrain")
## Accuracy against a squad standing in forest, in percent of the normal accuracy.
@export var forest_accuracy_percent: int = 0
## Range of a squad standing on a hill, in percent of its normal range.
@export var hill_range_percent: int = 0
## Speed of a squad wading through a river, in percent of its normal speed.
@export var river_speed_percent: int = 0

@export_group("Battle AI")
## Steps between two rounds of orders from the battle AI.
@export var ai_think_interval: int = 0

@export_group("End of battle")
## Share of each surviving squad's hit points an attacker loses on top when it retreats.
@export var retreat_loss_percent: int = 0
## Safety stop for battles computed without a player: after this many steps the attacker
## counts as retreating. Played battles have no time limit (ADR 0009).
@export var max_auto_steps: int = 0


static func load_default() -> BattleRules:
	return load(DEFAULT_PATH) as BattleRules
