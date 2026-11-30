class_name MapGenerator
extends RefCounted
## Builds an earth-like HexMap from a seed (ADR 0005, ADR 0025): land shaped by the map type
## (continents, all land, or a ring around an inner sea), mountain chains, lakes, climate zones
## by latitude, forests and rivers.
##
## Integer arithmetic only. Floating-point noise or sin/sqrt can differ in the last bit between
## Android and desktop, and then one seed would give two maps. All randomness comes from the
## "map" stream of the match's GameRng, so the map does not depend on any other system.

const NO_PLATE: int = -1
const WATER_LEVEL: int = -1

var _map: HexMap
var _rng: GameRng
var _settings: MapGenSettings
var _type: MapType
var _catalog: TerrainCatalog
## Per tile index: plate id, land flag, relief elevation level (WATER_LEVEL on water),
## distance to the nearest water tile (0 on water).
var _plate: PackedInt32Array = []
var _land: PackedByteArray = []
var _level: PackedInt32Array = []
var _coast_distance: PackedInt32Array = []
## The outermost ring that may hold land; everything beyond is open sea.
var _last_land_ring: int = 0
## The six neighbours of every tile in direction order, -1 off the map (tile i at 6 i .. 6 i + 5),
## and how far every tile lies from the centre. Worked out once: maps reach 128,000 tiles
## (ADR 0025), and looking neighbours up through hexes took most of the generation time.
var _nb: PackedInt32Array = []
var _ring: PackedInt32Array = []
## The hex each plate grew from.
var _plate_seed: Array[Vector2i] = []
## Continent of every plate, -1 for ocean floor (map type with continents only).
var _continent_of_plate: PackedInt32Array = []
## Radius of the sea in the middle and how far its shore swings (map type with an inner sea).
var _inner_sea_radius: int = 0
var _inner_sea_swing: int = 0
## Tiles a strait was cut through (map type with an inner sea), and where around the sea the
## rivers to the open sea start, in thousandths of the way around.
var _strait: PackedByteArray = []
var _river_starts: Array[int] = []
## Relief ids by elevation level, from the catalog.
var _relief_by_level: Dictionary[int, StringName] = {}


## `map_type` null means the settings' default map type.
static func generate(
	rng: GameRng, radius: int, catalog: TerrainCatalog, settings: MapGenSettings, map_type: MapType = null
) -> HexMap:
	var generator: MapGenerator = MapGenerator.new()
	var shape: MapType = map_type if map_type != null else settings.map_type(&"")
	generator._setup(rng.derive("map"), radius, catalog, settings, shape)
	generator._run()
	return generator._map


func _setup(
	rng: GameRng, radius: int, catalog: TerrainCatalog, settings: MapGenSettings, map_type: MapType
) -> void:
	_rng = rng
	_catalog = catalog
	_settings = settings
	_type = map_type
	_map = HexMap.create(radius, catalog)
	var count: int = _map.tile_count()
	_plate.resize(count)
	_plate.fill(NO_PLATE)
	_land.resize(count)
	_level.resize(count)
	_level.fill(WATER_LEVEL)
	_coast_distance.resize(count)
	_last_land_ring = radius - ocean_border_rings(radius, settings)
	_strait.resize(count)
	_nb.resize(count * HexMath.DIRECTION_COUNT)
	_ring.resize(count)
	for i: int in count:
		var hex: Vector2i = _map.hex_at(i)
		_ring[i] = HexMath.distance(HexMap.ORIGIN, hex)
		for k: int in HexMath.DIRECTION_COUNT:
			_nb[i * HexMath.DIRECTION_COUNT + k] = _map.index_of(HexMath.neighbor(hex, k))
	for relief: TerrainRelief in catalog.reliefs:
		_relief_by_level[relief.elevation_level] = relief.id


## How many outer rings of a map of this (whole) radius are open sea.
static func ocean_border_rings(radius: int, settings: MapGenSettings) -> int:
	return radius - settings.land_radius_of(radius)


## How many land rings inside the ocean border fray out towards the sea. None on maps too
## small to spare them.
static func coast_fade_rings(radius: int, settings: MapGenSettings) -> int:
	var rings: int = settings.coast_fade_percents.size()
	var inner: int = radius - ocean_border_rings(radius, settings) - rings
	return rings if inner >= settings.coast_fade_min_inner_radius else 0


## Cities stand within this distance of the map's centre: inside the frayed land edge.
static func settled_radius(radius: int, settings: MapGenSettings) -> int:
	return radius - ocean_border_rings(radius, settings) - coast_fade_rings(radius, settings)


