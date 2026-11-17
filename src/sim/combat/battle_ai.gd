class_name BattleAi
extends RefCounted
## Leads one side of a battle with simple rules (ADR 0009). It plays the opponent in a
## battle the player fights, and both sides in a computed battle (auto-resolve, ADR 0010).
##
## It only gives the orders a player can give (move, attack) and uses no chance, so a
## computed battle stays repeatable.
##
## - Every squad goes for the enemy it is most effective against; among equals, the closest.
## - A squad that needs time to set up (machine gun, artillery) stays where it is as long as
##   it can fire at anything from there. Otherwise it would never get a shot off.
## - A squad with a minimum range (artillery) backs away from enemies that come too close.
## - The defender holds its position until the fight reaches it.


## Gives every living squad of `side` its order for the next steps.
static func give_orders(sim: BattleSim, side: int) -> void:
	for squad: BattleSquad in sim.squads:
		if squad.side == side and squad.is_alive():
			_order(sim, squad)


static func _order(sim: BattleSim, squad: BattleSquad) -> void:
	var threat: BattleSquad = _closest_enemy(sim, squad)
	if threat == null:
		return
	if _is_too_close(squad, threat):
		sim.order_move(squad.id, _away_from(sim, squad, threat))
		return
	var in_reach: BattleSquad = _best_target(sim, squad, true)
	if in_reach != null:
		# Fire from here. For slow-to-deploy weapons this is the whole point; for the others
		# closing in further would only cost time under fire.
		sim.order_attack(squad.id, in_reach.id)
		return
	if _holds_position(sim, squad):
		return
	var wanted: BattleSquad = _best_target(sim, squad, false)
	sim.order_attack(squad.id, wanted.id)


## The defender waits for the attacker to come to it: it has no reason to give up its
## position, and its machine guns and artillery are deployed there. Once it takes losses
## without being able to answer (the attacker shells it from afar), it goes on the attack.
static func _holds_position(sim: BattleSim, squad: BattleSquad) -> bool:
	if squad.side != BattleSim.DEFENDER:
		return false
	for other: BattleSquad in sim.squads:
		if other.side == squad.side and other.hit_points < other.type.max_hit_points():
			return false
	return true


## The enemy this squad should shoot at: highest effectiveness first, then closest, then
## lowest id. With `only_in_reach`, only enemies it can fire at from where it stands.
static func _best_target(sim: BattleSim, squad: BattleSquad, only_in_reach: bool) -> BattleSquad:
	var best: BattleSquad = null
	var best_bonus: int = 0
	var best_gap: int = 0
	for other: BattleSquad in sim.squads:
		if other.side == squad.side or not other.is_alive():
			continue
		if only_in_reach and not sim.can_fire_at(squad, other):
			continue
		var bonus: int = squad.type.effectiveness_against(other.type.target_class)
		var gap: int = BattleMath.distance_squared(squad.position, other.position)
		if best == null or bonus > best_bonus or (bonus == best_bonus and gap < best_gap):
			best = other
			best_bonus = bonus
			best_gap = gap
	return best


static func _closest_enemy(sim: BattleSim, squad: BattleSquad) -> BattleSquad:
	var closest: BattleSquad = null
	var closest_gap: int = 0
	for other: BattleSquad in sim.squads:
		if other.side == squad.side or not other.is_alive():
			continue
		var gap: int = BattleMath.distance_squared(squad.position, other.position)
		if closest == null or gap < closest_gap:
			closest = other
			closest_gap = gap
	return closest


static func _is_too_close(squad: BattleSquad, enemy: BattleSquad) -> bool:
	var min_range: int = squad.type.range_min
	return min_range > 0 and BattleMath.distance_squared(squad.position, enemy.position) < min_range * min_range


## A point straight away from the enemy, far enough to fire again; the arena edge limits it.
static func _away_from(sim: BattleSim, squad: BattleSquad, enemy: BattleSquad) -> Vector2i:
	var away: Vector2i = squad.position - enemy.position
	if away == Vector2i.ZERO:
		away = Vector2i(-1, 0) if squad.side == BattleSim.ATTACKER else Vector2i(1, 0)
	var gap: int = maxi(BattleMath.distance(squad.position, enemy.position), 1)
	var reach: int = squad.type.range_min * 2
	@warning_ignore("integer_division")
	return sim.arena.clamp_point(enemy.position + Vector2i(away.x * reach / gap, away.y * reach / gap))
