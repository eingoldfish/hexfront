class_name BattleOrder
extends RefCounted
## What the player (or later a commanding bot) tells figures to do in a battle (ADR 0013,
## ADR 0017). An order sets the aim; how to get there and whom exactly to hit, the figure
## works out itself. A figure without order is free and acts on its behaviour alone.
##
## Orders are plain data handed to BattleSim; the view never touches figures directly.

const MOVE: StringName = &"move"
const ATTACK: StringName = &"attack"

var kind: StringName = &""
## MOVE: where to go and stay.
var point: Vector2i = Vector2i.ZERO
## ATTACK: the enemy troop to fight, as side and index of the unit in its army.
var target_side: int = 0
var target_unit_index: int = 0


static func move_to(target_point: Vector2i) -> BattleOrder:
	var order: BattleOrder = BattleOrder.new()
	order.kind = MOVE
	order.point = target_point
	return order


static func attack(enemy_side: int, enemy_unit_index: int) -> BattleOrder:
	var order: BattleOrder = BattleOrder.new()
	order.kind = ATTACK
	order.target_side = enemy_side
	order.target_unit_index = enemy_unit_index
	return order