## Radius of the inner sea and how far its shore may swing in or out, for a map type with an
## inner sea (zero otherwise). The ring of land around it never gets wider than on a map of
## the type's reference radius: bigger maps get a bigger sea instead (ADR 0025, Philipp
## 2026-11-30).
static func inner_sea_layout(radius: int, settings: MapGenSettings, map_type: MapType) -> Vector2i:
	if map_type == null or map_type.land_shape != MapType.LandShape.RING:
		return Vector2i.ZERO
	var land: int = radius - ocean_border_rings(radius, settings)
	var percent: int = map_type.inner_sea_percent_of_radius
	@warning_ignore("integer_division")
	var sea: int = land * percent / 100
	@warning_ignore("integer_division")
	var swing: int = sea * map_type.inner_sea_wobble_percent / 100
	var reference: int = map_type.ring_max_width_at_land_radius
	if reference > 0:
		@warning_ignore("integer_division")
		var reference_sea: int = reference * percent / 100
		var widest: int = reference - reference_sea
		sea = maxi(sea, land - widest)
		# A narrow ring cannot take a shore that swings far; it would break apart.
		@warning_ignore("integer_division")
		swing = mini(swing, maxi(reference_sea * map_type.inner_sea_wobble_percent / 100, widest / 3))
	return Vector2i(sea, swing)


## Players start only this far from the centre or further: on the ring, not on islands in
## the inner sea. 0 for map types without an inner sea.
static func start_min_distance(radius: int, settings: MapGenSettings, map_type: MapType) -> int:
	var layout: Vector2i = inner_sea_layout(radius, settings, map_type)
	return 0 if layout == Vector2i.ZERO else layout.x + layout.y + 1


## How far `hex` lies from the equator towards a pole, in percent: 0 at the equator, 100 in
## the last land row (ADR 0025). Measured on the land, not on the open sea around it. Small
## maps have no polar zones: their scale ends just short of the first polar band.
static func latitude_percent(hex: Vector2i, radius: int, settings: MapGenSettings) -> int:
	var land_radius: int = maxi(settings.land_radius_of(radius), 1)
	@warning_ignore("integer_division")
	var latitude: int = mini(absi(hex.y) * 100 / land_radius, 100)
	if land_radius < settings.polar_min_land_radius:
		@warning_ignore("integer_division")
		latitude = latitude * (settings.polar_latitude_percent() - 1) / 100
	return latitude


func _run() -> void:
	var plate_count: int = _grow_plates()
	match _type.land_shape:
		MapType.LandShape.CONTINENTS:
			_raise_continents(plate_count)
		MapType.LandShape.ALL_LAND:
			_raise_all_land()
		MapType.LandShape.RING:
			_raise_ring()
	# Roughen first: it would otherwise fill the frayed edge in again.
	_roughen_coastline()
	_fray_land_edge()
	if _type.land_shape == MapType.LandShape.CONTINENTS:
		_keep_continents_apart()
	if _type.land_shape == MapType.LandShape.RING:
		_raise_large_islands()
		_plan_connections()
	_scatter_islands()
	if not _type.has_lakes:
		_fill_enclosed_water()
	_build_mountains()
	if _type.has_lakes:
		_place_lakes()
	_compute_coast_distance()
	_write_relief()
	# Rivers before the climate: their banks are moist.
	var rivers: RiverTracer = RiverTracer.new(_map, _rng, _level, _coast_distance, _settings)
	rivers.trace_all(_land_count(), _type.rivers_per_100_land_tiles)
	if _type.land_shape == MapType.LandShape.RING:
		_connect_by_rivers(rivers)
	_write_climate(rivers.river_banks())
	_write_forest()


# --- Plates and land ---------------------------------------------------------------------

