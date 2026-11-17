class_name BattleImpact
extends RefCounted
## A shot on its way: it takes effect at `point` in step `due_step` (cannon balls fly a
## while). Held by BattleSim until then.

var due_step: int = 0
var point: Vector2i = Vector2i.ZERO
## The side that fired; only the other side is hurt.
var side: int = 0
var ability: AttackAbility
## Where it was fired from, for the loss of accuracy at long range.
var fired_from: Vector2i = Vector2i.ZERO
