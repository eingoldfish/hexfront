class_name GameMode
extends RefCounted
## The ways a match can be won (ADR 0023, question A). The ids are part of the save format.

## Hold the capitals of all opponents.
const CLASSIC: StringName = &"classic"
## Take every city that belongs to a player. Neutral cities do not count.
const DOMINANCE: StringName = &"dominance"


static func is_known(mode: StringName) -> bool:
	return mode == CLASSIC or mode == DOMINANCE
