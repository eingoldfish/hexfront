class_name BattleResolvedEvent
extends GameEvent
## A battle ended. Losses are counted in figures, which is what the player sees.

var battle_id: int = 0
var hex: Vector2i = Vector2i.ZERO
var attacker_owner_id: int = 0
var defender_owner_id: int = 0
## The player who won.
var winner_id: int = 0
var attacker_retreated: bool = false
var attacker_figures_lost: int = 0
var defender_figures_lost: int = 0
