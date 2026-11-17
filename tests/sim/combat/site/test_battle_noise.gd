extends GutTest
## The smooth random field battle sites are generated from.


func test_values_stay_in_range() -> void:
	var noise: BattleNoise = BattleNoise.new(1234)
	for i: int in 2000:
		var value: int = noise.layered(i * 137 - 9000, i * 91 - 7000, 2400)
		assert_between(value, 0, BattleNoise.MAX_VALUE)


func test_same_seed_gives_the_same_field() -> void:
	var first: BattleNoise = BattleNoise.new(77)
	var second: BattleNoise = BattleNoise.new(77)
	for i: int in 200:
		assert_eq(first.at(i * 311 - 5000, i * 173, 1000), second.at(i * 311 - 5000, i * 173, 1000))


func test_different_seeds_give_different_fields() -> void:
	var first: BattleNoise = BattleNoise.new(1)
	var second: BattleNoise = BattleNoise.new(2)
	var differing: int = 0
	for i: int in 200:
		if first.at(i * 311, i * 173, 1000) != second.at(i * 311, i * 173, 1000):
			differing += 1
	assert_gt(differing, 150)


func test_field_is_smooth_also_across_zero() -> void:
	# Neighbouring points differ little; that is what makes patches instead of confetti.
	var noise: BattleNoise = BattleNoise.new(5)
	var biggest_jump: int = 0
	for x: int in range(-6000, 6000, 20):
		biggest_jump = maxi(biggest_jump, absi(noise.at(x + 20, 333, 2000) - noise.at(x, 333, 2000)))
	assert_lt(biggest_jump, 12, "a step of 20 over a period of 2000")


func test_field_uses_most_of_its_range() -> void:
	var noise: BattleNoise = BattleNoise.new(9)
	var lowest: int = BattleNoise.MAX_VALUE
	var highest: int = 0
	for i: int in 3000:
		var value: int = noise.at(i * 977, i * 613, 1500)
		lowest = mini(lowest, value)
		highest = maxi(highest, value)
	assert_lt(lowest, 40)
	assert_gt(highest, 215)
