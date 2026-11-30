class_name CityImprovement
extends Resource
## One of the improvements a player chooses between whenever a city is raised a level
## (ADR 0018, question E). A city can have each improvement once. What it does is data, so a
## new improvement that only mixes these effects needs no new code.

@export var id: StringName = &""
@export var display_name: String = ""
## Resource id -> amount the city's owner gets at the start of each of their turns.
@export var yield_per_turn: Dictionary[StringName, int] = {}
## Troops of militia on top of what the city's level gives.
@export var extra_militia_units: int = 0
## Tiles the city sees farther.
@export var extra_sight: int = 0
## Protection for whoever defends the city in a computed battle, on top of the terrain's.
@export var defense_bonus_percent: int = 0
## A wall with gates surrounds the town in a played battle on the city's tile.
@export var has_wall: bool = false
## Raises the target of the city's morale (ADR 0027, question B).
@export var morale_bonus: int = 0
