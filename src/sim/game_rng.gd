class_name GameRng
extends RefCounted
## The only source of randomness in the simulation (CLAUDE.md rule 4, ADR 0002).
##
## Algorithm: xoshiro128** (Blackman/Vigna), written out here instead of using the engine's
## generator so the sequence can never change with a Godot update: replays, bot tests and
## save games depend on it. All arithmetic works on 32-bit words held in 64-bit ints and
## stays below 2^63, so signed overflow never happens and results are identical everywhere.
##
## Independent streams come from derive(label), e.g. "map" and "combat". An extra random
## call in one system then cannot shift the results of another.

const MASK32: int = 0xFFFFFFFF
const TWO_POW_32: int = 0x1_0000_0000
const _GOLDEN: int = 0x9E3779B9
const _FNV_OFFSET: int = 0x811C9DC5
const _FNV_PRIME: int = 0x01000193

var _seed: int = 0
## 32-bit halves that define this stream; derive() works on these, never on the live state.
var _stream_low: int = 0
var _stream_high: int = 0
var _s0: int = 0
var _s1: int = 0
var _s2: int = 0
var _s3: int = 0


func _init(seed_value: int = 0) -> void:
	_seed = seed_value
	_set_stream(seed_value & MASK32, (seed_value >> 32) & MASK32)


## The game seed this generator (or the stream it was derived from) started with.
func get_seed() -> int:
	return _seed


## Uniform integer in [0, 2^32).
func next_u32() -> int:
	var result: int = (_rotl((_s1 * 5) & MASK32, 7) * 9) & MASK32
	var t: int = (_s1 << 9) & MASK32
	_s2 ^= _s0
	_s3 ^= _s1
	_s1 ^= _s2
	_s0 ^= _s3
	_s2 ^= t
	_s3 = _rotl(_s3, 11)
	return result


## Uniform integer in [min_value, max_value], both inclusive, without modulo bias.
func range_int(min_value: int, max_value: int) -> int:
	var span: int = max_value - min_value + 1
	if span <= 0 or span > TWO_POW_32:
		push_error("GameRng.range_int: invalid range [%d, %d]" % [min_value, max_value])
		return min_value
	# Reject the top remainder of the 32-bit range so every value is equally likely.
	var limit: int = TWO_POW_32 - (TWO_POW_32 % span)
	var r: int = next_u32()
	while r >= limit:
		r = next_u32()
	return min_value + r % span


## True with probability numerator / denominator. Integer odds keep the sim free of floats.
func chance(numerator: int, denominator: int) -> bool:
	if denominator <= 0:
		push_error("GameRng.chance: denominator must be positive, got %d" % denominator)
		return false
	return range_int(0, denominator - 1) < numerator


## Uniform index into a collection of `size` elements.
func pick_index(size: int) -> int:
	return range_int(0, size - 1)


## Fisher-Yates shuffle in place.
func shuffle(array: Array) -> void:
	for i: int in range(array.size() - 1, 0, -1):
		var j: int = range_int(0, i)
		var tmp: Variant = array[i]
		array[i] = array[j]
		array[j] = tmp


## A new, independent stream named `label`. Depends only on this stream's origin and the
## label, not on how many numbers were drawn so far, so it is stable across code changes.
func derive(label: String) -> GameRng:
	var h: int = _fnv1a32(label)
	var derived: GameRng = GameRng.new(_seed)
	derived._set_stream(_mix32(_stream_low ^ h), _mix32(_stream_high ^ _mix32((h + _GOLDEN) & MASK32)))
	return derived


## Save-game form (ADR 0003): the seed as a string because JSON would round a 64-bit int.
## All other values are below 2^32 and survive JSON's float conversion exactly.
func to_dict() -> Dictionary:
	return {
		"seed": str(_seed),
		"stream": [_stream_low, _stream_high],
		"state": [_s0, _s1, _s2, _s3],
	}


static func is_valid_dict(data: Dictionary) -> bool:
	if not DictCheck.has_type(data, "seed", TYPE_STRING) or not String(data["seed"]).is_valid_int():
		return false
	if not DictCheck.has_int_array(data, "stream", 2, 0, MASK32):
		return false
	if not DictCheck.has_int_array(data, "state", 4, 0, MASK32):
		return false
	var state: Array = data["state"]
	# An all-zero state would make xoshiro return zeros forever.
	return state.any(func(word: Variant) -> bool: return int(word) != 0)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> GameRng:
	var rng: GameRng = GameRng.new(String(data["seed"]).to_int())
	var stream: Array = data["stream"]
	var state: Array = data["state"]
	rng._stream_low = int(stream[0])
	rng._stream_high = int(stream[1])
	rng._s0 = int(state[0])
	rng._s1 = int(state[1])
	rng._s2 = int(state[2])
	rng._s3 = int(state[3])
	return rng


func _set_stream(low: int, high: int) -> void:
	_stream_low = low
	_stream_high = high
	# Each word comes from a bijective mix of one half, so different streams never share a state.
	_s0 = _mix32((low + _GOLDEN) & MASK32)
	_s1 = _mix32((low + 2 * _GOLDEN) & MASK32)
	_s2 = _mix32((high + 3 * _GOLDEN) & MASK32)
	_s3 = _mix32((high + 4 * _GOLDEN) & MASK32)
	if _s0 == 0 and _s1 == 0 and _s2 == 0 and _s3 == 0:
		_s0 = 1  # xoshiro must never run with an all-zero state.


static func _rotl(x: int, k: int) -> int:
	return ((x << k) | (x >> (32 - k))) & MASK32


## a * b mod 2^32, split into 16-bit parts so the intermediate product stays below 2^48.
static func _mul32(a: int, b: int) -> int:
	var low_part: int = a * (b & 0xFFFF)
	var high_part: int = ((a * (b >> 16)) & 0xFFFF) << 16
	return (low_part + high_part) & MASK32


## MurmurHash3 finalizer: a bijection on 32-bit values with good avalanche.
static func _mix32(value: int) -> int:
	var x: int = value & MASK32
	x ^= x >> 16
	x = _mul32(x, 0x85EBCA6B)
	x ^= x >> 13
	x = _mul32(x, 0xC2B2AE35)
	x ^= x >> 16
	return x


static func _fnv1a32(text: String) -> int:
	var h: int = _FNV_OFFSET
	for byte: int in text.to_utf8_buffer():
		h = _mul32(h ^ byte, _FNV_PRIME)
	return h