## Random flood fill from scattered seeds; gives irregular, blob-shaped plates.
func _grow_plates() -> int:
	var count: int = _map.tile_count()
	@warning_ignore("integer_division")
	var plate_count: int = clampi(count / maxi(1, _tiles_per_plate()), mini(2, count), count)
	var order: Array = range(count)
	_rng.shuffle(order)
	var frontier: Array[int] = []
	_plate_seed.clear()
	for plate_id: int in plate_count:
		var seed_index: int = order[plate_id]
		_plate[seed_index] = plate_id
		_plate_seed.append(_map.hex_at(seed_index))
		frontier.append(seed_index)
	while not frontier.is_empty():
		var slot: int = _rng.pick_index(frontier.size())
		var free: Array[int] = []
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[frontier[slot] * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and _plate[n] == NO_PLATE:
				free.append(n)
		if free.is_empty():
			frontier[slot] = frontier.back()
			frontier.pop_back()
			continue
		var grown: int = free[_rng.pick_index(free.size())]
		_plate[grown] = _plate[frontier[slot]]
		frontier.append(grown)
	return plate_count


## Grows a few continents out of whole plates (ADR 0025). Every continent starts on its own
## plate, the seeds spread far apart, and then they take neighbouring plates one at a time
## until the land target is reached. A plate that touches two continents stays ocean floor,
## so continents never grow into each other.
func _raise_continents(plate_count: int) -> void:
	var plate_sizes: PackedInt32Array = []
	plate_sizes.resize(plate_count)
	var inner_count: int = 0
	for i: int in _map.tile_count():
		if not _in_ocean_border(i):
			plate_sizes[_plate[i]] += 1
			inner_count += 1
	@warning_ignore("integer_division")
	var target: int = inner_count * _type.land_percent / 100
	var per_continent: int = maxi(_type.land_tiles_per_continent, 1)
	@warning_ignore("integer_division")
	var wanted: int = clampi((target + per_continent / 2) / per_continent, _type.continents_min, _type.continents_max)
	var touching: Array[Dictionary] = _plate_neighbours(plate_count)
	_continent_of_plate.resize(plate_count)
	_continent_of_plate.fill(-1)
	var land_so_far: int = 0
	var seeds: Array[int] = _continent_seeds(plate_sizes, wanted)
	var continent_sizes: PackedInt32Array = []
	continent_sizes.resize(seeds.size())
	# Free plates next to a continent: only they can be taken, so only they are looked at.
	var frontier: Dictionary[int, bool] = {}
	for continent: int in seeds.size():
		_continent_of_plate[seeds[continent]] = continent
		continent_sizes[continent] = plate_sizes[seeds[continent]]
		land_so_far += plate_sizes[seeds[continent]]
		_add_free_neighbours(seeds[continent], touching, plate_sizes, frontier)
	while land_so_far < target:
		# The free plates each continent may take. The smallest continent that can still grow
		# takes one of them, so no continent gets boxed in by a neighbour that grew first.
		var options: Dictionary[int, Array] = {}
		var candidates: Array = frontier.keys()
		candidates.sort()
		for plate: int in candidates:
			if _continent_of_plate[plate] < 0:
				var continent: int = _sole_neighbouring_continent(touching[plate])
				if continent >= 0:
					if not options.has(continent):
						options[continent] = []
					options[continent].append(plate)
		if options.is_empty():
			break
		var chosen: int = -1
		for continent: int in options:
			if chosen < 0 or continent_sizes[continent] < continent_sizes[chosen]:
				chosen = continent
		var plates: Array = options[chosen]
		plates.sort()
		var taken: int = plates[_rng.pick_index(plates.size())]
		_continent_of_plate[taken] = chosen
		continent_sizes[chosen] += plate_sizes[taken]
		land_so_far += plate_sizes[taken]
		frontier.erase(taken)
		_add_free_neighbours(taken, touching, plate_sizes, frontier)
	for i: int in _map.tile_count():
		_land[i] = 1 if _continent_of_plate[_plate[i]] >= 0 and not _in_ocean_border(i) else 0


func _tiles_per_plate() -> int:
	return _type.tiles_per_plate if _type.tiles_per_plate > 0 else _settings.tiles_per_plate


func _add_free_neighbours(
	plate: int, touching: Array[Dictionary], plate_sizes: PackedInt32Array, frontier: Dictionary[int, bool]
) -> void:
	for other: int in touching[plate]:
		if _continent_of_plate[other] < 0 and plate_sizes[other] > 0:
			frontier[other] = true


## For every plate, the set of plates it touches.
func _plate_neighbours(plate_count: int) -> Array[Dictionary]:
	var touching: Array[Dictionary] = []
	for _plate_id: int in plate_count:
		touching.append({})
	for i: int in _map.tile_count():
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[i * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and _plate[n] != _plate[i]:
				touching[_plate[i]][_plate[n]] = true
	return touching


## The plates continents start on: big enough plates inside the land, each as far as possible
## from the seeds chosen before.
func _continent_seeds(plate_sizes: PackedInt32Array, wanted: int) -> Array[int]:
	var candidates: Array = []
	@warning_ignore("integer_division")
	var big_enough: int = maxi(_tiles_per_plate() / 2, 1)
	for plate: int in plate_sizes.size():
		if plate_sizes[plate] >= big_enough and HexMath.distance(HexMap.ORIGIN, _plate_seed[plate]) <= _last_land_ring:
			candidates.append(plate)
	_rng.shuffle(candidates)
	var seeds: Array[int] = []
	while seeds.size() < mini(wanted, candidates.size()):
		var best: int = -1
		var best_distance: int = -1
		for plate: int in candidates:
			if seeds.has(plate):
				continue
			var nearest: int = 2147483647
			for other: int in seeds:
				nearest = mini(nearest, HexMath.distance(_plate_seed[plate], _plate_seed[other]))
			if nearest > best_distance:
				best_distance = nearest
				best = plate
		seeds.append(best)
	return seeds


## The continent all continental neighbours of a plate belong to, or -1 if it has none or
## touches two continents.
func _sole_neighbouring_continent(neighbours: Dictionary) -> int:
	var found: int = -1
	for other: int in neighbours:
		var continent: int = _continent_of_plate[other]
		if continent < 0:
			continue
		if found >= 0 and found != continent:
			return -1
		found = continent
	return found


## Rough coasts can bring two continents close again. Land of two continents closer than the
## strait width becomes water on both sides, so a narrow strait always stays.
func _keep_continents_apart() -> void:
	var label: PackedInt32Array = _nearest_continent()
	var reach: Array[Vector2i] = HexMath.within(Vector2i.ZERO, maxi(_type.strait_min_width, 1))
	var drowned: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 0:
			continue
		var hex: Vector2i = _map.hex_at(i)
		for offset: Vector2i in reach:
			var n: int = _map.index_of(hex + offset)
			if n >= 0 and _land[n] == 1 and label[n] != label[i]:
				drowned.append(i)
				break
	for i: int in drowned:
		_land[i] = 0


## For every tile the continent whose plates lie nearest; coast tiles that the roughening
## turned into land belong to the continent next to them.
func _nearest_continent() -> PackedInt32Array:
	var label: PackedInt32Array = []
	label.resize(_map.tile_count())
	label.fill(-1)
	var queue: Array[int] = []
	for i: int in _map.tile_count():
		var continent: int = _continent_of_plate[_plate[i]]
		if continent >= 0:
			label[i] = continent
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and label[n] < 0:
				label[n] = label[current]
				queue.append(n)
	return label


## Land on every tile inside the open sea around the map.
func _raise_all_land() -> void:
	for i: int in _map.tile_count():
		_land[i] = 0 if _in_ocean_border(i) else 1


## How many points around the inner sea set the swing of its shore.
const SHORE_SAMPLES: int = 24

## A sea in the middle and a ring of land around it. The shore swings in and out by a smooth
## random amount around the circle, so the sea is no regular hexagon.
func _raise_ring() -> void:
	var layout: Vector2i = inner_sea_layout(_map.radius, _settings, _type)
	_inner_sea_radius = layout.x
	_inner_sea_swing = layout.y
	var swing: Array[int] = _smooth_loop(SHORE_SAMPLES, _inner_sea_swing)
	for i: int in _map.tile_count():
		_land[i] = 0
	for k: int in range(1, _last_land_ring + 1):
		var ring: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, k)
		var length: int = ring.size()
		for p: int in length:
			# Where along the circle this tile lies, between two samples of the shore.
			var sample: int = p * SHORE_SAMPLES / length
			var between: int = p * SHORE_SAMPLES % length
			@warning_ignore("integer_division")
			var shore: int = _inner_sea_radius + (
				swing[sample] * (length - between) + swing[(sample + 1) % SHORE_SAMPLES] * between
			) / length
			_land[_map.index_of(ring[p])] = 1 if k > shore else 0


## The sea a big map gains because its ring stays narrow is partly filled with large islands.
## A map no bigger than the reference radius gets none.
func _raise_large_islands() -> void:
	@warning_ignore("integer_division")
	var uncapped: int = _last_land_ring * _type.inner_sea_percent_of_radius / 100
	@warning_ignore("integer_division")
	var budget: int = (_hex_area(_inner_sea_radius) - _hex_area(uncapped)) * _type.large_island_percent / 100
	if budget < _type.large_island_min_tiles:
		return
	# Islands keep clear of the ring, and of each other.
	var inside: int = _inner_sea_radius - _inner_sea_swing - 3
	var largest: int = maxi(_type.large_island_min_tiles, _inner_sea_radius * _type.large_island_tiles_per_sea_radius)
	var blocked: PackedByteArray = []
	blocked.resize(_map.tile_count())
	var keep_off: Array[Vector2i] = HexMath.within(Vector2i.ZERO, 2)
	var seeds: Array[int] = []
	for i: int in _map.tile_count():
		if _ring[i] <= inside and _land[i] == 0:
			seeds.append(i)
	_rng.shuffle(seeds)
	for seed_tile: int in seeds:
		if budget < _type.large_island_min_tiles:
			break
		if blocked[seed_tile] == 1:
			continue
		var size: int = mini(_rng.range_int(_type.large_island_min_tiles, largest), budget)
		var island: Array[int] = [seed_tile]
		var on_island: Dictionary[int, bool] = {seed_tile: true}
		for _attempt: int in size * 8:
			if island.size() >= size:
				break
			var from: int = island[_rng.pick_index(island.size())]
			var n: int = _nb[from * HexMath.DIRECTION_COUNT + _rng.pick_index(HexMath.DIRECTION_COUNT)]
			if n >= 0 and not on_island.has(n) and blocked[n] == 0 and _ring[n] <= inside:
				island.append(n)
				on_island[n] = true
		for tile: int in island:
			_land[tile] = 1
			for offset: Vector2i in keep_off:
				var near: int = _map.index_of(_map.hex_at(tile) + offset)
				if near >= 0:
					blocked[near] = 1
		budget -= island.size()


func _hex_area(radius: int) -> int:
	return 3 * radius * (radius + 1) + 1 if radius >= 0 else 0


## Straits and rivers from the inner sea through the ring to the open sea (Philipp,
## 2026-11-30), spread evenly around the sea. Straits are cut now; rivers are laid once the
## relief is known (_connect_by_rivers).
func _plan_connections() -> void:
	var straits: int = _connection_count(_type.straits_land_radius_each)
	var rivers: int = _connection_count(_type.connecting_rivers_land_radius_each)
	var total: int = straits + rivers
	if total == 0:
		return
	var offset: int = _rng.range_int(0, 999)
	for j: int in total:
		@warning_ignore("integer_division")
		var around: int = (offset + j * 1000 / total) % 1000
		@warning_ignore("integer_division")
		var is_strait: bool = j * straits / total != (j + 1) * straits / total
		if is_strait:
			_cut_strait(around)
		else:
			_river_starts.append(around)


func _connection_count(land_radius_each: int) -> int:
	if land_radius_each <= 0:
		return 0
	@warning_ignore("integer_division")
	return clampi(_last_land_ring / land_radius_each, 1, maxi(_type.connections_max, 1))


## The tile on ring `k` around the centre at `around` thousandths of the way round.
func _ring_tile(k: int, around: int) -> int:
	var ring: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, k)
	@warning_ignore("integer_division")
	return _map.index_of(ring[posmod(around * ring.size() / 1000, ring.size())])


