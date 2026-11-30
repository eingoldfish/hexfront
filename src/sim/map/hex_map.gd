class_name HexMap
extends RefCounted
## The world map: a hexagon of all hexes within `radius` of the origin (ADR 0005).
##
## Each tile has four terrain layers: climate, relief, forest and the climate zone, which only
## sets the look of land (ADR 0025). Rivers run along the edges between tiles. Tiles are stored row by row in packed arrays (one byte per tile and layer),
## which keeps 2,600+ tiles cheap enough for bot path searches on a phone.
##
## Rivers: every tile owns its three edges towards directions 0..2 (east, north-east,
## north-west) as bits of one byte. The edge towards directions 3..5 belongs to that
## neighbour, so each edge exists exactly once.

const ORIGIN: Vector2i = Vector2i.ZERO
const OWNED_EDGE_DIRECTIONS: int = 3
## Zone layer value of a tile without a zone (water).
const NO_ZONE: int = 255
## Largest radius a saved map or a hex in a save may have: above the biggest map a player can
## choose (land radius 200 plus the open sea, ADR 0025). A test keeps the two in step.
const MAX_RADIUS: int = 250

var radius: int = 0
var catalog: TerrainCatalog

var _row_start: PackedInt32Array = []
var _hexes: Array[Vector2i] = []
var _climate: PackedByteArray = []
var _zone: PackedByteArray = []
var _relief: PackedByteArray = []
var _forest: PackedByteArray = []
var _rivers: PackedByteArray = []
var _roads: PackedByteArray = []


## A map of open water (the catalog's default climate) and flat relief everywhere.
static func create(map_radius: int, terrain: TerrainCatalog) -> HexMap:
	var map: HexMap = HexMap.new()
	map.radius = map_radius
	map.catalog = terrain
	map._build_layout()
	var count: int = map._hexes.size()
	map._climate.resize(count)
	map._climate.fill(terrain.climate_index(terrain.default_climate_id))
	map._zone.resize(count)
	map._zone.fill(map._default_zone(terrain.default_climate_id))
	map._relief.resize(count)
	map._relief.fill(terrain.relief_index(terrain.flat_relief_id))
	map._forest.resize(count)
	map._rivers.resize(count)
	map._roads.resize(count)
	return map


func tile_count() -> int:
	return _hexes.size()


func contains(hex: Vector2i) -> bool:
	return HexMath.distance(ORIGIN, hex) <= radius


## Position of the tile in the packed arrays, or -1 outside the map.
func index_of(hex: Vector2i) -> int:
	if not contains(hex):
		return -1
	return _row_start[hex.y + radius] + hex.x - _row_q_min(hex.y)


func hex_at(index: int) -> Vector2i:
	return _hexes[index]


## All tiles in storage order (row by row, west to east). Deterministic.
func all_hexes() -> Array[Vector2i]:
	return _hexes.duplicate()


func get_climate(hex: Vector2i) -> TerrainClimate:
	return catalog.climates[_climate[index_of(hex)]]


## Also gives the tile the climate's default zone; set_zone() may choose another one after.
func set_climate(hex: Vector2i, climate_id: StringName) -> void:
	var index: int = index_of(hex)
	_climate[index] = catalog.climate_index(climate_id)
	_zone[index] = _default_zone(climate_id)


## The climate zone of the tile, or null on water.
func get_zone(hex: Vector2i) -> TerrainZone:
	var zone: int = _zone[index_of(hex)]
	return null if zone == NO_ZONE else catalog.zones[zone]


func set_zone(hex: Vector2i, zone_id: StringName) -> void:
	var zone: int = catalog.zone_index(zone_id)
	_zone[index_of(hex)] = NO_ZONE if zone < 0 else zone


func get_relief(hex: Vector2i) -> TerrainRelief:
	return catalog.reliefs[_relief[index_of(hex)]]


func set_relief(hex: Vector2i, relief_id: StringName) -> void:
	_relief[index_of(hex)] = catalog.relief_index(relief_id)


func has_forest(hex: Vector2i) -> bool:
	return _forest[index_of(hex)] != 0


func set_forest(hex: Vector2i, forested: bool) -> void:
	_forest[index_of(hex)] = 1 if forested else 0


