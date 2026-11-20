class_name KenneyTerrainVisualSet
extends ProceduralTerrainVisualSet
## Ground tiles from imported models (Kenney Hexagon Kit, CC0) instead of shapes built in code.
## A first try at real graphics: only the ground comes from the kit. Rivers, roads, clouds and
## the open sea are still the procedural ones it inherits.
##
## The kit's tiles are whole tiles: a hill or mountain is modelled into its tile, not set on
## top of a flat one. All of them read their colours from one small palette texture, so a
## climate is the same model with another copy of that texture (see
## tests/tools/make_kenney_climate_textures.gd).

@export_group("Kenney tiles")
## Flat tile per climate id.
@export var flat_models: Dictionary[StringName, PackedScene] = {}
## Tile with the relief modelled in, per relief id. Reliefs without an entry stay flat.
@export var relief_models: Dictionary[StringName, PackedScene] = {}
## Flat tiles with a bit of decoration, per climate id; purely cosmetic.
@export var detail_models: Dictionary[StringName, Array] = {}
## Palette texture for the decorated tiles of a climate, where the decoration needs colours
## the climate's own texture has painted over (a green cactus on sand). Optional.
@export var detail_textures: Dictionary[StringName, Texture2D] = {}
## Share of flat tiles of a climate that get the decorated tile.
@export_range(0, 100) var detail_percent: int = 20
## Palette texture per climate id.
@export var climate_textures: Dictionary[StringName, Texture2D] = {}
## Width of a model tile from flat side to flat side, in model units.
@export var model_hex_width: float = 1.0
## Height of the ground of a model land tile above its underside, in model units.
@export var model_ground_height: float = 0.2
## Share of its height a relief tile is squashed to, per relief id (1 if missing). Reliefs
## that armies can stand on are kept low, so the figures are not buried in the rock.
@export var relief_height_scales: Dictionary[StringName, float] = {}

@export_group("Palette cells")
## The palette texture is a grid of cells, one colour each.
@export var palette_columns: int = 8
@export var palette_rows: int = 4
## The cell the kit paints both the ground and the plants on it with.
@export var ground_cell: Vector2i = Vector2i(2, 3)
## Per climate id: the cell the plants modelled into a relief tile take their colour from
## instead, where they should not look like the ground (green trees on the taiga's ochre).
@export var plant_cells: Dictionary[StringName, Vector2i] = {}

@export_group("Effects")
## The effects of the graphics trial; each has a switch on the debug menu's graphics page.
## Every tile of land a little lighter or darker, warmer or cooler, and forests turned and
## sized a little differently.
@export var tile_variation: bool = true
## Small decoration on the tiles (decor_rules).
@export var tile_decor: bool = true
## The sea as one moving surface with foam at the coast instead of flat tiles at stepped
## heights, and rivers with running water.
@export var water_surface: bool = true
## A narrow strip of sand in the water along every coast.
@export var coast_strip: bool = true
## The sea beyond the map fades into the haze, so the map has no visible edge.
@export var edge_in_haze: bool = true
## Instead: the sea ends a little beyond the map and falls off the edge of the world.
@export var edge_waterfall: bool = false
## The trees of the forests sway in the wind.
@export var tree_wind: bool = true

@export_group("Variation")
## How much darker than its neighbours a tile can be (0 = none).
@export_range(0.0, 0.3) var brightness_variation: float = 0.09
## How far a tile can lean towards warm or cool (0 = none).
@export_range(0.0, 0.2) var warmth_variation: float = 0.04
## Forests are sized between these two factors.
@export var forest_size_min: float = 0.9
@export var forest_size_max: float = 1.08

@export_group("Decoration")
@export var decor_rules: Array[DecorRule] = []
## Colour per material name of the decoration models, replacing the kit's own pastels with
## the colours of this map. Materials without an entry keep their own colour.
@export var decor_colors: Dictionary[StringName, Color] = {}
## Decoration keeps this far from the tile centre, where cities and armies stand, and from
## the edge, in hex sizes.
@export var decor_ring_min: float = 0.38
@export var decor_ring_max: float = 0.76

