extends GutTest


func test_is_int_in_range_accepts_ints_and_whole_floats() -> void:
	assert_true(DictCheck.is_int_in_range(3, 0, 5))
	assert_true(DictCheck.is_int_in_range(3.0, 0, 5), "JSON delivers numbers as float")
	assert_true(DictCheck.is_int_in_range(0, 0, 0))


func test_is_int_in_range_rejects_fractions_out_of_range_and_other_types() -> void:
	assert_false(DictCheck.is_int_in_range(2.5, 0, 5))
	assert_false(DictCheck.is_int_in_range(6, 0, 5))
	assert_false(DictCheck.is_int_in_range(-1.0, 0, 5))
	assert_false(DictCheck.is_int_in_range("3", 0, 5))
	assert_false(DictCheck.is_int_in_range(null, 0, 5))
	assert_false(DictCheck.is_int_in_range(true, 0, 5))


func test_has_int_array() -> void:
	var data: Dictionary = {"ok": [1, 2.0], "short": [1], "frac": [1, 2.5], "text": "1,2"}
	assert_true(DictCheck.has_int_array(data, "ok", 2, 0, 9))
	assert_false(DictCheck.has_int_array(data, "short", 2, 0, 9))
	assert_false(DictCheck.has_int_array(data, "frac", 2, 0, 9))
	assert_false(DictCheck.has_int_array(data, "text", 2, 0, 9))
	assert_false(DictCheck.has_int_array(data, "missing", 2, 0, 9))
