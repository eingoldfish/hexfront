class_name SeaTravel
extends RefCounted
## What the sea rules ask about the world (ADR 0022). An army does not remember being a
## ship: it is one while it stands on water.
##
## - An army boards its small ship on a harbour of its owner and leaves it by landing. Both
##   take the rest of its movement for the turn.
## - The ship is free and gone on landing. Without a harbour there is no way back: a landed
##   army is stranded until its owner has a harbour there.
## - Ships meet only ships. Nothing fights between water and land, in either direction.


static func is_water(state: GameState, hex: Vector2i) -> bool:
	return state.map.contains(hex) and state.map.get_climate(hex).is_water


static func is_at_sea(state: GameState, army: Army) -> bool:
	return is_water(state, army.hex)


## True if this player's ships can be on this tile of water: they have the technology its
## kind of water asks for.
static func can_sail(state: GameState, player_id: int, hex: Vector2i) -> bool:
	if not is_water(state, hex):
		return false
	var access: Dictionary[StringName, StringName] = state.rules.naval.water_access
	var climate_id: StringName = state.map.get_climate(hex).id
	return access.has(climate_id) and state.research_of(player_id).has(access[climate_id])


## True if a harbour of this player stands on `hex`: the harbour building, in the territory
## of one of their cities.
static func has_harbor_of(state: GameState, player_id: int, hex: Vector2i) -> bool:
	if state.buildings.get(hex, &"") != state.rules.naval.harbor_building_id:
		return false
	var city: City = state.find_city(Territory.city_by_hex(state).get(hex, -1))
	return city != null and city.owner_id == player_id


## True if the tile is land with water next to it.
static func is_coast(map: HexMap, hex: Vector2i) -> bool:
	if not map.contains(hex) or map.get_climate(hex).is_water:
		return false
	for neighbour: Vector2i in HexMath.neighbors(hex):
		if map.contains(neighbour) and map.get_climate(neighbour).is_water:
			return true
	return false


## Movement points the army gets at the start of its owner's turn: its troops' on land, the
## ship's on water.
static func turn_movement(state: GameState, army: Army) -> int:
	if is_at_sea(state, army):
		return state.rules.naval.ship_movement_points
	return army.movement_points(state.rules.units)
