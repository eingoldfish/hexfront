class_name AutoResolve
extends RefCounted
## The computed battle: a short calculation with some randomness instead of the battle
## simulation (ADR 0015, question A). Used whenever nobody plays a battle: always for bot
## against bot, and for a human who picks "compute".
##
## It reads the same unit values as the played battle (CLAUDE.md rule 5) and has no troop
## values of its own: a figure's strength follows from its abilities and hit points, its
## advantage from the tags of the target. A new troop needs no extra numbers here.
##
## The calculation runs in rounds. Each round every troop deals damage to the enemy troops,
## shared out by their number of figures; damage costs figures. Both sides strike at the
## same time. The battle ends when one side has no figures left.


## The result of the state's pending battle as the command that ends it. Guns in range
## support both sides first, one shot each (ADR 0028, I).
static func resolve(state: GameState) -> BattleResolvedCommand:
	var battle: PendingBattle = state.pending_battle
	var rng: GameRng = battle.rng(state)
	var attacker: Army = _supported(state, state.find_army(battle.attacker_army_id), battle.defender_support, 0, rng)
	var defender: Army = _supported(
		state, state.find_army(battle.defender_army_id), battle.attacker_support,
		RangedStrike.cover_percent(state, battle.origin_hex, battle.hex), rng
	)
	var command: BattleResolvedCommand = _fight(state, attacker, defender, battle.origin_hex, battle.hex, rng)
	command.fired_army_ids = battle.supporters()
	return command


## A copy of `army` after the guns of `supporters` fired at it. Troops keep their places,
## also those left without figures, so the result lines up with the real army.
static func _supported(
	state: GameState, army: Army, supporters: Array[int], cover: int, rng: GameRng
) -> Army:
	var copy: Army = Army.from_dict(army.to_dict())
	for supporter_id: int in supporters:
		var supporter: Army = state.find_army(supporter_id)
		if supporter == null:
			continue
		var left: Array[int] = RangedStrike.fire(supporter, copy, HexMath.distance(supporter.hex, army.hex), cover, state.rules.units, rng)
		for i: int in left.size():
			copy.units[i].figures = left[i]
	return copy


## How often out of 100 the attacker would win this battle, by computing it `trials` times
## with different dice. The defender is whoever would fight: an army, or one built from a
## city's militia. Nothing in the state changes and the match's random stream is not used,
## so asking has no effect on the match. Bots weigh an attack with this (ADR 0024, B).
static func estimate_win_percent(
	state: GameState, attacker: Army, defender: Army, origin: Vector2i, hex: Vector2i, trials: int
) -> int:
	var wins: int = 0
	var count: int = maxi(trials, 1)
	for trial: int in count:
		var rng: GameRng = state.rng.derive("estimate:%d:%d:%d:%d:%d" % [state.turn, attacker.id, hex.x, hex.y, trial])
		if _fight(state, attacker, defender, origin, hex, rng).outcome == BattleOutcome.ATTACKER_WON:
			wins += 1
	@warning_ignore("integer_division")
	return wins * 100 / count


## One computed battle between two armies on `hex`, attacked from `origin`.
static func _fight(
	state: GameState, attacker: Army, defender: Army, origin: Vector2i, hex: Vector2i, rng: GameRng
) -> BattleResolvedCommand:
	var rules: AutoResolveRules = state.rules.auto_resolve
	var units: UnitCatalog = state.rules.units
	var attacker_hp: Array[int] = _hit_points(attacker, units)
	var defender_hp: Array[int] = _hit_points(defender, units)
	var cover: int = defender_bonus_percent(state.map, origin, hex)
	# Whoever defends a city has its fortifications on their side (ADR 0018).
	var city: City = state.city_at(hex)
	if city != null:
		cover += state.rules.city.defense_bonus_percent_of(city)
	var outcome: StringName = BattleOutcome.ATTACKER_RETREATED
	for _round: int in rules.max_rounds:
		var to_defender: Array[int] = _round_damage(attacker, attacker_hp, defender, defender_hp, units, rules, rng, cover)
		var to_attacker: Array[int] = _round_damage(defender, defender_hp, attacker, attacker_hp, units, rules, rng, 0)
		var strongest_defender: int = _index_of_largest(defender_hp)
		_take(defender_hp, to_defender)
		_take(attacker_hp, to_attacker)
		if _sum(attacker_hp) == 0 and _sum(defender_hp) == 0:
			# Both wiped out in the same round: the defender holds the tile with one figure.
			defender_hp[strongest_defender] = 1
		if _sum(attacker_hp) == 0:
			outcome = BattleOutcome.DEFENDER_WON
			break
		if _sum(defender_hp) == 0:
			outcome = BattleOutcome.ATTACKER_WON
			break
	return BattleResolvedCommand.create(
		attacker.owner_id, outcome, _figures(attacker, attacker_hp, units), _figures(defender, defender_hp, units)
	)


