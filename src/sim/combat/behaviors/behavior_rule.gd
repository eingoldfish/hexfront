class_name BehaviorRule
extends Resource
## One line of a behaviour: if all conditions hold, do the action. No conditions means always.

@export var conditions: Array[BehaviorCondition] = []
@export var action: BehaviorAction


func applies(figure: BattleFigure, sim: BattleSim) -> bool:
	for condition: BehaviorCondition in conditions:
		if not condition.holds(figure, sim):
			return false
	return true
