extends GutTest
## Checks the content files in data/ against ADR 0005, so a slip in the editor shows up in CI.


var _catalog: TerrainCatalog


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()


func test_catalog_loads_with_unique_ids() -> void:
	assert_not_null(_catalog)
	var ids: Dictionary[StringName, bool] = {}
	for climate: TerrainClimate in _catalog.climates:
		assert_false(ids.has(climate.id), "duplicate id %s" % climate.id)
		ids[climate.id] = true
	for relief: TerrainRelief in _catalog.reliefs:
		assert_false(ids.has(relief.id), "duplicate id %s" % relief.id)
		ids[relief.id] = true


func test_required_climates_exist() -> void:
	for id: StringName in [&"deep_ocean", &"shallow_water", &"grassland", &"plains", &"desert", &"tundra", &"ice"]:
		assert_gt(_catalog.climate_index(id), -1, "missing climate %s" % id)
	assert_true(_catalog.climates[_catalog.climate_index(&"deep_ocean")].is_water)
	assert_true(_catalog.climates[_catalog.climate_index(&"shallow_water")].is_water)


func test_land_climates_cost_movement() -> void:
	for climate: TerrainClimate in _catalog.climates:
		if not climate.is_water:
			assert_gt(climate.move_cost, 0, "%s must cost movement" % climate.id)


func test_reliefs_follow_adr_0005() -> void:
	var hills: TerrainRelief = _catalog.reliefs[_catalog.relief_index(&"hills")]
	var mountains: TerrainRelief = _catalog.reliefs[_catalog.relief_index(&"mountains")]
	var high: TerrainRelief = _catalog.reliefs[_catalog.relief_index(&"high_mountains")]
	var flat: TerrainRelief = _catalog.reliefs[_catalog.relief_index(_catalog.flat_relief_id)]
	assert_eq(flat.extra_move_cost, 0)
	assert_false(flat.impassable or flat.requires_mountain_ability)
	assert_gt(hills.extra_move_cost, 0, "hills are slower")
	assert_false(hills.requires_mountain_ability)
	assert_true(mountains.requires_mountain_ability, "mountains only for mountain units")
	assert_gt(mountains.extra_move_cost, hills.extra_move_cost, "mountains are very slow")
	assert_true(high.impassable, "high mountains are impassable")


func test_relief_levels_are_ordered_and_unique() -> void:
	var expected: Dictionary[StringName, int] = {&"flat": 0, &"hills": 1, &"mountains": 2, &"high_mountains": 3}
	for id: StringName in expected:
		assert_eq(_catalog.reliefs[_catalog.relief_index(id)].elevation_level, expected[id], String(id))
	assert_true(_catalog.reliefs[_catalog.relief_index(&"flat")].allows_forest)
	assert_true(_catalog.reliefs[_catalog.relief_index(&"hills")].allows_forest)
	assert_false(_catalog.reliefs[_catalog.relief_index(&"high_mountains")].allows_forest)


func test_generator_settings_reference_existing_climates() -> void:
	var settings: MapGenSettings = MapGenSettings.load_default()
	assert_not_null(settings)
	for id: StringName in [settings.deep_water_id, settings.shallow_water_id]:
		assert_gt(_catalog.climate_index(id), -1, "unknown climate id %s" % id)
	for percent: int in [settings.chain_high_percent, settings.chain_hills_percent, settings.mountain_chain_turn_percent]:
		assert_between(percent, 0, 100, "a chance outside 0 to 100 %")


## ADR 0025: bands from the equator to the poles, each naming zones that exist.
func test_climate_bands_run_from_equator_to_pole_with_known_zones() -> void:
	var settings: MapGenSettings = MapGenSettings.load_default()
	var bands: Array[ClimateBand] = settings.climate_bands
	assert_gt(bands.size(), 0)
	var last: int = 0
	for band: ClimateBand in bands:
		assert_gt(band.to_latitude_percent, last, "bands must run from the equator outwards")
		last = band.to_latitude_percent
		for zone_id: StringName in [band.wet_zone_id, band.dry_zone_id]:
			assert_gt(_catalog.zone_index(zone_id), -1, "unknown zone %s" % zone_id)
	assert_gt(last, 100, "the last band reaches the pole")
	assert_eq(settings.polar_latitude_percent(), 72, "tundra and ice from 72 %")


func test_every_zone_follows_a_land_climate() -> void:
	assert_eq(_catalog.zones.size(), 9)
	for zone: TerrainZone in _catalog.zones:
		var climate: int = _catalog.climate_index(zone.climate_id)
		assert_gt(climate, -1, "%s: unknown climate" % zone.id)
		assert_false(_catalog.climates[climate].is_water, "%s: a zone on water" % zone.id)
		assert_between(zone.forest_percent, 0, 100)
	for climate: TerrainClimate in _catalog.climates:
		if not climate.is_water:
			assert_eq(_catalog.zones[_catalog.default_zone_index(climate.id)].climate_id, climate.id, "default zone of %s" % climate.id)


func test_defaults_point_to_existing_entries() -> void:
	assert_true(_catalog.climates[_catalog.climate_index(_catalog.default_climate_id)].is_water)
	assert_gt(_catalog.relief_index(_catalog.flat_relief_id), -1)
	assert_gt(_catalog.forest_extra_move_cost, 0)
	assert_gt(_catalog.river_crossing_extra_cost, 0)


## ADR 0025: the land radius is free from 14 to 200, default 21. Around it lies a seventh of
## the radius as open sea, 2 to 6 rings: 14, 21 and 29 keep their 2, 3 and 4 rings.
func test_map_size_rules_match_adr_0025() -> void:
	var settings: MapGenSettings = MapGenSettings.load_default()
	assert_eq(settings.land_radius_min, 14)
	assert_eq(settings.land_radius_max, 200)
	assert_eq(settings.land_radius_default, 21)
	var sea_rings: Dictionary[int, int] = {14: 2, 21: 3, 29: 4, 50: 6, 200: 6}
	for land_radius: int in sea_rings:
		assert_eq(settings.sea_rings(land_radius), sea_rings[land_radius], "radius %d" % land_radius)
		assert_eq(settings.map_radius(land_radius), land_radius + sea_rings[land_radius])
	assert_eq(settings.clamp_land_radius(3), 14)
	assert_eq(settings.clamp_land_radius(500), 200)


## The generator only gets the whole radius; it must find the same sea in it for every land
## radius a player can choose.
func test_every_choosable_radius_gives_back_its_land_and_sea() -> void:
	var settings: MapGenSettings = MapGenSettings.load_default()
	for land_radius: int in range(settings.land_radius_min, settings.land_radius_max + 1):
		var whole: int = settings.map_radius(land_radius)
		assert_eq(settings.land_radius_of(whole), land_radius, "radius %d" % land_radius)
		assert_eq(MapGenerator.ocean_border_rings(whole, settings), settings.sea_rings(land_radius))
