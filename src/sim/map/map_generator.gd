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
## Shift of the cold zones at points along the map, for the north [0] and the south [1].
var _cold_shifts: Array = [[], []]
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


## How many outer rings of a map of this radius are open sea.
static func ocean_border_rings(radius: int, settings: MapGenSettings) -> int:
	@warning_ignore("integer_division")
	return maxi(settings.ocean_border_rings, radius * settings.ocean_border_per_mille_of_radius / 1000)


## How many land rings inside the ocean border fray out towards the sea. None on maps too
## small to spare them.
static func coast_fade_rings(radius: int, settings: MapGenSettings) -> int:
	var rings: int = settings.coast_fade_percents.size()
	var inner: int = radius - ocean_border_rings(radius, settings) - rings
	return rings if inner >= settings.coast_fade_min_inner_radius else 0


## Cities stand within this distance of the map's centre: inside the frayed land edge.
static func settled_radius(radius: int, settings: MapGenSettings) -> int:
	return radius - ocean_border_rings(radius, settings) - coast_fade_rings(radius, settings)


func _run() -> void:
	var plate_count: int = _grow_plates()
	_raise_continents(plate_count)
	_fray_land_edge()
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


## Thins out the land in the rings next to the ocean border, more the further out, so a
## continent that reaches the edge ends in bays, tongues and islets instead of a straight
## line along the map's hexagon.
func _fray_land_edge() -> void:
	var rings: int = coast_fade_rings(_map.radius, _settings)
	var last_land_ring: int = _map.radius - ocean_border_rings(_map.radius, _settings)
	for i: int in _map.tile_count():
		var depth: int = last_land_ring - HexMath.distance(HexMap.ORIGIN, _map.hex_at(i))
		if depth < 0 or depth >= rings or _land[i] == 0:
			continue
		if not _rng.chance(_settings.coast_fade_percents[depth], 100):
			_land[i] = 0


func _in_ocean_border(index: int) -> bool:
	var hex: Vector2i = _map.hex_at(index)
	return HexMath.distance(HexMap.ORIGIN, hex) > _map.radius - ocean_border_rings(_map.radius, _settings)


# --- Mountains ---------------------------------------------------------------------------

## How often a chain is started anew before the map goes without it.
const CHAIN_ATTEMPTS: int = 40

## Mountains stand only in a few mountain chains. A chain is a line drawn across the land:
## it may be long and stays narrow. A high chain is a one-tile ridge of high mountains whose
## slopes make it three tiles of mountains wide; the other chains are two tiles of mountains
## side by side. Every few tiles a pass crosses the chain: hills or a gap of flat land.
## Chains keep apart from each other. Hill country rises along some plate boundaries and
## in scattered spots. Afterwards the slopes are raised: with foothills every land tile to
## at most one step below its highest neighbour, so a ridge falls off in steps down to
## flat land; without them only the mountains beside a high ridge.
func _build_mountains() -> void:
	for i: int in _map.tile_count():
		if _land[i] == 1:
			_level[i] = 0
	_raise_hill_country()
	_draw_mountain_chains()
	_spread_slopes()


## Hills along some plate boundaries, on one side of the boundary, and in scattered spots.
func _raise_hill_country() -> void:
	var is_hilly: Dictionary[Vector2i, bool] = {}
	for i: int in _map.tile_count():
		if _land[i] == 0:
			continue
		for n: int in _neighbor_indices_where(i, func(_n: int) -> bool: return true):
			if _plate[n] == _plate[i] or not (_plate[i] < _plate[n] or _land[n] == 0):
				continue
			var key: Vector2i = Vector2i(mini(_plate[i], _plate[n]), maxi(_plate[i], _plate[n]))
			if not is_hilly.has(key):
				is_hilly[key] = _rng.chance(_settings.chain_hills_percent, 100)
			if is_hilly[key] and not _rng.chance(_settings.pass_percent, 100):
				_level[i] = 1
		if _level[i] == 0 and _rng.chance(_settings.scattered_hills_percent, 100):
			_level[i] = 1


