class_name PendingBattle
extends RefCounted
## A battle that has started on the world map and waits for its result (ADR 0009). While
## one is open, the only legal command is BattleResolvedCommand. Part of the save, so a game
## saved in between continues with the same battle.

var id: int = 0
var attacker_army_id: int = 0
var defender_army_id: int = 0


static func create(battle_id: int, attacker_id: int, defender_id: int) -> PendingBattle:
	var battle: PendingBattle = PendingBattle.new()
	battle.id = battle_id
	battle.attacker_army_id = attacker_id
	battle.defender_army_id = defender_id
	return battle


func to_dict() -> Dictionary:
	return {"id": id, "attacker_army_id": attacker_army_id, "defender_army_id": defender_army_id}


static func is_valid_dict(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "id", 1, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int(data, "attacker_army_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int(data, "defender_army_id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and int(data["attacker_army_id"]) != int(data["defender_army_id"])
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> PendingBattle:
	return create(int(data["id"]), int(data["attacker_army_id"]), int(data["defender_army_id"]))
