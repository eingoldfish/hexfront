class_name BattleRules
extends Resource
## Values of the played battle that do not belong to one troop (ADR 0015). Loaded from
## data/battle/battle_rules.tres. Distances are centimetres, times simulation steps.

const DEFAULT_PATH: String = "res://data/battle/battle_rules.tres"

## Simulation steps per second of battle at normal speed. The view runs more of them per
## second when the player fast-forwards; the result does not depend on that.
@export var steps_per_second: int = 10
## A figure decides anew every so many steps. Figures take turns, so the work is spread
## evenly (ADR 0015, question F). Orders of the player take effect at once.
@export var think_interval_steps: int = 5
## Beyond this share of a weapon's range, shots are less accurate.
@export_range(1, 100) var long_range_start_percent: int = 66
@export_range(1, 100) var long_range_accuracy_percent: int = 60
## A figure counts as arrived within this distance of where it was sent.
@export var arrive_distance_cm: int = 120
## Gap between figures placed at the start and between the places of a move order.
@export var formation_gap_cm: int = 60
## Share of the attacker's living figures lost when retreating (ADR 0012, question C).
@export_range(0, 100) var retreat_loss_percent: int = 25

## Guns beyond the battle site that support it (ADR 0028, H): the steps their shells fly
## after the call, the steps between two guns of one battery, and how far a shell may land
## from the point aimed at.
@export var support_flight_steps: int = 30
@export var support_volley_gap_steps: int = 2
@export var support_scatter_cm: int = 400


static func load_default() -> BattleRules:
	return load(DEFAULT_PATH) as BattleRules
