class_name BattleFigure
extends RefCounted
## One element of a troop that acts on its own in a battle: a soldier, a rider with horse, a
## gun with its crew (ADR 0015, question C). Plain state; BattleSim moves it, its unit
## type's behaviour decides for it, its abilities act through it.

const ATTACKER: int = 0
const DEFENDER: int = 1
const NO_TARGET: int = -1

var id: int = 0
## ATTACKER or DEFENDER.
var side: int = 0
## Index of the figure's troop in its army's units.
var unit_index: int = 0
var unit_type: UnitType
var profile: UnitBattleProfile
## Centimetres, site coordinates.
var position: Vector2i = Vector2i.ZERO
var hit_points: int = 0
var is_alive: bool = true
## The order it follows, or null if it is free.
var order: BattleOrder
## The enemy figure it wants to hit, or NO_TARGET. Set when it decides.
var target_id: int = NO_TARGET
## Where it is walking, if anywhere. Set when it decides.
var has_goal: bool = false
var goal: Vector2i = Vector2i.ZERO
## Next point on the way round an obstacle; unused while the way to the goal is straight.
var has_waypoint: bool = false
var waypoint: Vector2i = Vector2i.ZERO
## Steps until each ability can be used again, in the order of profile.abilities.
var cooldowns: Array[int] = []
## Steps it has been standing still. Abilities with a set-up time wait for this.
var still_steps: int = 0
## The step at which it decides next.
var next_think_step: int = 0


func is_enemy_of(other: BattleFigure) -> bool:
	return side != other.side


## Farthest and nearest distance any of its abilities reaches.
func max_reach() -> int:
	var reach: int = 0
	for ability: BattleAbility in profile.abilities:
		reach = maxi(reach, ability.max_reach())
	return reach


func min_reach() -> int:
	var reach: int = 0
	for ability: BattleAbility in profile.abilities:
		if ability.max_reach() > 0:
			reach = maxi(reach, ability.min_reach())
	return reach


func stand() -> void:
	has_goal = false
	has_waypoint = false


func walk_to(point: Vector2i) -> void:
	if not has_goal or goal != point:
		has_waypoint = false
	has_goal = true
	goal = point
