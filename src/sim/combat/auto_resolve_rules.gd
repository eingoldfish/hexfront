class_name AutoResolveRules
extends Resource
## Values of the computed battle (ADR 0015, question A). Loaded from
## data/battle/auto_resolve_rules.tres. Terrain bonuses live with the terrain data.

const DEFAULT_PATH: String = "res://data/battle/auto_resolve_rules.tres"

## Simulation steps one round of the calculation stands for. Smaller rounds make the result
## finer and the calculation longer.
@export var round_steps: int = 20
## Each troop's damage of a round varies by up to this much, up or down.
@export_range(0, 90) var spread_percent: int = 15
## Safety limit. A battle that reaches it ends with the attacker's retreat.
@export var max_rounds: int = 500


static func load_default() -> AutoResolveRules:
	return load(DEFAULT_PATH) as AutoResolveRules
