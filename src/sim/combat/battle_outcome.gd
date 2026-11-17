class_name BattleOutcome
extends RefCounted
## How a battle ended (ADR 0009): who won, whether the attacker retreated, and the hit points
## every squad has left (0 for a destroyed squad), by squad id.

var winner_side: int = 0
var attacker_retreated: bool = false
var steps: int = 0
var hit_points: Dictionary[int, int] = {}