func has_road(hex: Vector2i) -> bool:
	return _roads[index_of(hex)] != 0


func set_road(hex: Vector2i, present: bool) -> void:
	_roads[index_of(hex)] = 1 if present else 0


## True if a river runs along the edge between the two neighbouring tiles.
func has_river(a: Vector2i, b: Vector2i) -> bool:
	var edge: Vector2i = _edge_owner_and_bit(a, b)
	return edge.x >= 0 and (_rivers[edge.x] & (1 << edge.y)) != 0


## True if a river runs along at least one edge of the tile.
func touches_river(hex: Vector2i) -> bool:
	for n: Vector2i in HexMath.neighbors(hex):
		if contains(n) and has_river(hex, n):
			return true
	return false


## Sets or clears the river on the edge between two neighbouring tiles of this map.
## Returns false (and changes nothing) if they are not neighbours or one lies outside.
func set_river(a: Vector2i, b: Vector2i, present: bool) -> bool:
	var edge: Vector2i = _edge_owner_and_bit(a, b)
	if edge.x < 0:
		return false
	if present:
		_rivers[edge.x] |= 1 << edge.y
	else:
		_rivers[edge.x] &= ~(1 << edge.y)
	return true


## True if a land army may be on this tile at all: on the map, no water, no high mountains,
## and mountains only with the mountain ability.
func can_land_army_stand_on(hex: Vector2i, can_enter_mountains: bool) -> bool:
	if not contains(hex):
		return false
	var relief: TerrainRelief = get_relief(hex)
	if get_climate(hex).is_water or relief.impassable:
		return false
	return can_enter_mountains or not relief.requires_mountain_ability


## Cost for a land army to step from `from` onto its neighbour `to`, or
## HexPathfinder.IMPASSABLE. Usable directly as the pathfinder's step cost.
func land_move_cost(from: Vector2i, to: Vector2i, can_enter_mountains: bool) -> int:
	if not can_land_army_stand_on(to, can_enter_mountains):
		return HexPathfinder.IMPASSABLE
	var climate: TerrainClimate = get_climate(to)
	var relief: TerrainRelief = get_relief(to)
	# Checked after passability: a road speeds movement up but never opens blocked terrain.
	if contains(from) and has_road(from) and has_road(to):
		return catalog.road_move_cost
	var cost: int = climate.move_cost + relief.extra_move_cost
	if has_forest(to):
		cost += catalog.forest_extra_move_cost
	if has_river(from, to):
		cost += catalog.river_crossing_extra_cost
	return cost


## Save form (ADR 0003). Terrain is stored as indices into a per-save palette of ids, so a
## reordered or extended catalog still loads old saves correctly.
func to_dict() -> Dictionary:
	var climate_ids: Array[String] = []
	for climate: TerrainClimate in catalog.climates:
		climate_ids.append(String(climate.id))
	var relief_ids: Array[String] = []
	for relief: TerrainRelief in catalog.reliefs:
		relief_ids.append(String(relief.id))
	var zone_ids: Array[String] = []
	for zone: TerrainZone in catalog.zones:
		zone_ids.append(String(zone.id))
	return {
		"radius": radius,
		"climate_ids": climate_ids,
		"climate": Array(_climate),
		"zone_ids": zone_ids,
		# -1 for tiles without a zone.
		"zone": Array(_zone).map(func(zone: int) -> int: return -1 if zone == NO_ZONE else zone),
		"relief_ids": relief_ids,
		"relief": Array(_relief),
		"forest": Array(_forest),
		"rivers": Array(_rivers),
		"roads": Array(_roads),
	}