@export_group("Water")
@export var water_shader: Shader
@export var river_shader: Shader
@export var foam_color: Color = Color(1.0, 1.0, 1.0)
## Width of the foam along the coast, in hex sizes.
@export var foam_width: float = 0.2
@export_range(0.0, 1.0) var foam_strength: float = 0.85
## How much the slowly drifting patches lighten and darken the sea.
@export_range(0.0, 0.5) var water_patch_strength: float = 0.1
@export_range(0.0, 0.3) var water_wave_strength: float = 0.07
@export_range(0.0, 1.0) var water_glitter: float = 0.35
## How fast the water of a river runs, in world units per second.
@export var river_speed: float = 0.35

@export_group("Wind")
@export var wind_shader: Shader
## How far a point one world unit up a tree moves; it grows with the square of the height.
@export var wind_strength: float = 0.09
@export var wind_speed: float = 1.4

@export_group("Map edge")
## The colour the sea fades into far from the map; the haze of the atmosphere.
@export var edge_fade_color: Color = Color(0.72, 0.8, 0.9)
## Where the fading begins and where the sea is all haze, in map radii from the middle.
@export var edge_fade_begin: float = 1.15
@export var edge_fade_end: float = 2.6
@export var waterfall_shader: Shader
## How far beyond the map the sea reaches before it falls, in hex sizes, and how far down
## the fall hangs, in world units.
@export var waterfall_rim: float = 3.0
@export var waterfall_depth: float = 16.0

@export_group("Coast")
## Width of the strip of sand, in hex sizes, and its height above the water.
@export var coast_width: float = 0.13
@export var coast_height: float = 0.02
@export var coast_color: Color = Color(0.93, 0.86, 0.66)

@export_group("Rivers")
## A river is a channel of water between two banks, lying along a tile edge on the lower
## of its two tiles. Widths are relative to the hex size.
@export var river_water_width: float = 0.16
@export var river_bank_width: float = 0.05
@export var river_water_color: Color = Color(0.55, 0.83, 0.96)
@export var river_bank_color: Color = Color(0.86, 0.64, 0.44)
## The banks stand this far above the tile, the water a little lower.
@export var river_bank_height: float = 0.03
@export var river_water_height: float = 0.012

@export_group("Tile heights")
## Height of the smallest step between two neighbouring tiles; 0 draws a flat map.
@export var height_sub_step: float = 0.04
## The same between two tiles of the sea, where a subtler step is enough.
@export var sea_height_sub_step: float = 0.02
## Highest of the region levels on land (0 = all land on one level).
@export_range(0, 6) var max_land_level: int = 3
## Rough width of a higher or lower region, in tiles.
@export var height_region_size: float = 12.0
## How much hills and mountains lift the region around them.
@export var height_relief_weight: float = 1.5
## The body of a tile below its ground is stretched by this, so no gap opens under a tile
## that stands high above its neighbour.
@export var body_depth_scale: float = 2.5

@export_group("Kenney forest")
## The trees a forest is made of; a forest tile mixes them.
@export var tree_models: Array[PackedScene] = []
@export var tree_texture: Texture2D
## Palette texture for the trees on tiles of a climate, where they differ from the usual
## ones (white in the snow). Optional per climate id.
@export var forest_textures: Dictionary[StringName, Texture2D] = {}
## Where the trees of a forest tile stand, in hex sizes from the tile centre.
@export var tree_spots: PackedVector2Array = []
@export var tree_scale: float = 1.0

## A model vertex this far above the ground belongs to something standing on it.
const PLANT_CLEARANCE: float = 0.01
## Trees spread by the debug aid stand within this distance of the tile centre, in hex sizes.
const SPREAD_RADIUS: float = 0.72
const GOLDEN_ANGLE: float = 2.399963229728653
const EFFECT_VARIATION: StringName = &"variation"
const EFFECT_DECOR: StringName = &"decor"
const EFFECT_WATER: StringName = &"water"
const EFFECT_COAST: StringName = &"coast"
const EFFECT_EDGE: StringName = &"edge"
const EFFECT_WATERFALL: StringName = &"waterfall"
const EFFECT_WIND: StringName = &"wind"
## Salts for the fixed per-tile numbers, one per use, so they do not move together.
const SALT_BRIGHTNESS: int = 11
const SALT_WARMTH: int = 12
const SALT_FOREST_SIZE: int = 13
const SALT_FOREST_TURN: int = 14
const SALT_DECOR: int = 100
## Decoration reaches at most this share of the height of the clouds.
const DECOR_UNDER_CLOUDS: float = 0.85
const KIND_FLAT: StringName = &"flat"
const KIND_DETAIL: String = "detail"

