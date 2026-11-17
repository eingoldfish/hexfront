class_name EnemyWithTagCondition
extends BehaviorCondition
## Somewhere on the site there is a living enemy with this tag.

@export var tag: StringName = &""


func holds(figure: BattleFigure, sim: BattleSim) -> bool:
	return sim.nearest_enemy(figure, tag) != null
