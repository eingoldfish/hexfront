class_name TechCatalog
extends Resource
## The tech tree (ADR 0021): all technologies, their branches and how prices grow. Loaded
## from data/techs/tech_catalog.tres. Starting values, not balancing.

const DEFAULT_PATH: String = "res://data/techs/tech_catalog.tres"

@export var techs: Array[TechType] = []
## Branch id -> name shown to the player, in the order the branches are listed.
@export var branch_names: Dictionary[StringName, String] = {}
## Every city after the first makes research this many percent dearer. Below 100, so a
## bigger realm still researches more in total (ADR 0021, question D).
@export var price_percent_per_extra_city: int = 0


static func load_default() -> TechCatalog:
	return load(DEFAULT_PATH) as TechCatalog


func find(tech_id: StringName) -> TechType:
	for tech: TechType in techs:
		if tech.id == tech_id:
			return tech
	return null


## What a technology costs a player with this many cities, rounded up per resource.
func price_for(tech: TechType, city_count: int) -> Dictionary[StringName, int]:
	var percent: int = 100 + maxi(city_count - 1, 0) * price_percent_per_extra_city
	var price: Dictionary[StringName, int] = {}
	for resource_id: StringName in tech.cost:
		@warning_ignore("integer_division")
		price[resource_id] = (tech.cost[resource_id] * percent + 99) / 100
	return price


## The technology that opens this troop, or null if the troop is open from the start.
func unlocking_tech(unit_type_id: StringName) -> TechType:
	for tech: TechType in techs:
		if tech.unlocks_unit_ids.has(unit_type_id):
			return tech
	return null


## The technology that opens this city improvement, or null if it is open from the start.
func unlocking_tech_of_improvement(improvement_id: StringName) -> TechType:
	for tech: TechType in techs:
		if tech.unlocks_improvement_ids.has(improvement_id):
			return tech
	return null


## The most troops an army can ever hold more than the base: every bonus together.
func total_army_size_bonus() -> int:
	var total: int = 0
	for tech: TechType in techs:
		total += tech.army_size_bonus
	return total


## What is wrong with the tree, one line per problem; empty if it can be played.
func problems(resources: ResourceCatalog, units: UnitCatalog, buildings: BuildingCatalog) -> PackedStringArray:
	var found: PackedStringArray = []
	var ids: Dictionary[StringName, bool] = {}
	for tech: TechType in techs:
		if tech.id == &"" or ids.has(tech.id):
			found.append("technology id '%s' is empty or used twice" % tech.id)
		ids[tech.id] = true
		if not branch_names.has(tech.branch):
			found.append("%s: unknown branch '%s'" % [tech.id, tech.branch])
		if not resources.is_amount_list(tech.cost) or tech.research_turns < 1:
			found.append("%s: bad cost or research time" % tech.id)
		for unit_id: StringName in tech.unlocks_unit_ids:
			if units.find(unit_id) == null:
				found.append("%s: unknown troop '%s'" % [tech.id, unit_id])
		for building_id: StringName in tech.building_yield_bonus:
			var bonus: Dictionary[StringName, int] = {}
			bonus.assign(tech.building_yield_bonus[building_id])
			if buildings.find(building_id) == null or not resources.is_amount_list(bonus):
				found.append("%s: bad yield bonus for '%s'" % [tech.id, building_id])
	for tech: TechType in techs:
		for required: StringName in tech.requires:
			if not ids.has(required):
				found.append("%s: requires unknown technology '%s'" % [tech.id, required])
		if _requires_itself(tech, tech.id, 0):
			found.append("%s: requires itself in a circle" % tech.id)
	return found


func _requires_itself(tech: TechType, start_id: StringName, depth: int) -> bool:
	if depth > techs.size():
		return true
	for required: StringName in tech.requires:
		var other: TechType = find(required)
		if required == start_id or (other != null and _requires_itself(other, start_id, depth + 1)):
			return true
	return false