var _tile_meshes: Dictionary[StringName, Mesh] = {}
var _tall_keys: Dictionary[StringName, bool] = {}
var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}
var _forests: Dictionary[StringName, Mesh] = {}
var _decor_meshes: Dictionary[PackedScene, Mesh] = {}
## The water material with foam (true) and without, for the open sea beyond the map (false).
var _water_materials: Dictionary[bool, ShaderMaterial] = {}
var _shore_texture: ImageTexture
var _wind_materials: Dictionary[Texture2D, ShaderMaterial] = {}
var _noise_texture: NoiseTexture2D
var _map_radius: int = 1
## Effects switched while the game runs; without an entry the exported value holds.
var _effect_overrides: Dictionary[StringName, bool] = {}
## Debug overrides of the forests' look (set_forest_look); -1 and 100 are the set's own.
var _tree_count_override: int = -1
var _tree_size_percent: int = 100


func tile_key(climate: TerrainClimate, relief: TerrainRelief, hex: Vector2i) -> StringName:
	var kind: StringName = KIND_FLAT
	if not climate.is_water and relief_models.has(relief.id):
		kind = relief.id
	elif detail_models.has(climate.id) and _is_detailed(hex):
		# Which of the decorated tiles: fixed per tile, like the choice to decorate it.
		kind = StringName("%s%d" % [KIND_DETAIL, posmod(hex.x * 5 + hex.y * 3, detail_models[climate.id].size())])
	var key: StringName = StringName("%s_%s" % [climate.id, kind])
	if not _tile_meshes.has(key):
		_tile_meshes[key] = _build_tile(climate.id, kind, climate.is_water)
		_tall_keys[key] = relief_models.has(kind)
	return key


func set_tile_gaps(shown: bool) -> void:
	if shown != _gaps_shown:
		_tile_meshes.clear()
	super.set_tile_gaps(shown)


func effect_keys() -> Array[StringName]:
	return [EFFECT_VARIATION, EFFECT_DECOR, EFFECT_WATER, EFFECT_COAST, EFFECT_EDGE, EFFECT_WATERFALL, EFFECT_WIND]


func is_effect_on(key: StringName) -> bool:
	if _effect_overrides.has(key):
		return _effect_overrides[key]
	match key:
		EFFECT_VARIATION:
			return tile_variation
		EFFECT_DECOR:
			return tile_decor
		EFFECT_WATER:
			return water_surface and water_shader != null
		EFFECT_COAST:
			return coast_strip
		EFFECT_EDGE:
			return edge_in_haze
		EFFECT_WATERFALL:
			return edge_waterfall and waterfall_shader != null
		EFFECT_WIND:
			return tree_wind and wind_shader != null
	return false


func set_effect(key: StringName, on: bool) -> void:
	_effect_overrides[key] = on
	_forget_built()


func reset_effects() -> void:
	if not _effect_overrides.is_empty():
		_effect_overrides.clear()
		_forget_built()


## Everything built so far is built again when asked for next.
func _forget_built() -> void:
	_tile_meshes.clear()
	_tall_keys.clear()
	_forests.clear()
	_decor_meshes.clear()
	_water_materials.clear()
	_wind_materials.clear()
	_cache.clear()


func tile_tint(climate: TerrainClimate, hex: Vector2i) -> Color:
	# Water keeps one colour, so the sea runs on beyond the map without a seam.
	if climate.is_water or not is_effect_on(EFFECT_VARIATION):
		return Color.WHITE
	var shade: float = 1.0 - brightness_variation * TileNoise.value(hex, SALT_BRIGHTNESS)
	var warmth: float = warmth_variation * (TileNoise.value(hex, SALT_WARMTH) * 2.0 - 1.0)
	# Warm takes a little blue away, cool a little red.
	return Color(shade * (1.0 - maxf(-warmth, 0.0)), shade, shade * (1.0 - maxf(warmth, 0.0)))


