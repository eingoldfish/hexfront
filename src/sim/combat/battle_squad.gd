class_name BattleSquad
extends RefCounted
## One troop in a battle: a squad that moves and fires as one body (ADR 0009). Its figures
## are only how it looks; the rules know its position and its hit points.

const NO_TARGET: int = -1

var id: int = 0
## BattleSim.ATTACKER or BattleSim.DEFENDER.
var side: int = 0
var type: UnitType
var hit_points: int = 0
var position: Vector2i = Vector2i.ZERO

## Orders. A new one replaces the old one; there are no queues (ADR 0009).
var has_move_order: bool = false
var move_target: Vector2i = Vector2i.ZERO
var attack_target_id: int = NO_TARGET

## Steps left until the squad is set up after moving, and until its next salvo.
var setup_left: int = 0
var cooldown: int = 0
## True if the squad changed place in the last step (for the view and for the battle AI).
var moved_last_step: bool = false


func is_alive() -> bool:
	return hit_points > 0


func figures_alive() -> int:
	return type.figures_alive(hit_points)