## A strait from inside the inner sea outwards to the open sea, one or two tiles wide and
## wandering a little to the side.
func _cut_strait(around: int) -> void:
	var previous: int = -1
	var drift: int = 0
	for k: int in range(maxi(_inner_sea_radius - _inner_sea_swing - 1, 1), _last_land_ring + 1):
		if _rng.chance(1, 3):
			drift = clampi(drift + (1 if _rng.chance(1, 2) else -1), -2, 2)
		@warning_ignore("integer_division")
		var tile: int = _ring_tile(k, around + drift * 1000 / (HexMath.DIRECTION_COUNT * k))
		if previous >= 0:
			_drown_way(previous, tile)
		_drown(tile)
		if _rng.chance(30, 100):
			var side: int = _nb[tile * HexMath.DIRECTION_COUNT + _rng.pick_index(HexMath.DIRECTION_COUNT)]
			if side >= 0 and _ring[side] == _ring[tile]:
				_drown(side)
		previous = tile


## Drowns the tiles of a short way from `from` to `to`, so the strait has no gap.
func _drown_way(from: int, to: int) -> void:
	var current: int = from
	var target: Vector2i = _map.hex_at(to)
	while HexMath.distance(_map.hex_at(current), target) > 1:
		var best: int = -1
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and (best < 0 or HexMath.distance(_map.hex_at(n), target) < HexMath.distance(_map.hex_at(best), target)):
				best = n
		current = best
		_drown(current)