## How much less damage a defender on `hex` takes when attacked from `origin`, in percent of
## protection: hills, forest and a river between the two tiles add up (ADR 0015, A3).
static func defender_bonus_percent(map: HexMap, origin: Vector2i, hex: Vector2i) -> int:
	var bonus: int = map.get_relief(hex).defense_bonus_percent
	if map.has_forest(hex):
		bonus += map.catalog.forest_defense_bonus_percent
	if map.has_river(origin, hex):
		bonus += map.catalog.river_defense_bonus_percent
	return bonus


## Hit points each troop of the army has left, all figures of a troop pooled.
static func _hit_points(army: Army, units: UnitCatalog) -> Array[int]:
	var result: Array[int] = []
	for unit: Unit in army.units:
		result.append(unit.figures * units.find(unit.type_id).battle.hit_points_per_figure)
	return result


## Figures each troop has left: every started figure's worth of hit points is one figure.
static func _figures(army: Army, hit_points: Array[int], units: UnitCatalog) -> Array[int]:
	var result: Array[int] = []
	for i: int in army.units.size():
		var per_figure: int = units.find(army.units[i].type_id).battle.hit_points_per_figure
		result.append((hit_points[i] + per_figure - 1) / per_figure)
	return result


## Damage the troops of `from` deal to each troop of `to` in one round.
static func _round_damage(
	from: Army, from_hp: Array[int], to: Army, to_hp: Array[int],
	units: UnitCatalog, rules: AutoResolveRules, rng: GameRng, cover_percent: int
) -> Array[int]:
	var from_figures: Array[int] = _figures(from, from_hp, units)
	var to_figures: Array[int] = _figures(to, to_hp, units)
	var targets: int = _sum(to_figures)
	var damage: Array[int] = []
	damage.resize(to.units.size())
	damage.fill(0)
	for i: int in from.units.size():
		if from_figures[i] == 0:
			continue
		var profile: UnitBattleProfile = units.find(from.units[i].type_id).battle
		# One roll per troop and round, drawn even if nothing can be hit, so the stream of
		# random numbers does not depend on who is still standing.
		var roll: int = rng.range_int(100 - rules.spread_percent, 100 + rules.spread_percent)
		for j: int in to.units.size():
			if to_figures[j] == 0:
				continue
			var target_tags: Array[StringName] = units.find(to.units[j].type_id).battle.tags
			var per_figure: int = profile.expected_damage_x100(target_tags, rules.round_steps)
			# The troop splits its attention by how many figures each enemy troop has.
			var amount: int = from_figures[i] * per_figure * profile.auto_resolve_percent * roll * to_figures[j]
			amount /= 100 * 100 * 100 * targets
			damage[j] += amount * 100 / (100 + cover_percent)
	return damage


static func _take(hit_points: Array[int], damage: Array[int]) -> void:
	for i: int in hit_points.size():
		hit_points[i] = maxi(hit_points[i] - damage[i], 0)


static func _sum(values: Array[int]) -> int:
	var total: int = 0
	for value: int in values:
		total += value
	return total


static func _index_of_largest(values: Array[int]) -> int:
	var best: int = 0
	for i: int in values.size():
		if values[i] > values[best]:
			best = i
	return best