func forest_variation(hex: Vector2i) -> Basis:
	if not is_effect_on(EFFECT_VARIATION):
		return Basis.IDENTITY
	var size: float = TileNoise.between(hex, SALT_FOREST_SIZE, forest_size_min, forest_size_max)
	return Basis(Vector3.UP, TileNoise.value(hex, SALT_FOREST_TURN) * TAU).scaled(Vector3(size, size, size))


func decor_layers(map: HexMap, layout: HexLayout) -> Array[DecorLayer]:
	var layers: Array[DecorLayer] = []
	if not is_effect_on(EFFECT_DECOR):
		return layers
	for index: int in decor_rules.size():
		var rule: DecorRule = decor_rules[index]
		var layer: DecorLayer = DecorLayer.new()
		layer.name = StringName(rule.model.resource_path.get_file().get_basename())
		layer.mesh = _decor_mesh(rule.model)
		for hex: Vector2i in map.all_hexes():
			if _takes_decor(map, hex, rule, index):
				_scatter(layer, layout, hex, rule, index)
		if not layer.transforms.is_empty():
			layers.append(layer)
	return layers


## Decoration lies on flat land of the rule's climates; tiles with a relief are full already.
func _takes_decor(map: HexMap, hex: Vector2i, rule: DecorRule, index: int) -> bool:
	var climate: TerrainClimate = map.get_climate(hex)
	if climate.is_water or not rule.climates.has(climate.id) or relief_models.has(map.get_relief(hex).id):
		return false
	if map.has_forest(hex) and not rule.in_forest:
		return false
	return TileNoise.value(hex, SALT_DECOR + index * 16) * 100.0 < rule.percent


func _scatter(layer: DecorLayer, layout: HexLayout, hex: Vector2i, rule: DecorRule, index: int) -> void:
	var salt: int = SALT_DECOR + index * 16
	var count: int = rule.count_min + int(TileNoise.value(hex, salt + 1) * (rule.count_max - rule.count_min + 1))
	for piece: int in mini(count, rule.count_max):
		var angle: float = TileNoise.value(hex, salt + 2 + piece * 3) * TAU
		var distance: float = TileNoise.between(hex, salt + 3 + piece * 3, decor_ring_min, decor_ring_max) * hex_size
		var size: float = TileNoise.between(hex, salt + 4 + piece * 3, rule.scale_min, rule.scale_max)
		# Never so high that it shows above the clouds of an unexplored tile.
		size = minf(size, cloud_top * DECOR_UNDER_CLOUDS / maxf(layer.mesh.get_aabb().end.y, 0.001))
		var basis: Basis = Basis(Vector3.UP, angle * 1.7).scaled(Vector3(size, size, size))
		layer.transforms.append(Transform3D(basis, layout.to_world(hex) + Vector3(cos(angle), 0.0, sin(angle)) * distance))
		layer.hexes.append(hex)


## The model as one mesh that carries its colours in its vertices: all decoration then
## shares the one plain material of this set.
func _decor_mesh(scene: PackedScene) -> Mesh:
	if _decor_meshes.has(scene):
		return _decor_meshes[scene]
	var root: Node = scene.instantiate()
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_colored(tool, root, Transform3D.IDENTITY)
	root.free()
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, material())
	_decor_meshes[scene] = mesh
	return mesh


func _add_colored(tool: SurfaceTool, node: Node, parent: Transform3D) -> void:
	var spatial: Node3D = node as Node3D
	var transform: Transform3D = parent * spatial.transform if spatial != null else parent
	var instance: MeshInstance3D = node as MeshInstance3D
	if instance != null and instance.mesh != null:
		for surface: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var own: BaseMaterial3D = instance.mesh.surface_get_material(surface) as BaseMaterial3D
			var color: Color = decor_colors.get(StringName(own.resource_name), own.albedo_color) if own != null else Color.WHITE
			tool.set_color(color)
			for i: int in indices.size():
				tool.set_normal((transform.basis * normals[indices[i]]).normalized())
				tool.add_vertex(transform * vertices[indices[i]])
	for child: Node in node.get_children():
		_add_colored(tool, child, transform)


