@abstract
class_name BehaviorAction
extends Resource
## What a figure decides to do, as a reusable block for behaviour rules. An action sets the
## figure's target and where it walks; moving and attacking is then done by the simulation
## and the figure's abilities.

## Returns false if there is nothing to do for this action right now (no enemy left to
## attack, say); the behaviour then tries its next rule.
@abstract func decide(figure: BattleFigure, sim: BattleSim) -> bool