static func is_valid_dict(data: Dictionary, terrain: TerrainCatalog) -> bool:
	if not DictCheck.has_int(data, "radius", 0, MAX_RADIUS):
		return false
	var count: int = 3 * int(data["radius"]) * (int(data["radius"]) + 1) + 1
	for key: String in ["climate_ids", "relief_ids"]:
		if not DictCheck.has_type(data, key, TYPE_ARRAY):
			return false
	var climate_ids: Array = data["climate_ids"]
	var relief_ids: Array = data["relief_ids"]
	for id: Variant in climate_ids:
		if not id is String or terrain.climate_index(StringName(id)) < 0:
			return false
	for id: Variant in relief_ids:
		if not id is String or terrain.relief_index(StringName(id)) < 0:
			return false
	if not _zones_are_valid(data, terrain, count):
		return false
	return (
		climate_ids.size() > 0
		and relief_ids.size() > 0
		and DictCheck.has_int_array(data, "climate", count, 0, climate_ids.size() - 1)
		and DictCheck.has_int_array(data, "relief", count, 0, relief_ids.size() - 1)
		and DictCheck.has_int_array(data, "forest", count, 0, 1)
		and DictCheck.has_int_array(data, "rivers", count, 0, (1 << OWNED_EDGE_DIRECTIONS) - 1)
		and DictCheck.has_int_array(data, "roads", count, 0, 1)
	)


## Maps from before the zones (ADR 0025) have none; then both keys are missing.
static func _zones_are_valid(data: Dictionary, terrain: TerrainCatalog, count: int) -> bool:
	if not data.has("zone_ids") and not data.has("zone"):
		return true
	if not DictCheck.has_type(data, "zone_ids", TYPE_ARRAY):
		return false
	var zone_ids: Array = data["zone_ids"]
	for id: Variant in zone_ids:
		if not id is String or terrain.zone_index(StringName(id)) < 0:
			return false
	return DictCheck.has_int_array(data, "zone", count, -1, zone_ids.size() - 1)


## Expects data that passed is_valid_dict() with the same catalog.
static func from_dict(data: Dictionary, terrain: TerrainCatalog) -> HexMap:
	var map: HexMap = create(int(data["radius"]), terrain)
	var climate_remap: PackedByteArray = _palette_to_catalog(data["climate_ids"], terrain.climate_index)
	var relief_remap: PackedByteArray = _palette_to_catalog(data["relief_ids"], terrain.relief_index)
	var climate: Array = data["climate"]
	var relief: Array = data["relief"]
	var forest: Array = data["forest"]
	var rivers: Array = data["rivers"]
	var roads: Array = data["roads"]
	var has_zones: bool = data.has("zone")
	var zone_remap: PackedByteArray = _palette_to_catalog(data.get("zone_ids", []), terrain.zone_index)
	var zone: Array = data.get("zone", [])
	for i: int in map.tile_count():
		map._climate[i] = climate_remap[int(climate[i])]
		if has_zones:
			map._zone[i] = NO_ZONE if int(zone[i]) < 0 else zone_remap[int(zone[i])]
		else:
			map._zone[i] = map._default_zone(terrain.climates[map._climate[i]].id)
		map._relief[i] = relief_remap[int(relief[i])]
		map._forest[i] = int(forest[i])
		map._rivers[i] = int(rivers[i])
		map._roads[i] = int(roads[i])
	return map


static func _palette_to_catalog(palette: Array, index_of_id: Callable) -> PackedByteArray:
	var remap: PackedByteArray = []
	for id: Variant in palette:
		remap.append(index_of_id.call(StringName(String(id))))
	return remap


func _default_zone(climate_id: StringName) -> int:
	var zone: int = catalog.default_zone_index(climate_id)
	return NO_ZONE if zone < 0 else zone


func _row_q_min(r: int) -> int:
	return maxi(-radius, -r - radius)


func _build_layout() -> void:
	_row_start.clear()
	_hexes.clear()
	for r: int in range(-radius, radius + 1):
		_row_start.append(_hexes.size())
		for q: int in range(_row_q_min(r), mini(radius, -r + radius) + 1):
			_hexes.append(Vector2i(q, r))


## (owner tile index, bit) of the edge between two neighbours, or (-1, -1).
func _edge_owner_and_bit(a: Vector2i, b: Vector2i) -> Vector2i:
	var direction: int = HexMath.direction_to(a, b)
	if direction < 0 or not contains(a) or not contains(b):
		return Vector2i(-1, -1)
	if direction < OWNED_EDGE_DIRECTIONS:
		return Vector2i(index_of(a), direction)
	return Vector2i(index_of(b), HexMath.opposite_direction(direction))
