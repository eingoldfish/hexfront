class_name DictCheck
extends RefCounted
## Shape checks for serialised data before from_dict() reads it.
##
## GDScript has no exceptions: reading a missing key from a corrupt save would abort
## from_dict() halfway and leave a broken object. So every is_valid_dict() runs first and
## from_dict() may then trust its input. Numbers may arrive as float after JSON (ADR 0003).


## Largest integer a JSON number (double) holds exactly; larger values belong in strings.
const MAX_SAFE_JSON_INT: int = 9_007_199_254_740_991


## True if `value` is a whole number (int, or a float without fraction) within [min_value, max_value].
static func is_int_in_range(value: Variant, min_value: int, max_value: int) -> bool:
	var number: int = 0
	if value is int:
		number = value
	elif value is float:
		var f: float = value
		if f != floorf(f) or f < min_value or f > max_value:
			return false
		number = int(f)
	else:
		return false
	return number >= min_value and number <= max_value


static func has_int(data: Dictionary, key: String, min_value: int, max_value: int) -> bool:
	return data.has(key) and is_int_in_range(data[key], min_value, max_value)


static func has_type(data: Dictionary, key: String, type: Variant.Type) -> bool:
	return data.has(key) and typeof(data[key]) == type


## True if data[key] is an array of exactly `size` whole numbers within the range.
static func has_int_array(data: Dictionary, key: String, size: int, min_value: int, max_value: int) -> bool:
	if not has_type(data, key, TYPE_ARRAY):
		return false
	var values: Array = data[key]
	if values.size() != size:
		return false
	for value: Variant in values:
		if not is_int_in_range(value, min_value, max_value):
			return false
	return true