func tile_heights(map: HexMap) -> Dictionary[Vector2i, float]:
	if height_sub_step <= 0.0:
		return {}
	# As one surface the sea lies flat; as tiles it goes down in small steps.
	var sea_step: float = 0.0 if is_effect_on(EFFECT_WATER) else sea_height_sub_step
	return TileHeights.compute(map, height_sub_step, sea_step, max_land_level, height_region_size, height_relief_weight)


## Tells the water where the coast of this map lies.
func prepare_map(map: HexMap, layout: HexLayout) -> void:
	_map_radius = map.radius
	if not is_effect_on(EFFECT_WATER):
		return
	_shore_texture = ImageTexture.create_from_image(ShoreMap.build(map))
	var edge_dirs: PackedVector2Array = PackedVector2Array()
	for direction: int in HexMath.DIRECTION_COUNT:
		var towards: Vector3 = layout.to_world(HexMath.neighbor(HexMap.ORIGIN, direction)) - layout.to_world(HexMap.ORIGIN)
		edge_dirs.append(Vector2(towards.x, towards.z).normalized())
	for with_foam: bool in [true, false]:
		var water: ShaderMaterial = _water_material(with_foam)
		water.set_shader_parameter(&"shore_map", _shore_texture)
		water.set_shader_parameter(&"map_radius", float(map.radius))
		water.set_shader_parameter(&"hex_size", layout.size)
		water.set_shader_parameter(&"edge_dirs", edge_dirs)
		# A sea that falls off the edge has no far distance to fade into.
		var world_radius: float = layout.hex_width() * (map.radius + 1)
		water.set_shader_parameter(&"use_fade", is_effect_on(EFFECT_EDGE) and not is_effect_on(EFFECT_WATERFALL))
		water.set_shader_parameter(&"fade_color", edge_fade_color)
		water.set_shader_parameter(&"fade_begin", world_radius * edge_fade_begin)
		water.set_shader_parameter(&"fade_end", world_radius * edge_fade_end)


func _water_material(with_foam: bool) -> ShaderMaterial:
	if not _water_materials.has(with_foam):
		var water: ShaderMaterial = ShaderMaterial.new()
		water.shader = water_shader
		water.set_shader_parameter(&"deep_color", climate_colors.get(&"deep_ocean", Color.NAVY_BLUE))
		water.set_shader_parameter(&"shallow_color", climate_colors.get(&"shallow_water", Color.ROYAL_BLUE))
		water.set_shader_parameter(&"foam_color", foam_color)
		water.set_shader_parameter(&"noise", _noise())
		water.set_shader_parameter(&"use_foam", with_foam)
		# The foam begins where the beach ends.
		water.set_shader_parameter(&"foam_offset", coast_width * hex_size if is_effect_on(EFFECT_COAST) else 0.0)
		water.set_shader_parameter(&"foam_width", foam_width * hex_size)
		water.set_shader_parameter(&"foam_strength", foam_strength)
		water.set_shader_parameter(&"patch_strength", water_patch_strength)
		water.set_shader_parameter(&"wave_strength", water_wave_strength)
		water.set_shader_parameter(&"glitter", water_glitter)
		_water_materials[with_foam] = water
	return _water_materials[with_foam]


## Soft noise that repeats without a seam; the water moves it, nothing is computed per frame.
func _noise() -> NoiseTexture2D:
	if _noise_texture == null:
		var source: FastNoiseLite = FastNoiseLite.new()
		source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		source.frequency = 0.02
		source.fractal_octaves = 3
		_noise_texture = NoiseTexture2D.new()
		_noise_texture.width = 256
		_noise_texture.height = 256
		_noise_texture.seamless = true
		_noise_texture.noise = source
	return _noise_texture


