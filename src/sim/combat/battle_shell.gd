class_name BattleShell
extends RefCounted
## An artillery salvo on its way. It lands where the target stood when it was fired, so a
## squad that keeps moving is hard to hit (ADR 0010).

var side: int = 0
var type: UnitType
## Figures that fired; each one rolls for every squad in the blast.
var figures: int = 0
var impact_point: Vector2i = Vector2i.ZERO
var steps_left: int = 0
