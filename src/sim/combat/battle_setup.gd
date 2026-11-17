class_name BattleSetup
extends RefCounted
## Turns the open battle of a match into a BattleSim (ADR 0009): the arena follows from the
## world map tile, the squads from the two armies. The played battle and the computed one
## both start from here, so they fight on the same ground.
##
## Everything is derived from the match's seed and the battle, never from the main random
## stream: setting a battle up, or computing it, must not change the rest of the match.

var sim: BattleSim
## Squad ids in the order of each army's units, to write the result back.
var attacker_squad_ids: Array[int] = []
var defender_squad_ids: Array[int] = []


## The simulation for `state.pending_battle`, ready for its first step.
static func create(state: GameState) -> BattleSetup:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	var rules: BattleRules = state.rules.battle
	var rng: GameRng = state.rng.derive("battle:%d" % battle.id)
	var setup: BattleSetup = BattleSetup.new()
	# The attacker comes from the west or from the east, as on the world map.
	var from_west: bool = _comes_from_west(attacker.hex, defender.hex)
	var arena: BattleArena = build_arena(state.map, attacker.hex, defender.hex, rules, rng.derive("arena"))
	setup.sim = BattleSim.create(rules, arena, rng.derive("fight"))
	setup.attacker_squad_ids = _deploy(setup.sim, attacker, BattleSim.ATTACKER, rules.attacker_deploy_percent, from_west, state.rules.units)
	setup.defender_squad_ids = _deploy(setup.sim, defender, BattleSim.DEFENDER, rules.defender_deploy_percent, from_west, state.rules.units)
	return setup


## The arena for a battle on `battle_hex`, entered from `from_hex`. Forest tiles are wooded,
## open tiles have a few clumps of trees, hilly tiles give the defender high ground, and a
## river on the crossed edge runs between the two sides.
static func build_arena(map: HexMap, from_hex: Vector2i, battle_hex: Vector2i, rules: BattleRules, rng: GameRng) -> BattleArena:
	var arena: BattleArena = BattleArena.create(rules.arena_width, rules.arena_height)
	var from_west: bool = _comes_from_west(from_hex, battle_hex)
	var clumps: int = rules.forest_clumps if map.has_forest(battle_hex) else rules.open_ground_clumps
	for _i: int in clumps:
		# Not on the attacker's starting strip, so nobody begins the battle in cover by luck.
		var x_percent: int = rng.range_int(rules.attacker_deploy_percent + 12, 95)
		var y: int = rng.range_int(0, rules.arena_height)
		var radius: int = rng.range_int(rules.clump_radius_min, rules.clump_radius_max)
		arena.forests.append(Vector3i(_x_at(rules, x_percent, from_west), y, radius))
	if map.get_relief(battle_hex).elevation_level > 0:
		for i: int in rules.hill_count:
			@warning_ignore("integer_division")
			var y: int = rules.arena_height * (i + 1) / (rules.hill_count + 1)
			arena.hills.append(Vector3i(_x_at(rules, rules.defender_deploy_percent, from_west), y, rules.hill_radius))
	if map.has_river(from_hex, battle_hex):
		@warning_ignore("integer_division")
		var x: int = _x_at(rules, rules.river_position_percent, from_west) - rules.river_width / 2
		arena.rivers.append(Rect2i(x, 0, rules.river_width, rules.arena_height))
	return arena


## Reads the outcome of a finished simulation as the command that ends the open battle.
func result_command(state: GameState) -> BattleResolvedCommand:
	var outcome: BattleOutcome = sim.outcome()
	var attacker: Army = state.find_army(state.pending_battle.attacker_army_id)
	return BattleResolvedCommand.create(
		attacker.owner_id,
		outcome.winner_side,
		outcome.attacker_retreated,
		_hit_points(outcome, attacker_squad_ids),
		_hit_points(outcome, defender_squad_ids)
	)


## Computes the open battle without a picture and returns its result (auto-resolve).
static func auto_resolve(state: GameState) -> BattleResolvedCommand:
	var setup: BattleSetup = create(state)
	AutoResolve.run(setup.sim)
	return setup.result_command(state)


static func _hit_points(outcome: BattleOutcome, squad_ids: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for squad_id: int in squad_ids:
		result.append(outcome.hit_points[squad_id])
	return result


## One squad per troop, in a column across the arena.
static func _deploy(
	battle: BattleSim, army: Army, side: int, deploy_percent: int, from_west: bool, catalog: UnitCatalog
) -> Array[int]:
	var ids: Array[int] = []
	var x: int = _x_at(battle.rules, deploy_percent, from_west)
	for i: int in army.units.size():
		@warning_ignore("integer_division")
		var y: int = battle.rules.arena_height * (i + 1) / (army.units.size() + 1)
		var unit: Unit = army.units[i]
		ids.append(battle.add_squad(side, catalog.find(unit.type_id), unit.hit_points, Vector2i(x, y)).id)
	return ids


## The x coordinate `percent` of the way across the arena, measured from the attacker's edge.
static func _x_at(rules: BattleRules, percent: int, from_west: bool) -> int:
	@warning_ignore("integer_division")
	var x: int = rules.arena_width * percent / 100
	return x if from_west else rules.arena_width - x


## True if `from` lies west of `to` on the world map (pointy-top hexes: x grows with q + r/2).
static func _comes_from_west(from: Vector2i, to: Vector2i) -> bool:
	return 2 * from.x + from.y < 2 * to.x + to.y
