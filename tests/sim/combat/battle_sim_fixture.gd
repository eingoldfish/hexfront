class_name BattleSimFixture
extends RefCounted
## Builds small battles for tests: a bare site without forest and obstacles unless a test
## asks for more, and armies put on it directly.

const EAST: int = 0


## Site rules of the game, but with nothing growing or lying around by chance.
static func bare_rules() -> BattleSiteRules:
	var rules: BattleSiteRules = BattleSiteRules.load_default().duplicate()
	rules.open_tile_forest_percent = 0
	rules.obstacle_percent = 0
	return rules


static func site(profile: BattleSiteProfile = null, seed_value: int = 1) -> BattleSite:
	return BattleSiteGenerator.generate(profile if profile != null else BattleSiteProfile.new(), bare_rules(), GameRng.new(seed_value))


static func army(owner: int, type_ids: Array, units: UnitCatalog = null) -> Army:
	var typed: Array[StringName] = []
	typed.assign(type_ids)
	return Army.create(owner, owner, Vector2i.ZERO, typed, units if units != null else UnitCatalog.load_default())


## A battle on `battle_site` with the attacker coming from the east. Sides that hold stay
## where they are until ordered otherwise.
static func sim(
	attacker_types: Array, defender_types: Array, battle_site: BattleSite = null,
	attacker_holds: bool = false, defender_holds: bool = false, units: UnitCatalog = null, seed_value: int = 1
) -> BattleSim:
	var used_site: BattleSite = battle_site if battle_site != null else site()
	var catalog: UnitCatalog = units if units != null else UnitCatalog.load_default()
	var result: BattleSim = BattleSim.new(used_site, BattleRules.load_default(), GameRng.new(seed_value))
	result.deploy(BattleFigure.ATTACKER, army(1, attacker_types, catalog), catalog, used_site.attacker_centers[EAST], attacker_holds)
	if not defender_types.is_empty():
		result.deploy(BattleFigure.DEFENDER, army(2, defender_types, catalog), catalog, used_site.defender_center, defender_holds)
	return result


static func run(battle: BattleSim, steps: int) -> void:
	for _step: int in steps:
		battle.step()


## Runs until the battle is over, at most `max_steps` steps. Returns true if it ended.
static func run_to_end(battle: BattleSim, max_steps: int = 30000) -> bool:
	while not battle.is_over() and battle.step_count < max_steps:
		battle.step()
	return battle.is_over()


static func ids_of(battle: BattleSim, side: int) -> Array[int]:
	var ids: Array[int] = []
	for figure: BattleFigure in battle.living_of(side):
		ids.append(figure.id)
	return ids


static func positions(battle: BattleSim, side: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for figure: BattleFigure in battle.figures:
		if figure.side == side:
			result.append(figure.position)
	return result
