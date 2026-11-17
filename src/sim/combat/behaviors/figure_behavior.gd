class_name FigureBehavior
extends Resource
## How a figure of a troop decides on its own (ADR 0017): an ordered list of rules. The
## first rule whose conditions all hold and whose action finds something to do is taken.
## That is a decision tree written flat, so it can be read and changed in the data.
##
## Behaviours live in data/battle/behaviors/*.tres and are one building block of a unit
## type (ADR 0016). A troop that should act differently gets its rules reordered or its
## values changed; only a new kind of condition or action needs a script.

@export var rules: Array[BehaviorRule] = []


## Lets the figure decide: sets whom it wants to hit and where it wants to go. False if no
## rule applied; the figure then simply stands.
func decide(figure: BattleFigure, sim: BattleSim) -> bool:
	for rule: BehaviorRule in rules:
		if rule.applies(figure, sim) and rule.action.decide(figure, sim):
			return true
	return false


func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if rules.is_empty():
		found.append("has no rules")
	for i: int in rules.size():
		if rules[i] == null or rules[i].action == null:
			found.append("rule %d has no action" % i)
		elif rules[i].conditions.has(null):
			found.append("rule %d has an empty condition" % i)
	return found
