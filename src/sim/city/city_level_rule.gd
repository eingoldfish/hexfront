class_name CityLevelRule
extends Resource
## What it takes to raise a city by one level (ADR 0018, question E).

## The city must have at least this many inhabitants.
@export var required_population: int = 0
## Resource id -> amount.
@export var cost: Dictionary[StringName, int] = {}
