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


## Damage in hundredths of a hit point that one figure is expected to deal with this ability
## in `steps` simulation steps to targets with these tags. The computed battle (AutoResolve)
## builds on this, so it needs no values of its own. 0 for abilities that do not hurt.
func expected_damage_x100(_target_tags: Array[StringName], _steps: int) -> int:
	return 0


## Called for a figure in every step in which the ability is ready. Uses it if it makes
## sense now and returns the steps until it is ready again; 0 if it was not used. The
## ability acts on the battle only through the simulation's public functions.
func use(_user: BattleFigure, _sim: BattleSim) -> int:
	return 0


## How far the ability reaches, for figures deciding how close to go. 0 if it has no reach.
func max_reach() -> int:
	return 0


## Closer than this the ability cannot be used.
func min_reach() -> int:
	return 0


## What is wrong with the values, one line per problem; empty if the ability is usable.
## Content is data, so mistakes in it must surface in a test, not in the middle of a battle.
@abstract func problems() -> PackedStringArray
