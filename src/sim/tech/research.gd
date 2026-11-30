class_name Research
extends RefCounted
## Rules of researching and what technologies do (ADR 0021). Everything else asks here what
## a player's technologies change, so no rule looks into the tree itself.


## The technologies this player can start now, whether they can pay or not: not researched,
## not in progress, everything they require researched.
static func available(state: GameState, player_id: int) -> Array[TechType]:
	var research: PlayerResearch = state.research_of(player_id)
	return state.rules.techs.techs.filter(func(tech: TechType) -> bool:
		return not research.has(tech.id) and research.current_id != tech.id and missing_requirements(state, player_id, tech).is_empty())


## The technologies `tech` requires that the player has not researched.
static func missing_requirements(state: GameState, player_id: int, tech: TechType) -> Array[StringName]:
	var research: PlayerResearch = state.research_of(player_id)
	return tech.requires.filter(func(required: StringName) -> bool: return not research.has(required))


## What `tech` costs this player now: more with every city they own.
static func price(state: GameState, player_id: int, tech: TechType) -> Dictionary[StringName, int]:
	return state.rules.techs.price_for(tech, state.cities_of(player_id).size())


## Moves a player's research one turn on. The end-turn command calls this for the player
## whose turn begins.
static func advance(state: GameState, player_id: int) -> Array[GameEvent]:
	var research: PlayerResearch = state.research_of(player_id)
	if not research.is_researching():
		return []
	research.turns_left = maxi(research.turns_left - 1, 0)
	if research.turns_left > 0:
		return []
	var done: StringName = research.current_id
	research.researched.append(done)
	research.current_id = &""
	return [TechResearchedEvent.create(player_id, done)]


# --- Effects ---


static func _researched(state: GameState, player_id: int) -> Array[TechType]:
	var result: Array[TechType] = []
	for tech_id: StringName in state.research_of(player_id).researched:
		var tech: TechType = state.rules.techs.find(tech_id)
		if tech != null:
			result.append(tech)
	return result


## True if this player's cities can choose the improvement: it is open from the start or
## its technology is researched.
static func is_improvement_unlocked(state: GameState, player_id: int, improvement_id: StringName) -> bool:
	var tech: TechType = state.rules.techs.unlocking_tech_of_improvement(improvement_id)
	return tech == null or state.research_of(player_id).has(tech.id)


## The improvements the city's owner can choose there now: not chosen yet, and open to them.
static func open_improvements(state: GameState, city: City) -> Array[CityImprovement]:
	return state.rules.city.open_improvements(city).filter(
		func(improvement: CityImprovement) -> bool: return is_improvement_unlocked(state, city.owner_id, improvement.id)
	)


## True if the next upgrade of this city lets its owner choose an improvement: there is
## one left for them that no earlier upgrade's choice is waiting for. Otherwise it brings
## the plain upgrade's yield.
static func next_upgrade_brings_choice(state: GameState, city: City) -> bool:
	return open_improvements(state, city).size() > city.open_choices


## True if this player's cities can train the troop: it is open from the start or its
## technology is researched.
static func is_unit_unlocked(state: GameState, player_id: int, unit_type_id: StringName) -> bool:
	var tech: TechType = state.rules.techs.unlocking_tech(unit_type_id)
	return tech == null or state.research_of(player_id).has(tech.id)


## The most troops one army of this player may hold.
static func max_units_per_army(state: GameState, player_id: int) -> int:
	var total: int = state.rules.army.max_units_per_army
	for tech: TechType in _researched(state, player_id):
		total += tech.army_size_bonus
	return total


## The technologies that give a kind of building a further level, in the order of the tree:
## the first one stands for level 2, the next for level 3.
static func building_upgrade_techs(rules: GameRules, building: BuildingType) -> Array[TechType]:
	return rules.techs.techs.filter(func(tech: TechType) -> bool: return tech.building_yield_bonus.has(building.id))


## The highest level this player can raise a building of this kind to: one more for every
## technology of theirs that improves it.
static func max_building_level(state: GameState, player_id: int, building: BuildingType) -> int:
	var level: int = 1
	var research: PlayerResearch = state.research_of(player_id)
	for tech: TechType in building_upgrade_techs(state.rules, building):
		if research.has(tech.id):
			level += 1
	return level


## What a building of this kind yields per turn at a level. The level belongs to the
## building, whoever owns it: a conquered sawmill keeps what was built into it.
static func building_yield_at_level(rules: GameRules, building: BuildingType, level: int) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = building.yield_per_turn.duplicate()
	var techs: Array[TechType] = building_upgrade_techs(rules, building)
	for i: int in mini(level - 1, techs.size()):
		var bonus: Dictionary = techs[i].building_yield_bonus[building.id]
		for resource_id: StringName in bonus:
			total[resource_id] = total.get(resource_id, 0) + int(bonus[resource_id])
	return total


## What the next level of the building on `hex` adds to its yield, or nothing if the tree
## has no further level for it.
static func next_level_gain(state: GameState, hex: Vector2i) -> Dictionary[StringName, int]:
	var building: BuildingType = state.building_at(hex)
	var gain: Dictionary[StringName, int] = {}
	if building == null:
		return gain
	var level: int = state.building_level(hex)
	var now: Dictionary[StringName, int] = building_yield_at_level(state.rules, building, level)
	var then: Dictionary[StringName, int] = building_yield_at_level(state.rules, building, level + 1)
	for resource_id: StringName in then:
		if then[resource_id] > now.get(resource_id, 0):
			gain[resource_id] = then[resource_id] - now.get(resource_id, 0)
	return gain


## What a road on `hex` costs this player.
static func road_cost(state: GameState, player_id: int, hex: Vector2i) -> Dictionary[StringName, int]:
	if _researched(state, player_id).any(func(tech: TechType) -> bool: return tech.builds_bridges):
		return state.rules.economy.road_cost.duplicate()
	return state.rules.economy.road_cost_at(state.map, hex)
