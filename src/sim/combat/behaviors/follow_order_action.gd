class_name FollowOrderAction
extends BehaviorAction
## Carries out the player's order (ADR 0017, question B). The order gives the aim, the
## figure sees to the rest:
## - move: go to the place and stay. From there it fights whatever comes into reach, but it
##   does not run after anyone.
## - attack: fight the figures of the named enemy troop and follow them. Once that troop is
##   gone the order is done and the figure is free again.


func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	var order: BattleOrder = figure.order
	if order == null:
		return false
	if order.kind == BattleOrder.MOVE:
		_move(figure, sim, order)
		return true
	var victim: BattleFigure = _closest_of_troop(figure, sim, order)
	if victim == null:
		figure.order = null
		return false
	AttackNearestAction.engage(figure, sim, victim)
	return true


static func _move(figure: BattleFigure, sim: BattleSim, order: BattleOrder) -> void:
	var arrive: int = sim.rules.arrive_distance_cm
	if BattleSim.distance_squared(figure.position, order.point) > arrive * arrive:
		figure.target_id = BattleFigure.NO_TARGET
		figure.walk_to(order.point)
		return
	figure.stand()
	var in_reach: BattleFigure = sim.nearest_enemy(figure, &"", figure.max_reach())
	figure.target_id = in_reach.id if in_reach != null else BattleFigure.NO_TARGET


static func _closest_of_troop(figure: BattleFigure, sim: BattleSim, order: BattleOrder) -> BattleFigure:
	var best: BattleFigure = null
	for enemy: BattleFigure in sim.living_of(order.target_side):
		if enemy.unit_index != order.target_unit_index or not figure.is_enemy_of(enemy):
			continue
		if best == null or BattleSim.distance_squared(figure.position, enemy.position) < BattleSim.distance_squared(figure.position, best.position):
			best = enemy
	return best