## Draws the map's chains, one after the other, each away from the ones before.
func _draw_mountain_chains() -> void:
	_compute_coast_distance()
	var starts: Array[int] = []
	for i: int in _map.tile_count():
		# Away from the coast: a chain should cross land, not hug the shore.
		if _land[i] == 1 and _coast_distance[i] >= 2:
			starts.append(i)
	_rng.shuffle(starts)
	var wanted: int = _mountain_chain_count()
	var taken: Array[Vector2i] = []
	var drawn: int = 0
	for attempt: int in mini(starts.size(), wanted * CHAIN_ATTEMPTS):
		if drawn >= wanted:
			break
		var heading: int = _rng.pick_index(HexMath.DIRECTION_COUNT)
		var path: Array[Vector2i] = _trace_chain(_map.hex_at(starts[attempt]), heading, taken)
		if path.size() < _settings.mountain_chain_min_tiles:
			continue
		# The first chain is always high, so every map has high mountains.
		var is_high: bool = drawn == 0 or _rng.chance(_settings.chain_high_percent, 100)
		taken.append_array(_raise_chain(path, heading, is_high))
		drawn += 1


## How many mountain chains this map gets: by its land, give or take a few, at least one.
func _mountain_chain_count() -> int:
	@warning_ignore("integer_division")
	var typical: int = (_land_count() * _settings.mountain_chains_per_1000_land_tiles + 500) / 1000
	var spread: int = _settings.mountain_chain_count_spread
	return _rng.range_int(maxi(typical - spread, 1), maxi(typical + spread, 1))


## The line of a chain from `start`. It sets out on `heading`, changes its course for good
## now and then (never further than the allowed bend, so it cannot curl back) and wiggles
## by single sidesteps. It ends at water, at the ocean border, near another chain, where it
## would touch itself, or at its length. Empty if `start` is too close to another chain.
func _trace_chain(start: Vector2i, heading: int, taken: Array[Vector2i]) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if _is_near_chain(start, taken):
		return path
	@warning_ignore("integer_division")
	var longest: int = maxi(_map.radius * _settings.mountain_chain_max_percent_of_radius / 100, _settings.mountain_chain_min_tiles)
	var length: int = _rng.range_int(_settings.mountain_chain_min_tiles, longest)
	path.append(start)
	var current: Vector2i = start
	var bend: int = 0
	while path.size() < length:
		if _rng.chance(_settings.mountain_chain_bend_percent, 100):
			bend = clampi(bend + (1 if _rng.chance(1, 2) else -1), -_settings.mountain_chain_max_bend, _settings.mountain_chain_max_bend)
		var turn: int = 0
		if _rng.chance(_settings.mountain_chain_turn_percent, 100):
			turn = 1 if _rng.chance(1, 2) else -1
		var next: Vector2i = HexMath.neighbor(current, posmod(heading + bend + turn, HexMath.DIRECTION_COUNT))
		var index: int = _map.index_of(next)
		if index < 0 or _land[index] == 0 or _in_ocean_border(index) or _is_near_chain(next, taken):
			break
		if _touches_own_line(next, path):
			break
		path.append(next)
		current = next
	return path


## True if `hex` lies next to an older part of the line: a chain folding onto itself would
## become a wide massif. The last two tiles are its natural neighbours.
func _touches_own_line(hex: Vector2i, path: Array[Vector2i]) -> bool:
	for k: int in path.size() - 2:
		if HexMath.distance(hex, path[k]) <= 1:
			return true
	return false


func _is_near_chain(hex: Vector2i, taken: Array[Vector2i]) -> bool:
	for other: Vector2i in taken:
		if HexMath.distance(hex, other) < _settings.mountain_chain_separation:
			return true
	return false


