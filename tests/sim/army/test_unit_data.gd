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
