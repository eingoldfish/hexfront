extends GutTest
## The three map types of ADR 0025: continents, dry land and an inland sea.

const SEEDS: Array[int] = [1, 2, 3, 4]
const LAND_RADII: Array[int] = [14, 21, 29]

var _catalog: TerrainCatalog
var _settings: MapGenSettings


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()
	_settings = MapGenSettings.load_default()


func _generate(type_id: StringName, seed_value: int, land_radius: int) -> HexMap:
	return MapGenerator.generate(
		GameRng.new(seed_value), _settings.map_radius(land_radius), _catalog, _settings, _settings.map_type(type_id)
	)


func _is_land(map: HexMap, hex: Vector2i) -> bool:
	return not map.get_climate(hex).is_water


## Connected land areas (water separates them), biggest first.
func _landmasses(map: HexMap) -> Array[Array]:
	var seen: Dictionary[Vector2i, bool] = {}
	var masses: Array[Array] = []
	for start: Vector2i in map.all_hexes():
		if seen.has(start) or not _is_land(map, start):
			continue
		var members: Array[Vector2i] = [start]
		seen[start] = true
		var head: int = 0
		while head < members.size():
			for n: Vector2i in HexMath.neighbors(members[head]):
				if map.contains(n) and not seen.has(n) and _is_land(map, n):
					seen[n] = true
					members.append(n)
			head += 1
		masses.append(members)
	masses.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return masses


## Water tiles that cannot reach the open sea around the map.
func _enclosed_water(map: HexMap) -> int:
	var reached: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, map.radius)
	for hex: Vector2i in queue:
		reached[hex] = true
	var head: int = 0
	while head < queue.size():
		for n: Vector2i in HexMath.neighbors(queue[head]):
			if map.contains(n) and not reached.has(n) and not _is_land(map, n):
				reached[n] = true
				queue.append(n)
		head += 1
	return map.all_hexes().filter(func(h: Vector2i) -> bool: return not _is_land(map, h) and not reached.has(h)).size()


func test_there_are_three_map_types_and_continents_is_the_default() -> void:
	var ids: Array[StringName] = []
	for map_type: MapType in _settings.map_types:
		ids.append(map_type.id)
	assert_eq(ids, [&"continents", &"dry_land", &"inland_sea"] as Array[StringName])
	assert_eq(_settings.map_type(&"").id, &"continents")
	assert_eq(_settings.map_type(&"unknown").id, &"continents")


func test_continents_are_several_landmasses_kept_apart_by_sea() -> void:
	var type: MapType = _settings.map_type(&"continents")
	for land_radius: int in LAND_RADII:
		for seed_value: int in SEEDS:
			var map: HexMap = _generate(&"continents", seed_value, land_radius)
			var big: Array = _landmasses(map).filter(func(mass: Array) -> bool: return mass.size() >= type.land_tiles_per_continent / 3)
			assert_gte(big.size(), type.continents_min, "radius %d seed %d: only %d continents" % [land_radius, seed_value, big.size()])
			# Two continents are never closer than the strait: at least this many water tiles between.
			var owner: Dictionary[Vector2i, int] = {}
			for k: int in big.size():
				for hex: Vector2i in big[k]:
					owner[hex] = k
			for hex: Vector2i in owner:
				for other: Vector2i in HexMath.within(hex, type.strait_min_width):
					if owner.has(other) and owner[other] != owner[hex]:
						fail_test("radius %d seed %d: continents meet at %s and %s" % [land_radius, seed_value, hex, other])
						return


func test_continents_leave_about_half_the_land_area_as_land() -> void:
	for seed_value: int in SEEDS:
		var map: HexMap = _generate(&"continents", seed_value, 21)
		var inner: int = 3 * 21 * 22 + 1
		var land: int = map.all_hexes().filter(func(h: Vector2i) -> bool: return _is_land(map, h)).size()
		assert_between(land * 100 / inner, 30, 60, "seed %d" % seed_value)


func test_continents_have_small_islands() -> void:
	var islands: int = 0
	for seed_value: int in SEEDS:
		var masses: Array[Array] = _landmasses(_generate(&"continents", seed_value, 29))
		islands += masses.filter(func(mass: Array) -> bool: return mass.size() <= _settings.map_type(&"continents").island_max_tiles).size()
	assert_gt(islands, 0)


