class_name EnemyInReachCondition
extends BehaviorCondition
## An enemy is close enough to be attacked from where the figure stands.

## Only enemies with this tag count; empty for any enemy.
@export var tag: StringName = &""


func holds(figure: BattleFigure, sim: BattleSim) -> bool:
	return sim.nearest_enemy(figure, tag, figure.max_reach()) != null
