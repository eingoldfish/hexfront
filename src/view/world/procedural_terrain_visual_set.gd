class_name ProceduralTerrainVisualSet
extends TerrainVisualSet
## Terrain built entirely in code: flat-shaded low-poly shapes in a fixed palette (ADR 0006).
## Colours and proportions are exported, so the look is tuned in the .tres, not in code.

@export_group("Palette")
@export var climate_colors: Dictionary[StringName, Color] = {}
@export var rock_color: Color = Color.GRAY
@export var snow_color: Color = Color.WHITE
@export var crown_color: Color = Color.DARK_GREEN
@export var trunk_color: Color = Color.SADDLE_BROWN
@export var river_color: Color = Color.ROYAL_BLUE
@export var cloud_color: Color = Color(0.8, 0.83, 0.87)
@export var road_color: Color = Color(0.55, 0.42, 0.28)
## Colour of the ground under the tiles, visible in the thin gaps between them.
@export var base_color: Color = Color.NAVY_BLUE
## Hills use the ground colour, slightly darker so they stand out.
@export_range(0.0, 1.0) var hill_darkening: float = 0.15

@export_group("Shapes")
## Hex centre-to-corner distance in world units; must match the map's HexLayout.
@export var hex_size: float = 1.0
## Slightly smaller than the hex, so a thin gap outlines every tile.
@export var tile_scale: float = 0.97
@export var tile_thickness: float = 0.25
@export var water_drop: float = 0.08
@export var hill_height: float = 0.28
@export var mountain_height: float = 0.75
@export var high_mountain_height: float = 1.15
## Share of a high mountain's height where the snow cap begins.
@export_range(0.0, 1.0) var snow_line: float = 0.6
@export var river_width: float = 0.14
@export var road_width: float = 0.16
## How far below the tile tops the base plane lies.
@export var base_depth: float = 0.2
## The open sea around the map reaches this many times the map's radius: beyond every view.
@export var open_sea_reach: float = 40.0

@export_group("Fog of war")
## Top of the cloud layer above the tile tops. Low, so clouds hide little of the explored
## tiles behind them when the view is flat. Hills, mountains and forest are not drawn under
## clouds (WorldMapView.apply_exploration), so nothing pokes through.
@export var cloud_top: float = 0.3
## Clouds are a bit wider than tiles so neighbouring clouds close the gaps between them.
@export var cloud_scale: float = 1.04
@export_range(0.0, 1.0) var dimming: float = 0.45

## Roads lie a hair above the tile tops (and above rivers) so they never flicker.
const ROAD_LIFT: float = 0.012

var _cache: Dictionary[StringName, Mesh] = {}
var _gaps_shown: bool = true
var _material: StandardMaterial3D


func set_tile_gaps(shown: bool) -> void:
	if shown == _gaps_shown:
		return
	_gaps_shown = shown
	_cache.erase(&"tile")


## Width of a tile as a share of its hex: all of it, or a little less to leave a gap.
func tile_fill() -> float:
	return tile_scale if _gaps_shown else 1.0


func effect_keys() -> Array[StringName]:
	return []


func is_effect_on(_key: StringName) -> bool:
	return false


func set_effect(_key: StringName, _on: bool) -> void:
	pass


func reset_effects() -> void:
	pass


func prepare_map(_map: HexMap, _layout: HexLayout) -> void:
	pass


func tile_tint(_climate: TerrainClimate, _hex: Vector2i) -> Color:
	return Color.WHITE


func forest_variation(_hex: Vector2i) -> Basis:
	return Basis.IDENTITY


func decor_layers(_map: HexMap, _layout: HexLayout) -> Array[DecorLayer]:
	return []


func tile_heights(_map: HexMap) -> Dictionary[Vector2i, float]:
	return {}


func tile_key(_climate: TerrainClimate, _relief: TerrainRelief, _hex: Vector2i) -> StringName:
	return &""


func tile_is_tall(_key: StringName) -> bool:
	return false


func tile_mesh(_key: StringName) -> Mesh:
	return _cached(&"tile", func() -> Mesh:
		return LowPolyMeshes.hex_prism(hex_size * tile_fill(), tile_thickness, Color.WHITE))


func tile_color(climate_id: StringName) -> Color:
	return climate_colors.get(climate_id, Color.MAGENTA)


func tile_offset(climate: TerrainClimate) -> float:
	return -water_drop if climate.is_water else 0.0


func relief_mesh(relief_id: StringName) -> Mesh:
	match relief_id:
		&"hills":
			return _cached(&"hills", _build_hills)
		&"mountains":
			return _cached(&"mountains", func() -> Mesh: return _build_massif(mountain_height, 1.0))
		&"high_mountains":
			return _cached(&"high_mountains", func() -> Mesh: return _build_massif(high_mountain_height, snow_line))
	return null


