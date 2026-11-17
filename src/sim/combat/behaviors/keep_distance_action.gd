class_name KeepDistanceAction
extends BehaviorAction
## Backs away from the closest enemy until it is a distance off. For troops that are
## helpless at close quarters, such as guns.

@export var distance_cm: int = 0


func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	var threat: BattleFigure = sim.nearest_enemy(figure)
	if threat == null:
		return false
	var away: Vector2i = figure.position - threat.position
	var apart: int = BattleSim.distance(figure.position, threat.position)
	if apart >= distance_cm:
		return false
	# Straight away from the threat; from on top of it, in a fixed direction.
	var step: Vector2i = Vector2i(distance_cm, 0) if apart == 0 else away * (distance_cm - apart) / apart
	var refuge: Vector2i = figure.position + step
	if not sim.site.is_walkable(sim.site.cell_at(refuge)):
		# Nowhere to go that way: better to stand and fight than to run into a wall.
		return false
	figure.target_id = BattleFigure.NO_TARGET
	figure.walk_to(refuge)
	return true
