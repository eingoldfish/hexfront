class_name HasOrderCondition
extends BehaviorCondition
## The figure has an order from the player.


func holds(figure: BattleFigure, _sim: BattleSim) -> bool:
	return figure.order != null