## The open sea beyond the map is the same water, without foam: there is no coast out there.
## It reaches beyond every view, or with the waterfall only a little way and then falls.
func open_sea_mesh(inner_radius: float, climate_id: StringName) -> Mesh:
	if not is_effect_on(EFFECT_WATER):
		return super.open_sea_mesh(inner_radius, climate_id)
	# Nobody sees out there: it carries the shade of water out of sight as its colour.
	var shade: Color = Color(1.0 - dimming, 1.0 - dimming, 1.0 - dimming, 1.0)
	if not is_effect_on(EFFECT_WATERFALL):
		var endless: ArrayMesh = LowPolyMeshes.hex_ring(inner_radius, inner_radius * open_sea_reach, shade)
		endless.surface_set_material(0, _water_material(false))
		return endless
	var rim: float = inner_radius + waterfall_rim * hex_size
	var mesh: ArrayMesh = LowPolyMeshes.hex_ring(inner_radius, rim, shade)
	mesh.surface_set_material(0, _water_material(false))
	LowPolyMeshes.hex_skirt(rim, waterfall_depth, shade, mesh)
	var fall: ShaderMaterial = ShaderMaterial.new()
	fall.shader = waterfall_shader
	fall.set_shader_parameter(&"water_color", climate_colors.get(climate_id, Color.NAVY_BLUE))
	fall.set_shader_parameter(&"foam_color", foam_color)
	fall.set_shader_parameter(&"noise", _noise())
	mesh.surface_set_material(1, fall)
	return mesh


func tile_mesh(key: StringName) -> Mesh:
	return _tile_meshes.get(key)


func tile_is_tall(key: StringName) -> bool:
	return _tall_keys.get(key, false)


## The palette texture carries the colour, so tiles are not tinted.
func tile_color(_climate_id: StringName) -> Color:
	return Color.WHITE


## Reliefs are part of their tile.
func relief_mesh(_relief_id: StringName) -> Mesh:
	return null


func river_lies_on_lower_tile() -> bool:
	return true


func coast_mesh(left_flares: bool, right_flares: bool) -> Mesh:
	if not is_effect_on(EFFECT_COAST):
		return null
	var key: StringName = StringName("coast_%s_%s" % [left_flares, right_flares])
	if not _cache.has(key):
		var mesh: ArrayMesh = LowPolyMeshes.mitred_band(
			hex_size, PackedFloat32Array([coast_width * hex_size]), PackedFloat32Array([coast_height]),
			PackedColorArray([coast_color]), PackedInt32Array(), null, left_flares, right_flares
		)
		mesh.surface_set_material(0, material())
		_cache[key] = mesh
	return _cache[key]


## Bank, water, bank, from the edge into the tile. With running water the water is a
## surface of its own with the river shader.
func river_mesh(left_flares: bool = false, right_flares: bool = false) -> Mesh:
	var key: StringName = StringName("river_band_%s_%s" % [left_flares, right_flares])
	if not _cache.has(key):
		var bank: float = river_bank_width * hex_size
		var widths: PackedFloat32Array = PackedFloat32Array([bank, river_water_width * hex_size, bank])
		var heights: PackedFloat32Array = PackedFloat32Array([river_bank_height, river_water_height, river_bank_height])
		var running: bool = is_effect_on(EFFECT_WATER) and river_shader != null
		var water_color: Color = Color.WHITE if running else river_water_color
		var colors: PackedColorArray = PackedColorArray([river_bank_color, water_color, river_bank_color])
		var mesh: ArrayMesh
		if running:
			mesh = LowPolyMeshes.mitred_band(hex_size, widths, heights, colors, PackedInt32Array([0, 2]), null, left_flares, right_flares)
			LowPolyMeshes.mitred_band(hex_size, widths, heights, colors, PackedInt32Array([1]), mesh, left_flares, right_flares)
			var water: ShaderMaterial = ShaderMaterial.new()
			water.shader = river_shader
			water.set_shader_parameter(&"water_color", river_water_color)
			water.set_shader_parameter(&"noise", _noise())
			water.set_shader_parameter(&"speed", river_speed)
			mesh.surface_set_material(1, water)
		else:
			mesh = LowPolyMeshes.mitred_band(hex_size, widths, heights, colors, PackedInt32Array(), null, left_flares, right_flares)
		mesh.surface_set_material(0, material())
		_cache[key] = mesh
	return _cache[key]


