class_name MapGenerator
extends RefCounted
## Builds an earth-like HexMap from a seed (ADR 0005): continents from plates, mountain chains
## along plate boundaries, lakes, climate zones by latitude, forests and rivers.
##
## Integer arithmetic only. Floating-point noise or sin/sqrt can differ in the last bit between
## Android and desktop, and then one seed would give two maps. All randomness comes from the
## "map" stream of the match's GameRng, so the map does not depend on any other system.

const NO_PLATE: int = -1
const WATER_LEVEL: int = -1

var _map: HexMap
var _rng: GameRng
var _settings: MapGenSettings
var _catalog: TerrainCatalog
## Per tile index: plate id, land flag, relief elevation level (WATER_LEVEL on water),
## distance to the nearest water tile (0 on water).
var _plate: PackedInt32Array = []
var _land: PackedByteArray = []
var _level: PackedInt32Array = []
var _coast_distance: PackedInt32Array = []
## Relief ids by elevation level, from the catalog.
var _relief_by_level: Dictionary[int, StringName] = {}


static func generate(
	rng: GameRng, radius: int, catalog: TerrainCatalog, settings: MapGenSettings
) -> HexMap:
	var generator: MapGenerator = MapGenerator.new()
	generator._setup(rng.derive("map"), radius, catalog, settings)
	generator._run()
	return generator._map


func _setup(rng: GameRng, radius: int, catalog: TerrainCatalog, settings: MapGenSettings) -> void:
	_rng = rng
	_catalog = catalog
	_settings = settings
	_map = HexMap.create(radius, catalog)
	var count: int = _map.tile_count()
	_plate.resize(count)
	_plate.fill(NO_PLATE)
	_land.resize(count)
	_level.resize(count)
	_level.fill(WATER_LEVEL)
	_coast_distance.resize(count)
	for relief: TerrainRelief in catalog.reliefs:
		_relief_by_level[relief.elevation_level] = relief.id


func _run() -> void:
	var plate_count: int = _grow_plates()
	_raise_continents(plate_count)
	_roughen_coastline()
	_build_mountains()
	_place_lakes()
	_compute_coast_distance()
	_write_relief()
	_write_climate()
	_write_forest()
	RiverTracer.new(_map, _rng, _level, _coast_distance, _settings).trace_all(_land_count())


# --- Plates and land ---------------------------------------------------------------------

## Random flood fill from scattered seeds; gives irregular, blob-shaped plates.
func _grow_plates() -> int:
	var count: int = _map.tile_count()
	@warning_ignore("integer_division")
	var plate_count: int = clampi(count / maxi(1, _settings.tiles_per_plate), mini(2, count), count)
	var order: Array = range(count)
	_rng.shuffle(order)
	var frontier: Array[int] = []
	for plate_id: int in plate_count:
		var seed_index: int = order[plate_id]
		_plate[seed_index] = plate_id
		frontier.append(seed_index)
	while not frontier.is_empty():
		var slot: int = _rng.pick_index(frontier.size())
		var free: Array[int] = _neighbor_indices_where(frontier[slot], func(i: int) -> bool: return _plate[i] == NO_PLATE)
		if free.is_empty():
			frontier[slot] = frontier.back()
			frontier.pop_back()
			continue
		var grown: int = free[_rng.pick_index(free.size())]
		_plate[grown] = _plate[frontier[slot]]
		frontier.append(grown)
	return plate_count


## Turns whole plates into land, in random order, until the land target is reached.
func _raise_continents(plate_count: int) -> void:
	var plate_sizes: PackedInt32Array = []
	plate_sizes.resize(plate_count)
	var inner_count: int = 0
	for i: int in _map.tile_count():
		if not _in_ocean_border(i):
			plate_sizes[_plate[i]] += 1
			inner_count += 1
	@warning_ignore("integer_division")
	var target: int = inner_count * _settings.land_percent / 100
	var plate_order: Array = range(plate_count)
	_rng.shuffle(plate_order)
	var continental: Dictionary[int, bool] = {}
	var land_so_far: int = 0
	for plate_id: int in plate_order:
		if land_so_far >= target:
			break
		continental[plate_id] = true
		land_so_far += plate_sizes[plate_id]
	for i: int in _map.tile_count():
		_land[i] = 1 if continental.has(_plate[i]) and not _in_ocean_border(i) else 0


## Flips some tiles on the land/water border so coasts get bays and peninsulas.
func _roughen_coastline() -> void:
	for _pass: int in _settings.coastline_passes:
		var next: PackedByteArray = _land.duplicate()
		for i: int in _map.tile_count():
			if _in_ocean_border(i):
				continue
			var opposite: Array[int] = _neighbor_indices_where(i, func(n: int) -> bool: return _land[n] != _land[i])
			if not opposite.is_empty() and _rng.chance(_settings.coastline_flip_percent, 100):
				next[i] = 1 - _land[i]
		_land = next


func _in_ocean_border(index: int) -> bool:
	var hex: Vector2i = _map.hex_at(index)
	return HexMath.distance(HexMap.ORIGIN, hex) > _map.radius - _settings.ocean_border_rings


# --- Mountains ---------------------------------------------------------------------------

