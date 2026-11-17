class_name EnemyCloserThanCondition
extends BehaviorCondition
## An enemy is nearer than a distance.

@export var distance_cm: int = 0
## Only enemies with this tag count; empty for any enemy.
@export var tag: StringName = &""


func holds(figure: BattleFigure, sim: BattleSim) -> bool:
	return sim.nearest_enemy(figure, tag, distance_cm) != null