func _drown(tile: int) -> void:
	if _ring[tile] <= _last_land_ring:
		_land[tile] = 0
		_level[tile] = WATER_LEVEL
		_strait[tile] = 1


## Lays the rivers planned in _plan_connections: each leaves the inner sea where the ring
## begins in its direction and finds its way to the open sea.
func _connect_by_rivers(rivers: RiverTracer) -> void:
	if _river_starts.is_empty():
		return
	var open_sea: PackedByteArray = _open_sea_tiles()
	var widest: int = _last_land_ring - _inner_sea_radius + _inner_sea_swing + 2
	for around: int in _river_starts:
		# Where the ring begins in that direction, or a little to the side if the shore there
		# does not face the inner sea.
		for shift: int in [0, 15, -15, 30, -30, 45, -45]:
			if _river_from(rivers, posmod(around + shift, 1000), open_sea, widest * 8):
				break


func _river_from(rivers: RiverTracer, around: int, open_sea: PackedByteArray, max_cost: int) -> bool:
	for k: int in range(maxi(_inner_sea_radius - _inner_sea_swing, 1), _last_land_ring + 1):
		var tile: int = _ring_tile(k, around)
		if _land[tile] == 0:
			continue
		for d: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[tile * HexMath.DIRECTION_COUNT + d]
			if n >= 0 and _land[n] == 0 and _ring[n] < _ring[tile] and open_sea[n] == 0 and _strait[n] == 0:
				return rivers.connect_waters(tile, n, open_sea, max_cost)
		return false
	return false


## Water connected to the open sea around the map without passing a strait: the outer sea
## and its bays, but neither the inner sea nor lakes.
func _open_sea_tiles() -> PackedByteArray:
	var reached: PackedByteArray = []
	reached.resize(_map.tile_count())
	var queue: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 0 and _in_ocean_border(i):
			reached[i] = 1
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and _land[n] == 0 and _strait[n] == 0 and reached[n] == 0:
				reached[n] = 1
				queue.append(n)
	return reached


