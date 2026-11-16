extends GutTest

const SEED: int = 20261116


func _draw(rng: GameRng, count: int) -> Array[int]:
	var values: Array[int] = []
	for _i: int in count:
		values.append(rng.next_u32())
	return values


func test_matches_xoshiro128starstar_reference_vector() -> void:
	# Published test sequence for state {1, 2, 3, 4}; proves the algorithm is implemented right.
	var rng: GameRng = GameRng.from_dict({"seed": "0", "stream": [0, 0], "state": [1, 2, 3, 4]})
	var expected: Array[int] = [11520, 0, 5927040, 70819200, 2031721883, 1637235492]
	assert_eq(_draw(rng, 6), expected)


func test_seed_sequence_is_pinned() -> void:
	# If this fails, every saved game and replay would change. Only update together with an ADR.
	var expected: Array[int] = [3188692840, 918560020, 3531496380, 540126329, 4236654596]
	assert_eq(_draw(GameRng.new(SEED), 5), expected)


func test_same_seed_gives_same_sequence() -> void:
	assert_eq(_draw(GameRng.new(SEED), 1000), _draw(GameRng.new(SEED), 1000))


func test_different_seeds_give_different_sequences() -> void:
	assert_ne(_draw(GameRng.new(SEED), 10), _draw(GameRng.new(SEED + 1), 10))


func test_upper_seed_bits_matter() -> void:
	var low_only: int = 42
	var with_high_bits: int = 42 + (7 << 32)
	assert_ne(_draw(GameRng.new(low_only), 10), _draw(GameRng.new(with_high_bits), 10))


func test_values_are_32_bit() -> void:
	var rng: GameRng = GameRng.new(-123456789)
	for value: int in _draw(rng, 2000):
		assert_between(value, 0, GameRng.MASK32)


func test_range_int_stays_in_bounds_and_hits_every_value() -> void:
	var rng: GameRng = GameRng.new(SEED)
	var seen: Dictionary[int, int] = {}
	for _i: int in 3000:
		var value: int = rng.range_int(-2, 3)
		assert_between(value, -2, 3)
		seen[value] = seen.get(value, 0) + 1
	assert_eq(seen.size(), 6)
	for value: int in seen:
		# Expected 500 each; a fair generator stays well inside this band.
		assert_between(seen[value], 400, 600, "value %d" % value)


func test_range_int_single_value() -> void:
	var rng: GameRng = GameRng.new(SEED)
	for _i: int in 10:
		assert_eq(rng.range_int(7, 7), 7)


func test_range_int_full_32_bit_span() -> void:
	var rng: GameRng = GameRng.new(SEED)
	for _i: int in 100:
		assert_between(rng.range_int(0, GameRng.MASK32), 0, GameRng.MASK32)


func test_chance_extremes_and_rough_fairness() -> void:
	var rng: GameRng = GameRng.new(SEED)
	var hits: int = 0
	for _i: int in 1000:
		assert_false(rng.chance(0, 100))
		assert_true(rng.chance(100, 100))
		if rng.chance(1, 4):
			hits += 1
	assert_between(hits, 200, 300)


func test_shuffle_is_deterministic_permutation() -> void:
	var original: Array = range(20)
	var a: Array = original.duplicate()
	var b: Array = original.duplicate()
	GameRng.new(SEED).shuffle(a)
	GameRng.new(SEED).shuffle(b)
	assert_eq(a, b)
	assert_ne(a, original, "20 elements should not stay in order")
	var sorted: Array = a.duplicate()
	sorted.sort()
	assert_eq(sorted, original)


func test_derive_same_label_same_stream() -> void:
	var rng: GameRng = GameRng.new(SEED)
	assert_eq(_draw(rng.derive("map"), 20), _draw(rng.derive("map"), 20))


func test_derive_different_labels_differ_from_each_other_and_parent() -> void:
	var rng: GameRng = GameRng.new(SEED)
	var map_values: Array[int] = _draw(rng.derive("map"), 10)
	assert_ne(map_values, _draw(rng.derive("combat"), 10))
	assert_ne(map_values, _draw(GameRng.new(SEED), 10))


func test_derive_ignores_numbers_already_drawn() -> void:
	var fresh: GameRng = GameRng.new(SEED)
	var used: GameRng = GameRng.new(SEED)
	_draw(used, 57)
	assert_eq(_draw(used.derive("combat"), 10), _draw(fresh.derive("combat"), 10))


func test_nested_derive_is_stable() -> void:
	var a: GameRng = GameRng.new(SEED).derive("battle").derive("turn:12")
	var b: GameRng = GameRng.new(SEED).derive("battle").derive("turn:12")
	assert_eq(_draw(a, 10), _draw(b, 10))
	assert_eq(a.get_seed(), SEED)


func test_save_roundtrip_through_json_continues_sequence() -> void:
	# A seed above 2^53 would lose digits as a JSON number (ADR 0003).
	var big_seed: int = 9_000_000_000_000_000_123
	var original: GameRng = GameRng.new(big_seed).derive("combat")
	_draw(original, 13)
	var json: String = JSON.stringify(original.to_dict())
	var restored: GameRng = GameRng.from_dict(JSON.parse_string(json))
	assert_eq(restored.get_seed(), big_seed)
	assert_eq(_draw(restored, 100), _draw(original, 100))
	assert_eq(_draw(restored.derive("x"), 5), _draw(original.derive("x"), 5))