## Raises the tiles of a chain and returns every tile it stands on. A high chain is its
## line as a ridge of high mountains; the slopes around it are mountains. A plain chain is
## its line and the tiles on one side of it as mountains. At a pass the chain is lower.
func _raise_chain(path: Array[Vector2i], heading: int, is_high: bool) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	# The second row of a plain chain runs beside the line, two directions off the way the
	# line goes there. It changes sides and leaves gaps now and then.
	var side_turn: int = 2 if _rng.chance(1, 2) else -2
	var has_ridge: bool = false
	var ridge_run: int = 0
	var saddle_left: int = 0
	var until_pass: int = _rng.range_int(_settings.mountain_pass_spacing_min, _settings.mountain_pass_spacing_max)
	for k: int in path.size():
		var is_pass: bool = until_pass == 0 and k < path.size() - 1
		if is_pass:
			until_pass = _rng.range_int(_settings.mountain_pass_spacing_min, _settings.mountain_pass_spacing_max)
		else:
			until_pass -= 1
		var level: int = _settings.mountain_pass_level if is_pass else 3 if is_high else 2
		# Next to a pass a high ridge is only mountains, or its slope would close the pass.
		var beside_pass: bool = until_pass == 0 or (k > 0 and _level[_map.index_of(path[k - 1])] < 2)
		# The first tile that can be a ridge is one, so a high chain is never without it.
		# A long unbroken ridge would make the chain three wide all along: after a few ridge
		# tiles in a row comes a saddle of mountains, where the chain is one tile wide.
		var keeps: bool = not has_ridge or _rng.chance(_settings.high_mountain_keep_percent, 100)
		# In a bend the slopes of both arms meet; a ridge there would make a clump.
		var is_bend: bool = k > 0 and k < path.size() - 1 and HexMath.direction_to(path[k - 1], path[k]) != HexMath.direction_to(path[k], path[k + 1])
		if level == 3 and (beside_pass or is_bend or not keeps or ridge_run >= _settings.high_mountain_max_run or saddle_left > 0):
			level = 2
		has_ridge = has_ridge or level == 3
		if level == 3:
			ridge_run += 1
		elif ridge_run > 0:
			ridge_run = 0
			saddle_left = _settings.high_mountain_min_gap - 1
		else:
			saddle_left = maxi(saddle_left - 1, 0)
		_raise_to(path[k], level)
		tiles.append(path[k])
		if _rng.chance(_settings.mountain_chain_side_switch_percent, 100):
			side_turn = -side_turn
		if not is_high and not _rng.chance(_settings.mountain_chain_gap_percent, 100):
			var along: int = heading if k == 0 else HexMath.direction_to(path[k - 1], path[k])
			var beside: Vector2i = HexMath.neighbor(path[k], posmod(along + side_turn, HexMath.DIRECTION_COUNT))
			var index: int = _map.index_of(beside)
			if index >= 0 and _land[index] == 1 and not _in_ocean_border(index):
				_raise_to(beside, level)
				tiles.append(beside)
	return tiles


## Sets a chain tile's level. A pass lowers what was there; mountains never lower it.
func _raise_to(hex: Vector2i, level: int) -> void:
	var index: int = _map.index_of(hex)
	_level[index] = level if level < 2 else maxi(_level[index], level)


func _spread_slopes() -> void:
	var changed: bool = true
	while changed:
		changed = false
		for i: int in _map.tile_count():
			if _land[i] == 0:
				continue
			for n: int in _neighbor_indices_where(i, func(n: int) -> bool: return _land[n] == 1):
				# Without foothills only mountains are raised: the slopes of a high ridge.
				var raised: int = _level[n] - 1
				if raised > _level[i] and (_settings.mountain_foothills or raised >= 2):
					_level[i] = raised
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
	_draw_cold_shifts()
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
	var cold_latitude: int = latitude + _cold_shift(hex)
	if cold_latitude >= _settings.ice_latitude_percent:
		return _settings.ice_id
	if cold_latitude >= _settings.tundra_latitude_percent:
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


## Draws how far the cold reaches at points along the map, once for the north and once for
## the south. From its own stream of numbers, so the rest of the map does not depend on it.
func _draw_cold_shifts() -> void:
	_cold_shifts = [[], []]
	if _settings.cold_shift_percent <= 0:
		return
	var rng: GameRng = _rng.derive("cold zones")
	@warning_ignore("integer_division")
	var points: int = (4 * _map.radius) / _cold_span() + 2
	# Half of the shift is one draw for the whole north or south, so maps differ in how
	# much cold they have at all; the other half moves the edge up and down along the map.
	@warning_ignore("integer_division")
	var half_shift: int = _settings.cold_shift_percent / 2
	for half: int in 2:
		var whole: int = rng.range_int(-half_shift, half_shift)
		for point: int in points:
			_cold_shifts[half].append(whole + rng.range_int(-half_shift, half_shift))


## Width of the stretch between two drawn points, in half tiles from west to east.
func _cold_span() -> int:
	return 2 * maxi(1, _settings.cold_shift_span)


## By how many latitude percent the cold reaches further towards the equator at `hex`
## (negative: less far). Changes evenly between the drawn points; whole numbers only.
func _cold_shift(hex: Vector2i) -> int:
	var shifts: Array = _cold_shifts[0 if hex.y < 0 else 1]
	if shifts.is_empty():
		return 0
	# Position from west to east in half tiles, starting at 0 at the western corner.
	var x: int = 2 * hex.x + hex.y + 2 * _map.radius
	@warning_ignore("integer_division")
	var point: int = x / _cold_span()
	var into: int = x % _cold_span()
	var from: int = shifts[point]
	var to: int = shifts[point + 1]
	@warning_ignore("integer_division")
	return from + (to - from) * into / _cold_span()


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