## `count` random values between -amplitude and amplitude around a closed loop, smoothed so
## neighbouring values differ little.
func _smooth_loop(count: int, amplitude: int) -> Array[int]:
	var values: Array[int] = []
	for _k: int in count:
		values.append(_rng.range_int(-amplitude, amplitude))
	for _pass: int in 2:
		var smoothed: Array[int] = []
		for k: int in count:
			@warning_ignore("integer_division")
			smoothed.append((values[(k + count - 1) % count] + 2 * values[k] + values[(k + 1) % count]) / 4)
		values = smoothed
	return values


## A few small islands in open water, away from all other land. On a map with an inner sea
## they lie in that sea.
func _scatter_islands() -> void:
	@warning_ignore("integer_division")
	var wanted: int = _land_count() * _type.islands_per_1000_land_tiles / 1000
	if wanted <= 0:
		return
	var away: int = _type.island_min_water_distance
	var water_distance: PackedInt32Array = _distance_to_land()
	var spots: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 1 or _in_ocean_border(i) or water_distance[i] <= away:
			continue
		if _type.land_shape == MapType.LandShape.RING and HexMath.distance(HexMap.ORIGIN, _map.hex_at(i)) >= _inner_sea_radius:
			continue
		spots.append(i)
	_rng.shuffle(spots)
	var islands: Array[Vector2i] = []
	for spot: int in spots:
		if wanted <= 0:
			break
		if _is_near_any(_map.hex_at(spot), islands, away):
			continue
		var tiles: Array[int] = [spot]
		var size: int = _rng.range_int(1, maxi(_type.island_max_tiles, 1))
		while tiles.size() < size:
			var grow: Array[int] = _neighbor_indices_where(tiles[_rng.pick_index(tiles.size())], func(n: int) -> bool:
				return not tiles.has(n) and water_distance[n] > away and not _in_ocean_border(n) and not _is_near_any(_map.hex_at(n), islands, away))
			if grow.is_empty():
				break
			tiles.append(grow[_rng.pick_index(grow.size())])
		for tile: int in tiles:
			_land[tile] = 1
			islands.append(_map.hex_at(tile))
		wanted -= 1


func _is_near_any(hex: Vector2i, others: Array[Vector2i], away: int) -> bool:
	for other: Vector2i in others:
		if HexMath.distance(hex, other) <= away:
			return true
	return false


## Breadth-first distance from every tile to the nearest land tile (0 on land).
func _distance_to_land() -> PackedInt32Array:
	var distance: PackedInt32Array = []
	distance.resize(_map.tile_count())
	distance.fill(-1)
	var queue: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 1:
			distance[i] = 0
			queue.append(i)
	if queue.is_empty():
		distance.fill(2147483647)
		return distance
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and distance[n] < 0:
				distance[n] = distance[current] + 1
				queue.append(n)
	return distance


## Water that is not connected to the open sea around the map becomes land: a map without
## lakes has no water inland.
func _fill_enclosed_water() -> void:
	var reached: PackedByteArray = []
	reached.resize(_map.tile_count())
	var queue: Array[int] = []
	for i: int in _map.tile_count():
		if _land[i] == 0 and _in_ocean_border(i):
			reached[i] = 1
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and _land[n] == 0 and reached[n] == 0:
				reached[n] = 1
				queue.append(n)
	for i: int in _map.tile_count():
		if _land[i] == 0 and reached[i] == 0:
			_land[i] = 1


## Flips some tiles on the land/water border so coasts get bays and peninsulas.
func _roughen_coastline() -> void:
	for _pass: int in _settings.coastline_passes:
		var next: PackedByteArray = _land.duplicate()
		for i: int in _map.tile_count():
			if _in_ocean_border(i):
				continue
			if _has_neighbor_with_land(i, 1 - _land[i]) and _rng.chance(_settings.coastline_flip_percent, 100):
				next[i] = 1 - _land[i]
		_land = next


## Thins out the land in the rings next to the ocean border, more the further out, so a
## continent that reaches the edge ends in bays, tongues and islets instead of a straight
## line along the map's hexagon.
func _fray_land_edge() -> void:
	var rings: int = coast_fade_rings(_map.radius, _settings)
	for i: int in _map.tile_count():
		var depth: int = _last_land_ring - _ring[i]
		if depth < 0 or depth >= rings or _land[i] == 0:
			continue
		if not _rng.chance(_settings.coast_fade_percents[depth], 100):
			_land[i] = 0


func _in_ocean_border(index: int) -> bool:
	return _ring[index] > _last_land_ring


# --- Mountains ---------------------------------------------------------------------------

## How often a chain is started anew before the map goes without it.
const CHAIN_ATTEMPTS: int = 40

