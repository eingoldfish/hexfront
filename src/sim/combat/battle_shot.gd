class_name BattleShot
extends RefCounted
## A salvo or a shell impact in the step that just ran, for the view to draw. The rules do
## not read it.

## The squad that fired; BattleSquad.NO_TARGET for a shell landing.
var shooter_id: int = BattleSquad.NO_TARGET
var from: Vector2i = Vector2i.ZERO
var to: Vector2i = Vector2i.ZERO
## Radius of the blast for a shell landing, 0 for aimed fire and for a shell leaving the gun.
var blast_radius: int = 0
