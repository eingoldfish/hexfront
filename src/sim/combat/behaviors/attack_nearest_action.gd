class_name AttackNearestAction
extends BehaviorAction
## Picks the closest enemy as target, goes up to it until it can be attacked, then stands
## and fights.

## Only enemies with this tag are picked; empty for any enemy.
@export var tag: StringName = &""
## The figure stops at this share of its reach, so a target that backs off a little stays
## in reach.
@export_range(10, 100) var stop_at_reach_percent: int = 90


func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	var victim: BattleFigure = sim.nearest_enemy(figure, tag)
	if victim == null:
		return false
	engage(figure, sim, victim, stop_at_reach_percent)
	return true


## Makes `victim` the figure's target: walk towards it while it is out of reach or out of
## sight, stand once it can be attacked.
static func engage(figure: BattleFigure, sim: BattleSim, victim: BattleFigure, stop_percent: int = 90) -> void:
	figure.target_id = victim.id
	var stop: int = maxi(figure.max_reach() * stop_percent / 100, figure.profile.radius + victim.profile.radius)
	var squared: int = BattleSim.distance_squared(figure.position, victim.position)
	if squared <= stop * stop and sim.has_line_of_sight(figure.position, victim.position):
		figure.stand()
	else:
		figure.walk_to(victim.position)