## Mountains stand only in a few mountain chains. A chain is a line drawn across the land:
## it may be long and stays narrow. A high chain is a one-tile ridge of high mountains whose
## slopes make it three tiles of mountains wide; the other chains are two tiles of mountains
## side by side. Every few tiles a pass of hills crosses the chain. Chains keep apart from
## each other. Hill country rises along some plate boundaries and in scattered spots.
## Afterwards every land tile is raised to at most one step below its highest neighbour, so
## a ridge falls off in steps down to flat land.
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
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[i * HexMath.DIRECTION_COUNT + k]
			if n < 0 or _plate[n] == _plate[i] or not (_plate[i] < _plate[n] or _land[n] == 0):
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
	# Tiles closer to a drawn chain than the separation; a new chain keeps off them.
	var taken: PackedByteArray = []
	taken.resize(_map.tile_count())
	var near: Array[Vector2i] = HexMath.within(Vector2i.ZERO, _settings.mountain_chain_separation - 1)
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
		for tile: Vector2i in _raise_chain(path, heading, is_high):
			for offset: Vector2i in near:
				var index: int = _map.index_of(tile + offset)
				if index >= 0:
					taken[index] = 1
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
func _trace_chain(start: Vector2i, heading: int, taken: PackedByteArray) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if taken[_map.index_of(start)] == 1:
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
		if index < 0 or _land[index] == 0 or _in_ocean_border(index) or taken[index] == 1:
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


## Raises the tiles of a chain and returns every tile it stands on. A high chain is its
## line as a ridge of high mountains; the slopes around it are mountains. A plain chain is
## its line and the tiles on one side of it as mountains. At a pass the chain is hills.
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
		var level: int = 1 if is_pass else 3 if is_high else 2
		# Next to a pass a high ridge is only mountains, or its slope would close the pass.
		var beside_pass: bool = until_pass == 0 or (k > 0 and _level[_map.index_of(path[k - 1])] == 1)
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


## Sets a chain tile's level. A pass lowers hill country too; mountains never lower it.
func _raise_to(hex: Vector2i, level: int) -> void:
	var index: int = _map.index_of(hex)
	_level[index] = level if level == 1 else maxi(_level[index], level)


func _spread_slopes() -> void:
	var changed: bool = true
	while changed:
		changed = false
		for i: int in _map.tile_count():
			if _land[i] == 0:
				continue
			for k: int in HexMath.DIRECTION_COUNT:
				var n: int = _nb[i * HexMath.DIRECTION_COUNT + k]
				if n >= 0 and _land[n] == 1 and _level[n] - 1 > _level[i]:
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
		var lake: Array[int] = [candidates[k]]
		var size: int = _rng.range_int(1, maxi(_settings.lake_max_tiles, 1))
		while lake.size() < size:
			var grow: Array[int] = _neighbor_indices_where(lake[_rng.pick_index(lake.size())], func(n: int) -> bool:
				return _land[n] == 1 and _level[n] == 0 and not lake.has(n) and _coast_distance[n] >= _settings.lake_min_coast_distance - 1)
			if grow.is_empty():
				break
			lake.append(grow[_rng.pick_index(grow.size())])
		for tile: int in lake:
			_land[tile] = 0
			_level[tile] = WATER_LEVEL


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
		for k: int in HexMath.DIRECTION_COUNT:
			var n: int = _nb[current * HexMath.DIRECTION_COUNT + k]
			if n >= 0 and _coast_distance[n] == -1:
				_coast_distance[n] = _coast_distance[current] + 1
				queue.append(n)


func _write_relief() -> void:
	for i: int in _map.tile_count():
		_map.set_relief(_map.hex_at(i), _relief_by_level[maxi(_level[i], 0)])


func _write_climate(river_banks: PackedByteArray) -> void:
	var wobble: Array[PackedInt32Array] = [_band_wobble(), _band_wobble()]
	var patches: PackedInt32Array = _patch_noise(_settings.band_patch_tiles, _settings.band_patch_percent)
	var moisture: PackedInt32Array = _patch_noise(_settings.band_patch_tiles, 1000)
	var moist_from: int = _moist_threshold(moisture)
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		if _land[i] == 0:
			# Coastal water and lakes (always surrounded by land) are shallow, open sea is deep.
			var near_land: bool = _has_neighbor_with_land(i, 1)
			_map.set_climate(hex, _settings.shallow_water_id if near_land else _settings.deep_water_id)
		else:
			var swing: int = wobble[0 if hex.y < 0 else 1][hex.x + _map.radius] + patches[i]
			var moist: bool = river_banks[i] == 1 or moisture[i] >= moist_from
			var zone: TerrainZone = _catalog.zones[_catalog.zone_index(_land_zone(i, hex, swing, moist))]
			_map.set_climate(hex, zone.climate_id)
			_map.set_zone(hex, zone.id)


