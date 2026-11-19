class_name BotDifficultyLevel
extends Resource
## What one difficulty level changes for the bots (ADR 0023 F, ADR 0024 C).

## One of the Difficulty ids.
@export var id: StringName = &""
## The bots' income in percent of what the rules give them.
@export_range(1, 500) var income_percent: int = 100
## A bot attacks if it wins at least this share of its trial battles.
@export_range(0, 100) var attack_win_percent: int = 60