func relief_color(relief_id: StringName, climate_id: StringName) -> Color:
	if relief_id == &"hills":
		return tile_color(climate_id).darkened(hill_darkening)
	return Color.WHITE


func forest_tree_count() -> int:
	return 0


func set_forest_look(_tree_count: int, _size_percent: int) -> void:
	pass


func forest_key(_climate_id: StringName) -> StringName:
	return &""


func forest_mesh(_key: StringName = &"") -> Mesh:
	return _cached(&"forest", func() -> Mesh:
		var s: float = hex_size
		var offsets: Array[Vector3] = [
			Vector3(-0.3 * s, 0, -0.15 * s), Vector3(0.25 * s, 0, -0.25 * s),
			Vector3(0.05 * s, 0, 0.3 * s), Vector3(-0.35 * s, 0, 0.35 * s),
		]
		return LowPolyMeshes.tree_group(offsets, s, crown_color, trunk_color))


func coast_mesh(_left_flares: bool, _right_flares: bool) -> Mesh:
	return null


func river_lies_on_lower_tile() -> bool:
	return false


func river_mesh(_left_flares: bool = false, _right_flares: bool = false) -> Mesh:
	return _cached(&"river", func() -> Mesh:
		return LowPolyMeshes.strip(hex_size, river_width * hex_size, 0.01, river_color))


func material() -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		# The palette is authored in sRGB; without this the colours come out washed out.
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
	return _material


func road_mesh() -> Mesh:
	return _cached(&"road", func() -> Mesh:
		return LowPolyMeshes.strip(hex_size * HexLayout.SQRT3, road_width * hex_size, ROAD_LIFT, road_color))


func road_hub_mesh() -> Mesh:
	return _cached(&"road_hub", func() -> Mesh:
		return LowPolyMeshes.hex_prism(road_width * hex_size * 1.2, ROAD_LIFT, road_color, ROAD_LIFT))


func cloud_mesh() -> Mesh:
	return _cached(&"cloud", func() -> Mesh:
		return LowPolyMeshes.hex_prism(hex_size * cloud_scale, cloud_top + base_depth, cloud_color))


func cloud_height() -> float:
	return cloud_top


func out_of_sight_dimming() -> float:
	return dimming


func base_mesh(world_radius: float) -> Mesh:
	var mesh: ArrayMesh = LowPolyMeshes.hex_prism(world_radius, base_depth, base_color)
	mesh.surface_set_material(0, material())
	return mesh


func open_sea_mesh(inner_radius: float, climate_id: StringName) -> Mesh:
	# Nobody sees out there, so it wears the shade of water that is out of sight.
	var color: Color = climate_colors.get(climate_id, Color.MAGENTA) * Color(1.0 - dimming, 1.0 - dimming, 1.0 - dimming, 1.0)
	var mesh: ArrayMesh = LowPolyMeshes.hex_ring(inner_radius, inner_radius * open_sea_reach, color)
	mesh.surface_set_material(0, material())
	return mesh


func _build_hills() -> Mesh:
	var s: float = hex_size
	var offsets: Array[Vector3] = [Vector3(-0.28 * s, 0, 0.1 * s), Vector3(0.25 * s, 0, -0.12 * s), Vector3(0.1 * s, 0, 0.35 * s)]
	var radii: PackedFloat32Array = [0.38 * s, 0.32 * s, 0.24 * s]
	var heights: PackedFloat32Array = [hill_height, hill_height * 0.8, hill_height * 0.6]
	return LowPolyMeshes.cone_cluster(offsets, radii, heights, 6, Color.WHITE, Color.WHITE, 1.0)


func _build_massif(height: float, cap_from: float) -> Mesh:
	var s: float = hex_size
	var offsets: Array[Vector3] = [Vector3(0, 0, -0.05 * s), Vector3(-0.38 * s, 0, 0.2 * s), Vector3(0.36 * s, 0, 0.25 * s)]
	var radii: PackedFloat32Array = [0.5 * s, 0.32 * s, 0.3 * s]
	var heights: PackedFloat32Array = [height, height * 0.6, height * 0.5]
	return LowPolyMeshes.cone_cluster(offsets, radii, heights, 5, rock_color, snow_color, cap_from)


func _cached(key: StringName, build: Callable) -> Mesh:
	if not _cache.has(key):
		var mesh: Mesh = build.call()
		mesh.surface_set_material(0, material())
		_cache[key] = mesh
	return _cache[key]