func forest_tree_count() -> int:
	return tree_spots.size()


func set_forest_look(tree_count: int, size_percent: int) -> void:
	var count: int = -1 if tree_count == tree_spots.size() else maxi(tree_count, 0)
	if count == _tree_count_override and size_percent == _tree_size_percent:
		return
	_tree_count_override = count
	_tree_size_percent = size_percent
	_forests.clear()


## Where the trees of a forest tile stand, in hex sizes from the tile centre: the set's own
## spots, or for another number of trees an even spread over the tile.
func forest_spots() -> PackedVector2Array:
	if _tree_count_override < 0:
		return tree_spots
	var spots: PackedVector2Array = PackedVector2Array()
	for i: int in _tree_count_override:
		# A sunflower's pattern: every next tree a golden angle on and a little further out.
		var distance: float = SPREAD_RADIUS * sqrt((i + 0.5) / _tree_count_override)
		spots.append(Vector2.from_angle(i * GOLDEN_ANGLE) * distance)
	return spots


func forest_key(climate_id: StringName) -> StringName:
	return climate_id if forest_textures.has(climate_id) else &""


func forest_mesh(key: StringName = &"") -> Mesh:
	if not _forests.has(key):
		_forests[key] = _build_forest(forest_textures.get(key, tree_texture))
	return _forests[key]


func _build_tile(climate_id: StringName, kind: StringName, is_water: bool = false) -> Mesh:
	var scene: PackedScene = flat_models.get(climate_id)
	var height_scale: float = 1.0
	var texture: Texture2D = climate_textures.get(climate_id)
	if String(kind).begins_with(KIND_DETAIL):
		scene = detail_models[climate_id][int(String(kind).trim_prefix(KIND_DETAIL))]
		texture = detail_textures.get(climate_id, texture)
	elif kind != KIND_FLAT:
		scene = relief_models[kind]
		height_scale = relief_height_scales.get(kind, 1.0)
	if scene == null:
		push_error("No Kenney tile model for climate %s" % climate_id)
		return LowPolyMeshes.hex_prism(hex_size, tile_thickness, Color.MAGENTA)
	var source: Mesh = _mesh_of(scene)
	var scale: float = hex_size * HexLayout.SQRT3 / model_hex_width
	# With gaps: a little smaller than the hex, like the procedural tiles.
	var across: float = scale * tile_fill()
	# Water tiles are thinner than land tiles: their surface is their top.
	var ground: float = minf(source.get_aabb().end.y, model_ground_height)
	var to_world: Transform3D = Transform3D(Basis.from_scale(Vector3(across, scale, across)), Vector3(0, -ground * scale, 0))
	var squash: Transform3D = Transform3D(Basis.from_scale(Vector3(1, height_scale, 1)), Vector3.ZERO)
	var mesh: ArrayMesh = _reshaped(source, squash * to_world, _plant_shift(climate_id))
	if is_water and is_effect_on(EFFECT_WATER):
		mesh.surface_set_material(0, _water_material(true))
	else:
		mesh.surface_set_material(0, _textured(texture))
	return mesh


