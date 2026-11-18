class_name Stockpile
extends RefCounted
## What one player owns of every resource (ADR 0019: one stockpile per player, whatever a
## city earns any city can spend). Amounts are never negative.

var _amounts: Dictionary[StringName, int] = {}


static func create(amounts: Dictionary[StringName, int]) -> Stockpile:
	var stockpile: Stockpile = Stockpile.new()
	stockpile.add(amounts)
	return stockpile


func amount(resource_id: StringName) -> int:
	return _amounts.get(resource_id, 0)


func can_pay(cost: Dictionary[StringName, int]) -> bool:
	for resource_id: StringName in cost:
		if amount(resource_id) < cost[resource_id]:
			return false
	return true


## Expects a cost that passed can_pay().
func pay(cost: Dictionary[StringName, int]) -> void:
	for resource_id: StringName in cost:
		_amounts[resource_id] = amount(resource_id) - cost[resource_id]


func add(amounts: Dictionary[StringName, int]) -> void:
	for resource_id: StringName in amounts:
		_amounts[resource_id] = amount(resource_id) + amounts[resource_id]


func to_dict() -> Dictionary:
	var result: Dictionary = {}
	for resource_id: StringName in _amounts:
		result[String(resource_id)] = _amounts[resource_id]
	return result


static func is_valid_dict(data: Dictionary, catalog: ResourceCatalog) -> bool:
	for key: Variant in data:
		if not key is String or not catalog.has(StringName(key as String)):
			return false
		if not DictCheck.is_int_in_range(data[key], 0, DictCheck.MAX_SAFE_JSON_INT):
			return false
	return true


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> Stockpile:
	var stockpile: Stockpile = Stockpile.new()
	for key: String in data:
		stockpile._amounts[StringName(key)] = int(data[key])
	return stockpile
