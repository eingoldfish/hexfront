class_name BotProfile
extends Resource
## A bent a bot can have (ADR 0024, question F): what it spends on first and how boldly it
## attacks. Which bot gets which follows from the match's seed.

@export var id: StringName = &""
## What the bot looks at first when it has resources to spend: the StrategyBot.SPEND_* ids in
## the order it tries them. Ids left out are tried afterwards in the bot's own order.
@export var spend_order: Array[StringName] = []
## Added to the share of trial battles the bot wants to win before it attacks. Negative
## makes it bolder.
@export_range(-50, 50) var attack_win_percent_offset: int = 0
## Improvements (CityImprovement ids) it picks first after a city upgrade.
@export var improvement_order: Array[StringName] = []