## No sea inside the dry land; only lakes (Philipp, 2026-11-30: lakes and rivers).
func test_dry_land_has_lakes_but_no_sea_inside() -> void:
	var lakes: int = 0
	for land_radius: int in LAND_RADII:
		for seed_value: int in SEEDS:
			var map: HexMap = _generate(&"dry_land", seed_value, land_radius)
			var bodies: Array[Array] = _enclosed_water_bodies(map)
			lakes += bodies.size()
			for body: Array in bodies:
				assert_lte(body.size(), 3 * _settings.lake_max_tiles, "radius %d seed %d: a sea inland at %s" % [land_radius, seed_value, body[0]])
			# Water deep inland is always a lake, never a bay of the open sea.
			var settled: int = MapGenerator.settled_radius(map.radius, _settings)
			var enclosed: Dictionary[Vector2i, bool] = {}
			for body: Array in bodies:
				for hex: Vector2i in body:
					enclosed[hex] = true
			for hex: Vector2i in HexMath.within(HexMap.ORIGIN, settled - _settings.coastline_passes - 1):
				if not _is_land(map, hex) and not enclosed.has(hex):
					fail_test("radius %d seed %d: open sea inland at %s" % [land_radius, seed_value, hex])
					return
	assert_gt(lakes, LAND_RADII.size() * SEEDS.size(), "dry land has lakes")


## Bodies of water that cannot reach the open sea around the map.
func _enclosed_water_bodies(map: HexMap) -> Array[Array]:
	var reached: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, map.radius)
	for hex: Vector2i in queue:
		reached[hex] = true
	var head: int = 0
	while head < queue.size():
		for n: Vector2i in HexMath.neighbors(queue[head]):
			if map.contains(n) and not reached.has(n) and not _is_land(map, n):
				reached[n] = true
				queue.append(n)
		head += 1
	var bodies: Array[Array] = []
	for start: Vector2i in map.all_hexes():
		if _is_land(map, start) or reached.has(start):
			continue
		var body: Array = [start]
		reached[start] = true
		var at: int = 0
		while at < body.size():
			for n: Vector2i in HexMath.neighbors(body[at]):
				if map.contains(n) and not reached.has(n) and not _is_land(map, n):
					reached[n] = true
					body.append(n)
			at += 1
		bodies.append(body)
	return bodies


func test_dry_land_still_has_rivers() -> void:
	var map: HexMap = _generate(&"dry_land", 2, 21)
	var rivers: int = 0
	for hex: Vector2i in map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var n: Vector2i = HexMath.neighbor(hex, direction)
			if map.contains(n) and map.has_river(hex, n):
				rivers += 1
	assert_gt(rivers, 0)


## Up to the reference radius the inner sea is open water in the middle with one ring of land
## around it (cut once by a strait, so still one piece).
func test_inland_sea_is_water_in_the_middle_and_a_ring_of_land_around_it() -> void:
	var type: MapType = _settings.map_type(&"inland_sea")
	for land_radius: int in [14, 21]:
		for seed_value: int in SEEDS:
			var map: HexMap = _generate(&"inland_sea", seed_value, land_radius)
			assert_false(_is_land(map, HexMap.ORIGIN), "radius %d seed %d: land in the middle" % [land_radius, seed_value])
			var sea: int = land_radius * type.inner_sea_percent_of_radius / 100
			# Well inside the sea's swing: water, apart from the odd island.
			var inner: Array[Vector2i] = HexMath.within(HexMap.ORIGIN, sea / 2)
			var water: int = inner.filter(func(h: Vector2i) -> bool: return not _is_land(map, h)).size()
			assert_gt(water * 100 / inner.size(), 80, "radius %d seed %d: the middle is not sea" % [land_radius, seed_value])
			# The land is one ring: its biggest landmass holds nearly all of it.
			var masses: Array[Array] = _landmasses(map)
			var land: int = 0
			for mass: Array in masses:
				land += mass.size()
			assert_gt(masses[0].size() * 100 / land, 80, "radius %d seed %d: the ring is broken" % [land_radius, seed_value])
			# The ring goes all the way round: land on every side of the sea.
			var ring: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, (sea + land_radius) / 2 + 1)
			for side: int in 6:
				var hex: Vector2i = ring[side * ring.size() / 6 + ring.size() / 12]
				# A lake or a bay may lie on the very tile, but not on all around it.
				var around: Array[Vector2i] = HexMath.within(hex, 1).filter(func(h: Vector2i) -> bool: return _is_land(map, h))
				assert_gt(around.size(), 0, "radius %d seed %d: no land near %s" % [land_radius, seed_value, hex])


func test_inland_sea_has_a_few_islands_but_nobody_starts_there() -> void:
	var islands: int = 0
	for seed_value: int in SEEDS:
		var map: HexMap = _generate(&"inland_sea", seed_value, 29)
		var masses: Array[Array] = _landmasses(map)
		var small: Array = masses.filter(func(mass: Array) -> bool: return mass.size() <= _settings.map_type(&"inland_sea").island_max_tiles)
		islands += small.size()
		var starts: Array[Vector2i] = StartPositions.pick(
			map, 6, GameRng.new(seed_value), _settings, {}, MapGenerator.start_min_distance(map.radius, _settings, _settings.map_type(&"inland_sea"))
		)
		for start: Vector2i in starts:
			for mass: Array in small:
				assert_false(mass.has(start), "seed %d: a start on an island" % seed_value)
	assert_gt(islands, 0)


