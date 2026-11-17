class_name RegroupAction
extends BehaviorAction
## Walks back towards the middle of the figure's own troop.


func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	var squad: Array[BattleFigure] = sim.squad_of(figure)
	if squad.size() < 2:
		return false
	figure.target_id = BattleFigure.NO_TARGET
	figure.walk_to(center_of(squad))
	return true


## The middle of a group of figures.
static func center_of(squad: Array[BattleFigure]) -> Vector2i:
	var sum: Vector2i = Vector2i.ZERO
	for member: BattleFigure in squad:
		sum += member.position
	return sum / squad.size()