## The zone of a land tile (ADR 0025): the band of its latitude, moved by the wavy band
## borders and patches (`swing`) and a little jitter, and in it the wet zone near water, on
## moist land (`moist`: river banks and moist patches) or the dry one. Now and then a dry
## tile takes the wet zone, so the zones have ragged edges.
func _land_zone(index: int, hex: Vector2i, swing: int, moist: bool) -> StringName:
	var jitter: int = _settings.band_jitter_percent
	var latitude: int = clampi(latitude_percent(hex, _map.radius, _settings) + swing + _rng.range_int(-jitter, jitter), 0, 100)
	if _settings.land_radius_of(_map.radius) < _settings.polar_min_land_radius:
		latitude = mini(latitude, _settings.polar_latitude_percent() - 1)
	var band: ClimateBand = _band_at(latitude)
	var wet: bool = moist or _coast_distance[index] <= band.wet_max_coast_distance
	if not wet and _rng.chance(_settings.climate_noise_percent, 100):
		wet = true
	return band.wet_zone_id if wet else band.dry_zone_id


## A smooth random value between -amplitude and amplitude for every tile, changing over
## about `cell` tiles: random values on a coarse grid, blended between the grid points.
## Integer arithmetic, so every platform draws the same map.
func _patch_noise(cell: int, amplitude: int) -> PackedInt32Array:
	var result: PackedInt32Array = []
	result.resize(_map.tile_count())
	if cell <= 0 or amplitude <= 0:
		return result
	@warning_ignore("integer_division")
	var size: int = 2 * _map.radius / cell + 2
	var grid: PackedInt32Array = []
	grid.resize(size * size)
	for g: int in grid.size():
		grid[g] = _rng.range_int(-amplitude, amplitude)
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		var x: int = hex.x + _map.radius
		var y: int = hex.y + _map.radius
		@warning_ignore("integer_division")
		var gx: int = x / cell
		@warning_ignore("integer_division")
		var gy: int = y / cell
		var fx: int = x % cell
		var fy: int = y % cell
		var top: int = grid[gy * size + gx] * (cell - fx) + grid[gy * size + gx + 1] * fx
		var bottom: int = grid[(gy + 1) * size + gx] * (cell - fx) + grid[(gy + 1) * size + gx + 1] * fx
		@warning_ignore("integer_division")
		result[i] = (top * (cell - fy) + bottom * fy) / (cell * cell)
	return result


## The moisture value from which on land counts as moist: the settings' share of the land.
func _moist_threshold(moisture: PackedInt32Array) -> int:
	if _settings.moist_patch_percent <= 0:
		return 2147483647
	var values: PackedInt32Array = []
	for i: int in _map.tile_count():
		if _land[i] == 1:
			values.append(moisture[i])
	if values.is_empty():
		return 2147483647
	values.sort()
	@warning_ignore("integer_division")
	return values[clampi(values.size() * (100 - _settings.moist_patch_percent) / 100, 0, values.size() - 1)]


func _band_at(latitude: int) -> ClimateBand:
	for band: ClimateBand in _settings.climate_bands:
		if latitude < band.to_latitude_percent:
			return band
	return _settings.climate_bands.back()


## How far the band borders swing north or south, for every column of the map (q + radius):
## a smooth random line, so borders run in waves instead of straight across.
func _band_wobble() -> PackedInt32Array:
	var columns: int = 2 * _map.radius + 1
	@warning_ignore("integer_division")
	var samples: int = maxi(columns / maxi(_settings.band_wobble_columns, 1) + 2, 3)
	# Smoothing flattens the values, so they start out twice as far apart.
	var points: Array[int] = _smooth_loop(samples, 2 * _settings.band_wobble_percent)
	var result: PackedInt32Array = []
	for column: int in columns:
		var position: int = column * (samples - 1)
		@warning_ignore("integer_division")
		var sample: int = position / columns
		var between: int = position % columns
		@warning_ignore("integer_division")
		result.append((points[sample] * (columns - between) + points[sample + 1] * between) / columns)
	return result


func _write_forest() -> void:
	for i: int in _map.tile_count():
		var hex: Vector2i = _map.hex_at(i)
		if _land[i] == 0 or not _map.get_relief(hex).allows_forest:
			continue
		_map.set_forest(hex, _rng.chance(_map.get_zone(hex).forest_percent, 100))


# --- Helpers ------------------------------------------------------------------------------

func _land_count() -> int:
	return _land.count(1)


## Indices of the on-map neighbours of tile `index` for which `accept(neighbour_index)` holds,
## in direction order.
func _neighbor_indices_where(index: int, accept: Callable) -> Array[int]:
	var result: Array[int] = []
	for k: int in HexMath.DIRECTION_COUNT:
		var n: int = _nb[index * HexMath.DIRECTION_COUNT + k]
		if n >= 0 and accept.call(n):
			result.append(n)
	return result


## True if a neighbour of tile `index` has this land flag (1 land, 0 water).
func _has_neighbor_with_land(index: int, land: int) -> bool:
	for k: int in HexMath.DIRECTION_COUNT:
		var n: int = _nb[index * HexMath.DIRECTION_COUNT + k]
		if n >= 0 and _land[n] == land:
			return true
	return false