func test_every_map_type_gives_every_player_a_good_start() -> void:
	for map_type: MapType in _settings.map_types:
		for land_radius: int in LAND_RADII:
			var map: HexMap = _generate(map_type.id, 7, land_radius)
			var players: int = _settings.max_players(land_radius)
			var sizes: Dictionary[Vector2i, int] = StartPositions.landmass_sizes(map)
			for start: Vector2i in StartPositions.pick(map, players, GameRng.new(7), _settings):
				assert_gte(sizes.get(start, 0), _settings.start_min_landmass_tiles, "%s radius %d: start %s" % [map_type.id, land_radius, start])


func test_every_map_type_is_deterministic() -> void:
	for map_type: MapType in _settings.map_types:
		assert_eq(_generate(map_type.id, 5, 14).to_dict(), _generate(map_type.id, 5, 14).to_dict(), String(map_type.id))


func test_the_map_type_is_saved_and_old_saves_have_none() -> void:
	var players: Array[PlayerState] = [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)]
	var state: GameState = GameState.new_game(3, players, _settings.map_radius(14), null, GameMode.CLASSIC, Difficulty.NORMAL, &"dry_land")
	assert_eq(state.map_type_id, &"dry_land")
	var data: Dictionary = state.to_dict()
	assert_true(GameState.is_valid_dict(data))
	assert_eq(GameState.from_dict(data).map_type_id, &"dry_land")
	data.erase("map_type")
	assert_true(GameState.is_valid_dict(data), "a save from before the map types")
	assert_eq(GameState.from_dict(data).map_type_id, &"")
	assert_eq(_settings.map_type(&"").id, &"continents", "and is shown as the default")
	data["map_type"] = "atlantis"
	assert_false(GameState.is_valid_dict(data), "an unknown map type")


# --- Inland sea on big maps, straits and rivers (Philipp, 2026-11-30) ---


## The ring never gets wider than on a map of land radius 21; bigger maps get a bigger sea.
func test_the_ring_is_no_wider_than_at_radius_21() -> void:
	var type: MapType = _settings.map_type(&"inland_sea")
	var at_21: Vector2i = MapGenerator.inner_sea_layout(_settings.map_radius(21), _settings, type)
	var width: int = 21 - at_21.x
	for land_radius: int in [14, 21, 29, 60, 200]:
		var layout: Vector2i = MapGenerator.inner_sea_layout(_settings.map_radius(land_radius), _settings, type)
		assert_lte(land_radius - layout.x, width, "radius %d" % land_radius)
		assert_lte(layout.y, maxi(at_21.y, width / 3), "radius %d: a narrow ring keeps its shore calm" % land_radius)
	assert_eq(MapGenerator.inner_sea_layout(_settings.map_radius(21), _settings, _settings.map_type(&"continents")), Vector2i.ZERO)


## The sea a big map gains holds large islands; nobody starts on them.
func test_big_inland_seas_hold_large_islands_without_starts() -> void:
	var type: MapType = _settings.map_type(&"inland_sea")
	var map: HexMap = _generate(&"inland_sea", 3, 50)
	var layout: Vector2i = MapGenerator.inner_sea_layout(map.radius, _settings, type)
	var large: int = 0
	for mass: Array in _landmasses(map):
		var inside: bool = mass.all(func(h: Vector2i) -> bool: return HexMath.distance(HexMap.ORIGIN, h) < layout.x - layout.y)
		if inside and mass.size() >= type.large_island_min_tiles:
			large += 1
	assert_gt(large, 2, "large islands in the inner sea")
	var min_distance: int = MapGenerator.start_min_distance(map.radius, _settings, type)
	for start: Vector2i in StartPositions.pick(map, _settings.max_players(50), GameRng.new(3), _settings, {}, min_distance):
		assert_gte(HexMath.distance(HexMap.ORIGIN, start), min_distance, "a start on an island at %s" % start)
	var small: HexMap = _generate(&"inland_sea", 3, 21)
	var small_layout: Vector2i = MapGenerator.inner_sea_layout(small.radius, _settings, type)
	for mass: Array in _landmasses(small):
		if mass.all(func(h: Vector2i) -> bool: return HexMath.distance(HexMap.ORIGIN, h) < small_layout.x - small_layout.y):
			assert_lte(mass.size(), _settings.map_type(&"inland_sea").island_max_tiles, "radius 21 keeps only small islands")