## Chains rise where plates meet. Each boundary gets a random strength (high chain, medium
## chain, hill country or none); core tiles may become passes. Afterwards every land tile is
## raised to at most one step below its highest neighbour, so the ridge widens into a
## staggered slope: high mountains, then mountains, then hills, then flat land.
func _build_mountains() -> void:
	var strength: Dictionary[Vector2i, int] = {}
	for i: int in _map.tile_count():
		if _land[i] == 0:
			continue
		_level[i] = 0
		var core: int = 0
		for n: int in _neighbor_indices_where(i, func(_n: int) -> bool: return true):
			# Only one side of a boundary forms the ridge, otherwise every chain is two tiles thick.
			var ridge_side: bool = _plate[i] < _plate[n] or _land[n] == 0
			if _plate[n] != _plate[i] and ridge_side:
				core = maxi(core, _boundary_strength(strength, _plate[i], _plate[n]))
		_level[i] = _shape_core_level(core)
		if _level[i] == 0 and _rng.chance(_settings.scattered_hills_percent, 100):
			_level[i] = 1
	_spread_slopes()


func _boundary_strength(strength: Dictionary[Vector2i, int], a: int, b: int) -> int:
	var key: Vector2i = Vector2i(mini(a, b), maxi(a, b))
	if not strength.has(key):
		var roll: int = _rng.range_int(0, 99)
		var high: int = _settings.chain_high_percent
		var medium: int = high + _settings.chain_medium_percent
		var hills: int = medium + _settings.chain_hills_percent
		strength[key] = 3 if roll < high else 2 if roll < medium else 1 if roll < hills else 0
	return strength[key]


func _shape_core_level(core: int) -> int:
	var level: int = core
	if level == 3 and not _rng.chance(_settings.high_mountain_keep_percent, 100):
		level = 2
	if level > 0 and _rng.chance(_settings.pass_percent, 100):
		level -= 1
	return level


func _spread_slopes() -> void:
	var changed: bool = true
	while changed:
		changed = false
		for i: int in _map.tile_count():
			if _land[i] == 0:
				continue
			for n: int in _neighbor_indices_where(i, func(n: int) -> bool: return _land[n] == 1):
				if _level[n] - 1 > _level[i]:
					_level[i] = _level[n] - 1
					changed = true


# --- Lakes, coasts, climate, forest ----------------------------------------------------------

## Small inland lakes on flat ground away from the sea.
func _place_lakes() -> void:
	_compute_coast_distance()
	var candidates: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 1 and _level[i] == 0 and _coast_distance[i] >= _settings.lake_min_coast_distance:
			candidates.append(i)
	_rng.shuffle(candidates)
	@warning_ignore("integer_division")
	var lake_count: int = mini(candidates.size(), _land_count() * _settings.lakes_per_100_land_tiles / 100)
	for k: int in lake_count:
		_land[candidates[k]] = 0
		_level[candidates[k]] = WATER_LEVEL


## Breadth-first distance from every land tile to the nearest water tile.
func _compute_coast_distance() -> void:
	var queue: Array[int] = []
	for i: int in _map.tile_count():
		_coast_distance[i] = 0 if _land[i] == 0 else -1
		if _land[i] == 0:
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for n: int in _neighbor_indices_where(current, func(n: int) -> bool: return _coast_distance[n] == -1):
			_coast_distance[n] = _coast_distance[current] + 1
			queue.append(n)


func _write_relief() -> void:
	for i: int in _map.tile_count():
		_map.set_relief(_map.hex_at(i), _relief_by_level[maxi(_level[i], 0)])


func _write_climate() -> void:
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		if _land[i] == 0:
			# Coastal water and lakes (always surrounded by land) are shallow, open sea is deep.
			var near_land: bool = not _neighbor_indices_where(i, func(n: int) -> bool: return _land[n] == 1).is_empty()
			_map.set_climate(hex, _settings.shallow_water_id if near_land else _settings.deep_water_id)
		else:
			_map.set_climate(hex, _land_climate(i, hex))


func _land_climate(index: int, hex: Vector2i) -> StringName:
	@warning_ignore("integer_division")
	var latitude: int = absi(hex.y) * 100 / maxi(1, _map.radius)
	if latitude >= _settings.ice_latitude_percent:
		return _settings.ice_id
	if latitude >= _settings.tundra_latitude_percent:
		return _settings.tundra_id
	var in_desert_belt: bool = (
		latitude >= _settings.desert_latitude_min_percent
		and latitude <= _settings.desert_latitude_max_percent
		and _coast_distance[index] >= _settings.desert_min_coast_distance
	)
	if in_desert_belt and _rng.chance(_settings.desert_percent, 100):
		return _settings.desert_id
	var wet: bool = _coast_distance[index] <= _settings.grassland_max_coast_distance
	if _rng.chance(_settings.climate_noise_percent, 100):
		wet = not wet
	return _settings.grassland_id if wet else _settings.plains_id


func _write_forest() -> void:
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		if _land[i] == 0 or not _map.get_relief(hex).allows_forest:
			continue
		_map.set_forest(hex, _rng.chance(_map.get_climate(hex).forest_percent, 100))


# --- Helpers ------------------------------------------------------------------------------

func _land_count() -> int:
	return _land.count(1)


## Indices of the on-map neighbours of tile `index` for which `accept(neighbour_index)` holds,
## in direction order.
func _neighbor_indices_where(index: int, accept: Callable) -> Array[int]:
	var result: Array[int] = []
	for hex: Vector2i in HexMath.neighbors(_map.hex_at(index)):
		var n: int = _map.index_of(hex)
		if n >= 0 and accept.call(n):
			result.append(n)
	return result