func _build_forest(texture: Texture2D) -> Mesh:
	if tree_models.is_empty():
		return super.forest_mesh()
	var sources: Array[Mesh] = []
	for model: PackedScene in tree_models:
		sources.append(_mesh_of(model))
	var scale: float = hex_size * HexLayout.SQRT3 / model_hex_width * tree_scale * _tree_size_percent / 100.0
	var spots: PackedVector2Array = forest_spots()
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	# Where the tree a vertex belongs to stands: the wind gives every tree its own phase.
	var tree_spots_of_vertices: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in spots.size():
		var spot: Vector3 = Vector3(spots[i].x, 0, spots[i].y) * hex_size
		# Every tree a little different in size and turn, so a forest does not look stamped.
		var size: float = scale * (0.8 + 0.1 * (i % 4))
		var place: Transform3D = Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(size, size, size)), spot)
		var arrays: Array = sources[tree_model_at(i)].surface_get_arrays(0)
		var first: int = vertices.size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			vertices.append(place * vertex)
			tree_spots_of_vertices.append(Vector2(spot.x, spot.z))
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array:
			normals.append((place.basis * normal).normalized())
		uvs.append_array(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(first + index)
	var merged: Array = []
	merged.resize(Mesh.ARRAY_MAX)
	merged[Mesh.ARRAY_VERTEX] = vertices
	merged[Mesh.ARRAY_NORMAL] = normals
	merged[Mesh.ARRAY_TEX_UV] = uvs
	merged[Mesh.ARRAY_TEX_UV2] = tree_spots_of_vertices
	merged[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged)
	mesh.surface_set_material(0, _swaying(texture) if is_effect_on(EFFECT_WIND) else _textured(texture))
	return mesh


## The material of trees in the wind, for one palette texture.
func _swaying(texture: Texture2D) -> ShaderMaterial:
	if not _wind_materials.has(texture):
		var swaying: ShaderMaterial = ShaderMaterial.new()
		swaying.shader = wind_shader
		swaying.set_shader_parameter(&"albedo_texture", texture)
		swaying.set_shader_parameter(&"use_texture", true)
		swaying.set_shader_parameter(&"strength", wind_strength)
		swaying.set_shader_parameter(&"speed", wind_speed)
		_wind_materials[texture] = swaying
	return _wind_materials[texture]


## Which of the tree models stands on spot `spot_index` of a forest tile: a fixed, uneven
## mix, so the kinds of tree neither alternate in a row nor clump.
func tree_model_at(spot_index: int) -> int:
	@warning_ignore("integer_division")
	return posmod(spot_index * 5 + spot_index / 3, maxi(tree_models.size(), 1))


## How far the plants of a tile of this climate move on the palette, in texture
## coordinates; zero where they keep the colour of the ground.
func _plant_shift(climate_id: StringName) -> Vector2:
	if not plant_cells.has(climate_id):
		return Vector2.ZERO
	var cells: Vector2i = plant_cells[climate_id] - ground_cell
	return Vector2(float(cells.x) / palette_columns, float(cells.y) / palette_rows)


## A copy of `source` moved by `transform`, with everything below the ground stretched down.
## With a `plant_shift`, what is painted like the ground but stands above it (the plants)
## moves to another cell of the palette.
func _reshaped(source: Mesh, transform: Transform3D, plant_shift: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var arrays: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i: int in vertices.size():
		if plant_shift != Vector2.ZERO and vertices[i].y > model_ground_height + PLANT_CLEARANCE and _is_ground_cell(uvs[i]):
			uvs[i] += plant_shift
		var vertex: Vector3 = transform * vertices[i]
		if vertex.y < 0.0:
			vertex.y *= body_depth_scale
		vertices[i] = vertex
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _is_ground_cell(uv: Vector2) -> bool:
	return Vector2i(int(uv.x * palette_columns), int(uv.y * palette_rows)) == ground_cell


func _mesh_of(scene: PackedScene) -> Mesh:
	var root: Node = scene.instantiate()
	var found: Mesh = _first_mesh(root)
	root.free()
	return found


func _first_mesh(node: Node) -> Mesh:
	var instance: MeshInstance3D = node as MeshInstance3D
	if instance != null and instance.mesh != null:
		return instance.mesh
	for child: Node in node.get_children():
		var found: Mesh = _first_mesh(child)
		if found != null:
			return found
	return null


## Instance colours still darken the tile out of sight, on top of the texture.
func _textured(texture: Texture2D) -> StandardMaterial3D:
	if not _materials.has(texture):
		var textured: StandardMaterial3D = StandardMaterial3D.new()
		textured.albedo_texture = texture
		textured.vertex_color_use_as_albedo = true
		# Dims in the same colour space as the procedural pieces around it (open sea, clouds).
		textured.vertex_color_is_srgb = true
		textured.roughness = 1.0
		_materials[texture] = textured
	return _materials[texture]


## Fixed per tile and purely cosmetic: derived from the coordinates, not from GameRng.
func _is_detailed(hex: Vector2i) -> bool:
	return posmod(hex.x * 73 + hex.y * 151 + hex.x * hex.y * 31, 100) < detail_percent
