class_name BattleOutcome
extends RefCounted
## How a battle can end (ADR 0012, question C). The ids are part of the save format.

const ATTACKER_WON: StringName = &"attacker_won"
const DEFENDER_WON: StringName = &"defender_won"
## Both armies survive; the attacker stays on the tile it attacked from.
const ATTACKER_RETREATED: StringName = &"attacker_retreated"


static func is_known(outcome: StringName) -> bool:
	return outcome == ATTACKER_WON or outcome == DEFENDER_WON or outcome == ATTACKER_RETREATED