## Straits join the inner sea to the open sea: a ship can sail from the middle out.
func test_a_strait_joins_the_inner_sea_to_the_open_sea() -> void:
	var type: MapType = _settings.map_type(&"inland_sea")
	for land_radius: int in [14, 21, 40]:
		for seed_value: int in SEEDS:
			var map: HexMap = _generate(&"inland_sea", seed_value, land_radius)
			var layout: Vector2i = MapGenerator.inner_sea_layout(map.radius, _settings, type)
			var start: Vector2i = Vector2i(-1, -1)
			for hex: Vector2i in HexMath.within(HexMap.ORIGIN, layout.x / 2):
				if not _is_land(map, hex):
					start = hex
					break
			var reached: Dictionary[Vector2i, bool] = {start: true}
			var queue: Array[Vector2i] = [start]
			var head: int = 0
			var out: bool = false
			while head < queue.size() and not out:
				for n: Vector2i in HexMath.neighbors(queue[head]):
					if map.contains(n) and not reached.has(n) and not _is_land(map, n):
						reached[n] = true
						queue.append(n)
						out = out or HexMath.distance(HexMap.ORIGIN, n) == map.radius
				head += 1
			assert_true(out, "radius %d seed %d: the inner sea is closed" % [land_radius, seed_value])


## A river runs from the inner sea across the ring to the open sea.
func test_a_river_joins_the_inner_sea_to_the_open_sea() -> void:
	var type: MapType = _settings.map_type(&"inland_sea")
	var joined: int = 0
	for land_radius: int in [14, 21, 40]:
		for seed_value: int in SEEDS:
			var map: HexMap = _generate(&"inland_sea", seed_value, land_radius)
			var layout: Vector2i = MapGenerator.inner_sea_layout(map.radius, _settings, type)
			if _river_joins(map, layout.x + layout.y, _open_sea(map, layout.x + layout.y + 1)):
				joined += 1
	assert_gte(joined, 8, "almost every map has a river from the inner sea to the open sea")


## Water reached from the edge of the map without coming nearer to the centre than `inner`:
## the open sea and its bays, not the inner sea or lakes.
func _open_sea(map: HexMap, inner: int) -> Dictionary[Vector2i, bool]:
	var reached: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = HexMath.ring(HexMap.ORIGIN, map.radius)
	for hex: Vector2i in queue:
		reached[hex] = true
	var head: int = 0
	while head < queue.size():
		for n: Vector2i in HexMath.neighbors(queue[head]):
			if map.contains(n) and not reached.has(n) and not _is_land(map, n) and HexMath.distance(HexMap.ORIGIN, n) > inner:
				reached[n] = true
				queue.append(n)
		head += 1
	return reached


## True if one connected river touches water inside `inner` and water of `open_sea`.
func _river_joins(map: HexMap, inner: int, open_sea: Dictionary[Vector2i, bool]) -> bool:
	var edges: Array[Vector4i] = []
	for hex: Vector2i in map.all_hexes():
		for d: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var n: Vector2i = HexMath.neighbor(hex, d)
			if map.contains(n) and map.has_river(hex, n):
				edges.append(Vector4i(hex.x, hex.y, n.x, n.y))
	# Edges are joined where they share a corner: a tile next to both ends of each.
	var group: Dictionary[Vector4i, int] = {}
	var corner_group: Dictionary[String, int] = {}
	var parent: Array[int] = []
	for e: Vector4i in edges:
		parent.append(parent.size())
		group[e] = parent.size() - 1
	for e: Vector4i in edges:
		for c: Vector2i in _corners_of(Vector2i(e.x, e.y), Vector2i(e.z, e.w)):
			var key: String = _corner_key(Vector2i(e.x, e.y), Vector2i(e.z, e.w), c)
			if corner_group.has(key):
				_union(parent, corner_group[key], group[e])
			else:
				corner_group[key] = group[e]
	var touches_inner: Dictionary[int, bool] = {}
	var touches_outer: Dictionary[int, bool] = {}
	for e: Vector4i in edges:
		var root: int = _find(parent, group[e])
		for c: Vector2i in _corners_of(Vector2i(e.x, e.y), Vector2i(e.z, e.w)):
			if map.contains(c) and not _is_land(map, c):
				var distance: int = HexMath.distance(HexMap.ORIGIN, c)
				if distance <= inner:
					touches_inner[root] = true
				if open_sea.has(c):
					touches_outer[root] = true
	for root: int in touches_inner:
		if touches_outer.has(root):
			return true
	return false


func _corners_of(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for n: Vector2i in HexMath.neighbors(a):
		if HexMath.distance(n, b) == 1:
			result.append(n)
	return result


func _corner_key(a: Vector2i, b: Vector2i, c: Vector2i) -> String:
	var tiles: Array[Vector2i] = [a, b, c]
	tiles.sort()
	return str(tiles)


func _find(parent: Array[int], i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func _union(parent: Array[int], a: int, b: int) -> void:
	parent[_find(parent, a)] = _find(parent, b)
