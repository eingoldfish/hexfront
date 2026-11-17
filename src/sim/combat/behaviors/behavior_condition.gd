@abstract
class_name BehaviorCondition
extends Resource
## A question a figure asks about its situation, as a reusable block for behaviour rules.
## Conditions only look: they never change the figure or the battle.

@abstract func holds(figure: BattleFigure, sim: BattleSim) -> bool
