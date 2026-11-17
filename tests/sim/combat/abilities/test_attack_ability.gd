extends GutTest
## The attack building block (ADR 0016). Values are made up here: the tests are about the
## block, not about any troop of the game.


func _attack() -> AttackAbility:
	var attack: AttackAbility = AttackAbility.new()
	attack.id = &"test_shot"
	attack.range_min = 100
	attack.range_max = 900
	attack.interval_steps = 20
	attack.accuracy_percent = 50
	attack.damage = 10
	return attack


func test_range_includes_both_ends() -> void:
	var attack: AttackAbility = _attack()
	assert_false(attack.is_in_range(99))
	assert_true(attack.is_in_range(100))
	assert_true(attack.is_in_range(900))
	assert_false(attack.is_in_range(901))


func test_damage_without_matching_tag_is_the_base_damage() -> void:
	var attack: AttackAbility = _attack()
	attack.effectiveness = {&"winged": 200}
	assert_eq(attack.damage_against([&"scaly"] as Array[StringName]), 10)
	assert_eq(attack.damage_against([] as Array[StringName]), 10)


func test_damage_scales_with_effectiveness_against_a_tag() -> void:
	var attack: AttackAbility = _attack()
	attack.effectiveness = {&"winged": 150, &"scaly": 50}
	assert_eq(attack.damage_against([&"winged"] as Array[StringName]), 15)
	assert_eq(attack.damage_against([&"scaly"] as Array[StringName]), 5)


func test_several_matching_tags_multiply() -> void:
	var attack: AttackAbility = _attack()
	attack.effectiveness = {&"winged": 150, &"scaly": 50}
	assert_eq(attack.damage_against([&"winged", &"scaly"] as Array[StringName]), 7, "10 * 1.5 * 0.5, rounded down")


func test_area_attack_is_told_by_its_blast_radius() -> void:
	var attack: AttackAbility = _attack()
	assert_false(attack.hits_area())
	attack.blast_radius = 300
	assert_true(attack.hits_area())


func test_usable_values_have_no_problems() -> void:
	assert_eq(_attack().problems().size(), 0)


func test_broken_values_are_reported() -> void:
	var attack: AttackAbility = _attack()
	attack.range_min = 1000
	attack.interval_steps = 0
	attack.accuracy_percent = 0
	attack.damage = 0
	assert_eq(attack.problems().size(), 4)
