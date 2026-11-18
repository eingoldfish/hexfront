class_name BattleResolvedEvent
extends GameEvent
## A battle ended. Armies that were wiped out follow as ArmyDestroyedEvent, the winner's
## advance as ArmyMovedEvent.

const NO_CITY: int = -1

## One of the BattleOutcome ids.
var outcome: StringName = &""
var attacker_army_id: int = 0
var defender_army_id: int = 0
var attacker_owner_id: int = 0
var defender_owner_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var attacker_figures_lost: int = 0
var defender_figures_lost: int = 0
## The city the attacker took by winning, or NO_CITY.
var captured_city_id: int = NO_CITY


static func create(battle_outcome: StringName, attacker: Army, defender: Army, battle_hex: Vector2i) -> BattleResolvedEvent:
	var event: BattleResolvedEvent = BattleResolvedEvent.new()
	event.outcome = battle_outcome
	event.attacker_army_id = attacker.id
	event.defender_army_id = defender.id
	event.attacker_owner_id = attacker.owner_id
	event.defender_owner_id = defender.owner_id
	event.hex = battle_hex
	return event
