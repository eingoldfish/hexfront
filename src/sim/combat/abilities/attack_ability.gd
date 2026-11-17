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


func max_reach() -> int:
	return range_max


func min_reach() -> int:
	return range_min


## Attacks the figure's target if it is alive, in range and in sight, and the figure has
## stood still long enough (ADR 0015, question D). A figure only attacks standing.
func use(user: BattleFigure, sim: BattleSim) -> int:
	var target: BattleFigure = sim.figure(user.target_id)
	if target == null or not target.is_alive or not user.is_enemy_of(target):
		return 0
	if user.still_steps < maxi(setup_steps, 1):
		return 0
	if not is_in_range(BattleSim.distance(user.position, target.position)):
		return 0
	if needs_line_of_sight and not sim.has_line_of_sight(user.position, target.position):
		return 0
	var shot: BattleEffect = BattleEffect.create(BattleEffect.SHOT, visual_key, user.position, target.position)
	shot.flight_steps = flight_steps
	sim.add_effect(shot)
	var impact: BattleImpact = BattleImpact.new()
	impact.due_step = sim.step_count + flight_steps
	impact.point = target.position
	impact.side = user.side
	impact.ability = self
	impact.fired_from = user.position
	if flight_steps > 0:
		sim.add_impact(impact)
	else:
		land(impact, sim)
	return interval_steps


## The shot arrives. An area attack rolls for every enemy figure within its radius of the
## point aimed at; any other attack for the enemy closest to that point, if it is still
## about where the shot was aimed.
func land(impact: BattleImpact, sim: BattleSim) -> void:
	var effect: BattleEffect = BattleEffect.create(BattleEffect.IMPACT, visual_key, impact.fired_from, impact.point)
	effect.radius = blast_radius
	sim.add_effect(effect)
	var reach: int = blast_radius
	var victims: Array[BattleFigure] = []
	for candidate: BattleFigure in sim.living_of(1 - impact.side):
		# A single shot still hits a target that moved a little since it was fired.
		var margin: int = reach if hits_area() else candidate.profile.radius * 2
		if BattleSim.distance_squared(candidate.position, impact.point) <= margin * margin:
			victims.append(candidate)
	if not hits_area() and victims.size() > 1:
		victims = [_closest(victims, impact.point)] as Array[BattleFigure]
	var shot_distance: int = BattleSim.distance(impact.fired_from, impact.point)
	for victim: BattleFigure in victims:
		if sim.roll(hit_chance_percent(shot_distance, sim.cover_percent_at(victim.position), sim.rules)):
			sim.hurt(victim, damage_against(victim.profile.tags))


## Chance to hit: the weapon's accuracy, less for a target in cover, less at long range.
func hit_chance_percent(shot_distance: int, cover_percent: int, rules: BattleRules) -> int:
	var chance: int = accuracy_percent * (100 - cover_percent) / 100
	if shot_distance * 100 > range_max * rules.long_range_start_percent:
		chance = chance * rules.long_range_accuracy_percent / 100
	return chance


static func _closest(candidates: Array[BattleFigure], point: Vector2i) -> BattleFigure:
	var best: BattleFigure = candidates[0]
	for candidate: BattleFigure in candidates:
		if BattleSim.distance_squared(candidate.position, point) < BattleSim.distance_squared(best.position, point):
			best = candidate
	return best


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
