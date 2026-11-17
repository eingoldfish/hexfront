extends GutTest
## Troops are put together from building blocks in data (ADR 0016).

const SOURCE_DIR: String = "res://src"


## A troop that exists only here: a new troop must not need any code.
func _made_up_type() -> UnitType:
	var bite: AttackAbility = AttackAbility.new()
	bite.id = &"bite"
	bite.range_max = 150
	bite.interval_steps = 8
	bite.accuracy_percent = 80
	bite.damage = 9
	bite.effectiveness = {&"foot": 120}
	var profile: UnitBattleProfile = UnitBattleProfile.new()
	profile.figures = 3
	profile.hit_points_per_figure = 70
	profile.speed = 50
	profile.radius = 60
	profile.tags = [&"beast", &"mounted"] as Array[StringName]
	profile.abilities = [bite] as Array[BattleAbility]
	var unit_type: UnitType = UnitType.new()
	unit_type.id = &"war_dog"
	unit_type.display_name = "War dog"
	unit_type.movement_points = 5
	unit_type.sight_radius = 2
	unit_type.battle = profile
	return unit_type


func test_every_unit_type_of_the_game_can_fight() -> void:
	var catalog: UnitCatalog = UnitCatalog.load_default()
	assert_gt(catalog.unit_types.size(), 0)
	for unit_type: UnitType in catalog.unit_types:
		assert_not_null(unit_type.battle, "%s has no battle part" % unit_type.id)
		if unit_type.battle == null:
			continue
		assert_eq(", ".join(unit_type.battle.problems()), "", "%s" % unit_type.id)
		assert_gt(unit_type.battle.abilities.size(), 0, "%s can do nothing in a battle" % unit_type.id)


func test_made_up_troop_is_valid_without_new_code() -> void:
	var unit_type: UnitType = _made_up_type()
	assert_eq(unit_type.battle.problems().size(), 0)
	assert_true(unit_type.battle.has_tag(&"beast"))
	assert_false(unit_type.battle.has_tag(&"gun"))
	assert_eq(unit_type.full_figures(), 3)


func test_made_up_troop_joins_an_army_and_survives_saving() -> void:
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.unit_types = [_made_up_type()] as Array[UnitType]
	var army: Army = Army.create(1, 1, Vector2i.ZERO, [&"war_dog"] as Array[StringName], catalog)
	assert_eq(army.units[0].figures, 3, "a new troop starts at full strength")
	army.units[0].figures = 2
	var data: Dictionary = army.to_dict()
	assert_true(Army.is_valid_dict(data, catalog, 4))
	assert_eq(Army.from_dict(data).units[0].figures, 2)


func test_saved_troop_cannot_have_more_figures_than_its_type() -> void:
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.unit_types = [_made_up_type()] as Array[UnitType]
	assert_true(Unit.is_valid_dict({"type": "war_dog", "figures": 3}, catalog))
	assert_false(Unit.is_valid_dict({"type": "war_dog", "figures": 4}, catalog))
	assert_false(Unit.is_valid_dict({"type": "war_dog", "figures": 0}, catalog))
	assert_false(Unit.is_valid_dict({"type": "war_dog"}, catalog), "figures are required")


func test_a_broken_profile_reports_its_problems() -> void:
	var profile: UnitBattleProfile = UnitBattleProfile.new()
	assert_gt(profile.problems().size(), 0)
	var with_bad_ability: UnitBattleProfile = _made_up_type().battle
	(with_bad_ability.abilities[0] as AttackAbility).damage = 0
	assert_eq(with_bad_ability.problems().size(), 1)
	assert_string_contains(with_bad_ability.problems()[0], "bite")


## Guards CLAUDE.md rule 6 and ADR 0016: simulation, AI and view must not know any troop by
## name. A quoted unit id anywhere under src/ fails this test; ids belong in data/.
func test_no_unit_id_is_written_into_the_code() -> void:
	var ids: Array[String] = []
	for unit_type: UnitType in UnitCatalog.load_default().unit_types:
		ids.append('"%s"' % unit_type.id)
	var scripts: Array[String] = []
	_collect_scripts(SOURCE_DIR, scripts)
	assert_gt(scripts.size(), 20, "the search must really cover src/")
	for path: String in scripts:
		var text: String = FileAccess.get_file_as_string(path)
		for quoted_id: String in ids:
			assert_false(text.contains(quoted_id), "%s names the unit type %s" % [path, quoted_id])


func _collect_scripts(dir_path: String, into: Array[String]) -> void:
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.ends_with(".gd"):
			into.append(dir_path.path_join(file_name))
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		_collect_scripts(dir_path.path_join(sub_dir), into)
