class_name BattleStartedEvent
extends GameEvent
## An army attacked another one; the battle now waits for its result (ADR 0009).

var battle_id: int = 0
var attacker_army_id: int = 0
var attacker_owner_id: int = 0
var defender_army_id: int = 0
var defender_owner_id: int = 0
## The tile the battle is fought on: the defender's.
var hex: Vector2i = Vector2i.ZERO


static func create(battle: PendingBattle, attacker: Army, defender: Army) -> BattleStartedEvent:
	var event: BattleStartedEvent = BattleStartedEvent.new()
	event.battle_id = battle.id
	event.attacker_army_id = attacker.id
	event.attacker_owner_id = attacker.owner_id
	event.defender_army_id = defender.id
	event.defender_owner_id = defender.owner_id
	event.hex = defender.hex
	return event
