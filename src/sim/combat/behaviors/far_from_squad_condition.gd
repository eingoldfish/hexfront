class_name FarFromSquadCondition
extends BehaviorCondition
## The figure has strayed from the rest of its troop. With this and RegroupAction a troop
## keeps loosely together; a troop without the rule has no such bond (ADR 0017, question C).

@export var distance_cm: int = 0


func holds(figure: BattleFigure, sim: BattleSim) -> bool:
	var squad: Array[BattleFigure] = sim.squad_of(figure)
	if squad.size() < 2:
		return false
	return BattleSim.distance_squared(figure.position, RegroupAction.center_of(squad)) > distance_cm * distance_cm
