extends GutTest
## Climate zones by latitude (ADR 0025): they only change how land looks, every zone follows
## the rules of one climate.

const LAND_RADII: Array[int] = [14, 21, 29]
const SEEDS: Array[int] = [1, 2, 3]

var _catalog: TerrainCatalog
var _settings: MapGenSettings
var _maps: Array[HexMap] = []


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()
	_settings = MapGenSettings.load_default()
	for land_radius: int in LAND_RADII:
		for seed_value: int in SEEDS:
			_maps.append(_generate(seed_value, land_radius, &"continents"))
	_maps.append(_generate(4, 29, &"dry_land"))


func _generate(seed_value: int, land_radius: int, type_id: StringName) -> HexMap:
	return MapGenerator.generate(
		GameRng.new(seed_value), _settings.map_radius(land_radius), _catalog, _settings, _settings.map_type(type_id)
	)


func _zones(map: HexMap) -> Dictionary[StringName, int]:
	var counts: Dictionary[StringName, int] = {}
	for hex: Vector2i in map.all_hexes():
		var zone: TerrainZone = map.get_zone(hex)
		if zone != null:
			counts[zone.id] = counts.get(zone.id, 0) + 1
	return counts


func test_land_has_a_zone_with_its_climate_and_water_has_none() -> void:
	for map: HexMap in _maps:
		for hex: Vector2i in map.all_hexes():
			var zone: TerrainZone = map.get_zone(hex)
			if map.get_climate(hex).is_water:
				assert_null(zone, "a zone on water at %s" % hex)
			else:
				assert_not_null(zone, "no zone at %s" % hex)
				assert_eq(map.get_climate(hex).id, zone.climate_id, "%s at %s" % [zone.id, hex])


## A zone lies in its band, give or take the wavy borders.
func test_zones_follow_latitude() -> void:
	var margin: int = 2 * _settings.band_wobble_percent + _settings.band_patch_percent + _settings.band_jitter_percent + 1
	for map: HexMap in _maps:
		for hex: Vector2i in map.all_hexes():
			var zone: TerrainZone = map.get_zone(hex)
			if zone == null:
				continue
			var latitude: int = MapGenerator.latitude_percent(hex, map.radius, _settings)
			var allowed: Dictionary[StringName, bool] = {}
			var from: int = 0
			for band: ClimateBand in _settings.climate_bands:
				if band.to_latitude_percent > latitude - margin and from <= latitude + margin:
					allowed[band.wet_zone_id] = true
					allowed[band.dry_zone_id] = true
				from = band.to_latitude_percent
			assert_true(allowed.has(zone.id), "%s at latitude %d (%s)" % [zone.id, latitude, hex])


func test_big_maps_show_every_zone() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for map: HexMap in _maps:
		if map.radius >= _settings.map_radius(29):
			for zone_id: StringName in _zones(map):
				seen[zone_id] = true
	for zone: TerrainZone in _catalog.zones:
		assert_true(seen.has(zone.id), "%s never appears" % zone.id)


func test_small_maps_have_no_cold_zones() -> void:
	for map: HexMap in _maps:
		if _settings.land_radius_of(map.radius) < _settings.polar_min_land_radius:
			var counts: Dictionary[StringName, int] = _zones(map)
			assert_false(counts.has(&"tundra") or counts.has(&"ice"), "radius %d" % map.radius)


## Desert lies inland: never right at the water.
func test_desert_keeps_away_from_the_coast() -> void:
	for map: HexMap in _maps:
		for hex: Vector2i in map.all_hexes():
			var zone: TerrainZone = map.get_zone(hex)
			if zone == null or zone.id != &"tropical_desert":
				continue
			for n: Vector2i in HexMath.neighbors(hex):
				assert_false(map.contains(n) and map.get_climate(n).is_water, "desert on the coast at %s" % hex)


## The borders between zones run in waves, not along one row of the map.
func test_band_borders_are_not_straight() -> void:
	var map: HexMap = _generate(5, 29, &"dry_land")
	var rows: Dictionary[int, bool] = {}
	for hex: Vector2i in map.all_hexes():
		var zone: TerrainZone = map.get_zone(hex)
		if zone != null and zone.id == &"ice" and hex.y < 0:
			rows[hex.y] = true
	var lowest: int = rows.keys().max()
	var highest: int = rows.keys().min()
	assert_gt(lowest - highest, 2, "the ice edge should not follow one row")


func test_nobody_starts_in_the_cold() -> void:
	for map: HexMap in _maps:
		var land_radius: int = _settings.land_radius_of(map.radius)
		for start: Vector2i in StartPositions.pick(map, _settings.max_players(land_radius), GameRng.new(1), _settings):
			assert_true(map.get_zone(start).allows_start, "start on %s at %s" % [map.get_zone(start).id, start])


func test_zones_are_saved_and_old_maps_get_them_from_their_climate() -> void:
	var map: HexMap = _maps[3]
	var data: Dictionary = JSON.parse_string(JSON.stringify(map.to_dict()))
	assert_true(HexMap.is_valid_dict(data, _catalog))
	assert_eq(HexMap.from_dict(data, _catalog).to_dict(), map.to_dict())
	data.erase("zone")
	data.erase("zone_ids")
	assert_true(HexMap.is_valid_dict(data, _catalog), "a map from before the zones")
	var old: HexMap = HexMap.from_dict(data, _catalog)
	for hex: Vector2i in old.all_hexes():
		var climate: TerrainClimate = old.get_climate(hex)
		if climate.is_water:
			assert_null(old.get_zone(hex))
		else:
			assert_eq(old.get_zone(hex).id, _catalog.default_zone_by_climate[climate.id])
	data = map.to_dict()
	(data["zone"] as Array)[0] = 99
	assert_false(HexMap.is_valid_dict(data, _catalog), "a zone index outside the palette")
