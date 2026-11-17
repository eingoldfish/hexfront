class_name HoldAction
extends BehaviorAction
## Stays put and fights whatever is in reach.


func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	figure.stand()
	var in_reach: BattleFigure = sim.nearest_enemy(figure, &"", figure.max_reach())
	figure.target_id = in_reach.id if in_reach != null else BattleFigure.NO_TARGET
	return true
