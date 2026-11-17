@abstract
class_name BattleAbility
extends Resource
## Something a figure can do in a battle: one building block of a unit type (ADR 0016).
##
## A unit type lists its abilities in data/units/*.tres. Each kind of ability is one small
## script with its own tests, so a troop with a new function means a new ability script and
## no change to the battle simulation. The simulation never asks which troop a figure
## belongs to, only what its abilities offer.

## Names the ability inside its unit type, e.g. for tests and debug output.
@export var id: StringName = &""
## What the view shows when the ability is used (smoke, a shell). The view looks this key up
## in its visual set and falls back to a neutral placeholder; the simulation ignores it.
@export var visual_key: StringName = &""


## What is wrong with the values, one line per problem; empty if the ability is usable.
## Content is data, so mistakes in it must surface in a test, not in the middle of a battle.
@abstract func problems() -> PackedStringArray
