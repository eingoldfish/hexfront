class_name AutoResolve
extends RefCounted
## Computes a battle without a picture (ADR 0010): the very same simulation the player
## would fight, with the battle AI leading both sides, run to its end at once.
##
## There is no second formula. A computed battle differs from a played one only in how well
## the player does against the AI.


## Runs `sim` to its end and returns the outcome. If the AI finds no end within the rules'
## step limit, the attacker counts as retreating (ADR 0009); a test keeps that from
## happening with ordinary line-ups.
static func run(sim: BattleSim) -> BattleOutcome:
	var think_every: int = maxi(sim.rules.ai_think_interval, 1)
	while not sim.is_over() and sim.steps_done < sim.rules.max_auto_steps:
		if sim.steps_done % think_every == 0:
			BattleAi.give_orders(sim, BattleSim.ATTACKER)
			BattleAi.give_orders(sim, BattleSim.DEFENDER)
		sim.step()
	if not sim.is_over():
		sim.retreat_attacker()
	return sim.outcome()
