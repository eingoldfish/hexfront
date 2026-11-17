class_name AttackAbility
extends BattleAbility
## Hurting enemy figures at a distance: musket, sabre and cannon are this one building block
## with different values (ADR 0015 question D, ADR 0016). Melee is an attack with a very
## short range, not a rule of its own (ADR 0011, question f).
##
## Distances are centimetres, times are simulation steps (ADR 0015: integers only).

## Targets closer than this cannot be attacked (guns). 0 for none.
@export var range_min: int = 0
@export var range_max: int = 0
## Steps between two attacks of one figure.
@export var interval_steps: int = 1
## Steps a figure must stand still after moving before it may attack (unlimbering a gun).
@export var setup_steps: int = 0
## Chance to hit a target in the open at short range.
@export_range(0, 100) var accuracy_percent: int = 0
## Hit points one hit takes off, before effectiveness.
@export var damage: int = 0
## Damage in percent against targets with a tag, e.g. mounted: 130. Tags not listed count
## as 100. Rules ask for tags, never for a troop's name (ADR 0016).
@export var effectiveness: Dictionary[StringName, int] = {}
## Direct fire: forest between attacker and target blocks the attack (ADR 0011, question g).
@export var needs_line_of_sight: bool = true
## Above 0 the attack hits every enemy figure within this distance of the point aimed at.
@export var blast_radius: int = 0
## Steps between the shot and its effect. 0 hits at once.
@export var flight_steps: int = 0


## Damage of one hit against a target with these tags. Several matching tags multiply.
func damage_against(target_tags: Array[StringName]) -> int:
	var result: int = damage
	for tag: StringName in target_tags:
		if effectiveness.has(tag):
			result = result * effectiveness[tag] / 100
	return result


func expected_damage_x100(target_tags: Array[StringName], steps: int) -> int:
	return damage_against(target_tags) * accuracy_percent * steps / interval_steps


func is_in_range(distance: int) -> bool:
	return distance >= range_min and distance <= range_max


func hits_area() -> bool:
	return blast_radius > 0


func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if range_max <= 0 or range_min < 0 or range_min > range_max:
		found.append("range must be 0 <= range_min <= range_max and range_max > 0")
	if interval_steps < 1:
		found.append("interval_steps must be at least 1")
	if setup_steps < 0 or flight_steps < 0 or blast_radius < 0:
		found.append("setup_steps, flight_steps and blast_radius must not be negative")
	if accuracy_percent < 1 or accuracy_percent > 100:
		found.append("accuracy_percent must be 1..100")
	if damage < 1:
		found.append("damage must be at least 1")
	for tag: StringName in effectiveness:
		if effectiveness[tag] < 0:
			found.append("effectiveness against %s must not be negative" % tag)
	return found
