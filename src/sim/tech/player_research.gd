class_name PlayerResearch
extends RefCounted
## What one player has researched and what they are researching (ADR 0021): one technology
## at a time.

var researched: Array[StringName] = []
## The technology in progress, or empty.
var current_id: StringName = &""
var turns_left: int = 0


func has(tech_id: StringName) -> bool:
	return researched.has(tech_id)


func is_researching() -> bool:
	return current_id != &""


func to_dict() -> Dictionary:
	return {
		"researched": researched.map(func(id: StringName) -> String: return String(id)),
		"current_id": String(current_id),
		"turns_left": turns_left,
	}


static func is_valid_dict(data: Dictionary, catalog: TechCatalog) -> bool:
	if not DictCheck.has_type(data, "researched", TYPE_ARRAY) or not DictCheck.has_type(data, "current_id", TYPE_STRING):
		return false
	if not DictCheck.has_int(data, "turns_left", 0, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var seen: Dictionary[StringName, bool] = {}
	for entry: Variant in data["researched"]:
		if not entry is String:
			return false
		var tech_id: StringName = StringName(entry as String)
		if seen.has(tech_id) or catalog.find(tech_id) == null:
			return false
		seen[tech_id] = true
	# Nothing is researched that lacks what it requires.
	for tech_id: StringName in seen:
		for required: StringName in catalog.find(tech_id).requires:
			if not seen.has(required):
				return false
	var current: StringName = StringName(String(data["current_id"]))
	if current == &"":
		return int(data["turns_left"]) == 0
	return catalog.find(current) != null and not seen.has(current) and int(data["turns_left"]) >= 1


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> PlayerResearch:
	var research: PlayerResearch = PlayerResearch.new()
	for entry: String in data["researched"]:
		research.researched.append(StringName(entry))
	research.current_id = StringName(String(data["current_id"]))
	research.turns_left = int(data["turns_left"])
	return research
