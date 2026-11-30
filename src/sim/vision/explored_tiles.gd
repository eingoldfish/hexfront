class_name ExploredTiles
extends RefCounted
## Which tiles one player has explored (ADR 0007), one bit per tile in map storage order.
## Saved as base64: about 440 characters for a large map instead of 2,600 JSON numbers.

var _bits: PackedByteArray = []
var _tile_count: int = 0
## Kept up to date by mark(), so asking "did anything new get explored?" costs nothing.
var _explored_count: int = 0
## The explored tiles in the order they were explored, so the view can ask for only what is
## new instead of looking at every tile of a big map (ADR 0025). Not saved: a loaded one lists
## its tiles in storage order.
var _order: PackedInt32Array = []


static func create(tile_count: int) -> ExploredTiles:
	var explored: ExploredTiles = ExploredTiles.new()
	explored._tile_count = tile_count
	explored._bits.resize(_byte_count(tile_count))
	return explored


func is_explored(index: int) -> bool:
	return (_bits[index >> 3] & (1 << (index & 7))) != 0


func mark(index: int) -> void:
	if not is_explored(index):
		_bits[index >> 3] |= 1 << (index & 7)
		_explored_count += 1
		_order.append(index)


## Explored tiles never become unexplored, so an unchanged count means nothing changed.
func explored_count() -> int:
	return _explored_count


## The tiles explored after the first `count` ones, in the order they were explored.
func explored_since(count: int) -> PackedInt32Array:
	return _order.slice(clampi(count, 0, _order.size()))


## A copy that does not change when this one does.
func copy() -> ExploredTiles:
	var other: ExploredTiles = ExploredTiles.new()
	other._tile_count = _tile_count
	other._bits = _bits.duplicate()
	other._explored_count = _explored_count
	other._order = _order.duplicate()
	return other


func to_base64() -> String:
	return Marshalls.raw_to_base64(_bits)


## Checks length and alphabet first: the engine's decoder logs an error on malformed input,
## and a damaged save should be rejected quietly with a clear message instead.
static func is_valid_base64(text: String, tile_count: int) -> bool:
	@warning_ignore("integer_division")
	var expected_length: int = (_byte_count(tile_count) + 2) / 3 * 4
	if text.length() != expected_length or _base64_pattern().search(text) == null:
		return false
	return Marshalls.base64_to_raw(text).size() == _byte_count(tile_count)


static func _base64_pattern() -> RegEx:
	return RegEx.create_from_string("^[A-Za-z0-9+/]*={0,2}$")


## Expects text that passed is_valid_base64() with the same tile count.
static func from_base64(text: String, tile_count: int) -> ExploredTiles:
	var explored: ExploredTiles = ExploredTiles.new()
	explored._tile_count = tile_count
	explored._bits = Marshalls.base64_to_raw(text)
	for i: int in tile_count:
		if explored.is_explored(i):
			explored._explored_count += 1
			explored._order.append(i)
	return explored


static func _byte_count(tile_count: int) -> int:
	return (tile_count + 7) >> 3
