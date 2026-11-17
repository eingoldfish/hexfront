extends GutTest
## Checks the unit and army content files against ADR 0005/0007.

var _catalog: UnitCatalog
var _rules: ArmyRules


func before_all() -> void:
	_catalog = UnitCatalog.load_default()
	_rules = ArmyRules.load_default()


func test_catalog_has_unique_ids_and_sane_values() -> void:
	var ids: Dictionary[StringName, bool] = {}
	for unit_type: UnitType in _catalog.unit_types:
		assert_false(ids.has(unit_type.id), "duplicate %s" % unit_type.id)
		ids[unit_type.id] = true
		assert_gt(unit_type.movement_points, 0, String(unit_type.id))
		assert_gt(unit_type.sight_radius, 0, String(unit_type.id))


func test_some_unit_can_enter_mountains_and_some_cannot() -> void:
	assert_true(_catalog.find(&"mountain_infantry").can_enter_mountains)
	assert_false(_catalog.find(&"infantry").can_enter_mountains)


func test_starting_army_is_known_and_within_limit() -> void:
	assert_gt(_rules.starting_units.size(), 0)
	assert_true(_rules.starting_units.size() <= _rules.max_units_per_army)
	for type_id: StringName in _rules.starting_units:
		assert_not_null(_catalog.find(type_id), "unknown starting unit %s" % type_id)


func test_starting_army_cannot_climb_mountains() -> void:
	# Mountain units come with the tech tree (Phase 3), not at the start.
	for type_id: StringName in _rules.starting_units:
		assert_false(_catalog.find(type_id).can_enter_mountains, "%s can climb" % type_id)


func test_the_three_basic_troops_exist() -> void:
	for type_id: StringName in [&"infantry", &"cavalry", &"artillery"]:
		assert_not_null(_catalog.find(type_id), "missing %s" % type_id)


func test_battle_values_are_complete_and_sane() -> void:
	var classes: Dictionary[StringName, bool] = {}
	for unit_type: UnitType in _catalog.unit_types:
		classes[unit_type.target_class] = true
	for unit_type: UnitType in _catalog.unit_types:
		var name: String = String(unit_type.id)
		assert_ne(unit_type.target_class, &"", name)
		assert_gt(unit_type.figures, 0, name)
		assert_gt(unit_type.hit_points_per_figure, 0, name)
		assert_gt(unit_type.battle_speed, 0, name)
		assert_gte(unit_type.range_min, 0, name)
		assert_gt(unit_type.range_max, unit_type.range_min, name)
		assert_gt(unit_type.fire_interval, 0, name)
		assert_between(unit_type.accuracy_percent, 1, 100, name)
		assert_gt(unit_type.damage, 0, name)
		assert_gte(unit_type.setup_time, 0, name)
		assert_gte(unit_type.blast_radius, 0, name)
		for other_class: StringName in unit_type.effectiveness:
			assert_true(classes.has(other_class), "%s: nobody has target class %s" % [name, other_class])
			assert_gt(unit_type.effectiveness[other_class], 0, name)


## The roles from ADR 0011, as far as single values show them.
func test_roles_of_the_three_basic_troops() -> void:
	var infantry: UnitType = _catalog.find(&"infantry")
	var cavalry: UnitType = _catalog.find(&"cavalry")
	var artillery: UnitType = _catalog.find(&"artillery")
	assert_eq(infantry.setup_time, 0, "infantry fires as soon as it stands")
	assert_eq(cavalry.setup_time, 0)
	assert_gt(artillery.setup_time, 0, "guns have to be unlimbered")
	assert_gt(cavalry.battle_speed, infantry.battle_speed * 2, "cavalry is by far the fastest")
	assert_lt(artillery.battle_speed, infantry.battle_speed)
	assert_lt(cavalry.range_max, infantry.range_max / 3, "cavalry fights hand to hand")
	assert_gt(artillery.range_max, infantry.range_max * 2, "artillery outranges muskets")
	assert_gt(infantry.fire_interval, cavalry.fire_interval, "muskets take long to reload")
	assert_gt(artillery.blast_radius, 0)
	assert_eq(infantry.blast_radius, 0)
	assert_false(artillery.indirect_fire, "cannons need a free line of sight")
	assert_gt(infantry.effectiveness_against(cavalry.target_class), 100)
	assert_gt(cavalry.effectiveness_against(artillery.target_class), 100)
	assert_gt(artillery.effectiveness_against(infantry.target_class), 100)
	assert_eq(infantry.effectiveness_against(infantry.target_class), 100, "unlisted classes take normal damage")


func test_squad_strength_follows_hit_points() -> void:
	var infantry: UnitType = _catalog.find(&"infantry")
	var per_figure: int = infantry.hit_points_per_figure
	assert_eq(infantry.max_hit_points(), infantry.figures * per_figure)
	assert_eq(infantry.figures_alive(infantry.max_hit_points()), infantry.figures)
	assert_eq(infantry.figures_alive(infantry.max_hit_points() - 1), infantry.figures, "a wounded figure still fights")
	assert_eq(infantry.figures_alive(infantry.max_hit_points() - per_figure), infantry.figures - 1)
	assert_eq(infantry.figures_alive(1), 1)
	assert_eq(infantry.figures_alive(0), 0)


func test_new_troops_start_at_full_strength_and_keep_losses_in_saves() -> void:
	var infantry: UnitType = _catalog.find(&"infantry")
	var unit: Unit = Unit.create(infantry)
	assert_eq(unit.hit_points, infantry.max_hit_points())
	unit.hit_points = 23
	var saved: Dictionary = JSON.parse_string(JSON.stringify(unit.to_dict()))
	assert_true(Unit.is_valid_dict(saved, _catalog))
	assert_eq(Unit.from_dict(saved).hit_points, 23)


func test_damaged_saves_of_troops_are_rejected() -> void:
	var full: int = _catalog.find(&"infantry").max_hit_points()
	assert_false(Unit.is_valid_dict({"type": "infantry"}, _catalog), "no hit points")
	assert_false(Unit.is_valid_dict({"type": "infantry", "hp": 0}, _catalog), "dead troops are not saved")
	assert_false(Unit.is_valid_dict({"type": "infantry", "hp": full + 1}, _catalog), "more than a full squad")
	assert_false(Unit.is_valid_dict({"type": "tank", "hp": 10}, _catalog), "unknown type")
