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
const KIND_FLAT: StringName = &"flat"
const KIND_DETAIL: String = "detail"

var _tile_meshes: Dictionary[StringName, Mesh] = {}
var _tall_keys: Dictionary[StringName, bool] = {}
var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}
var _forests: Dictionary[StringName, Mesh] = {}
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
		_tile_meshes[key] = _build_tile(climate.id, kind)
		_tall_keys[key] = relief_models.has(kind)
	return key


func set_tile_gaps(shown: bool) -> void:
	if shown != _gaps_shown:
		_tile_meshes.clear()
	super.set_tile_gaps(shown)


func tile_heights(map: HexMap) -> Dictionary[Vector2i, float]:
	if height_sub_step <= 0.0:
		return {}
	return TileHeights.compute(map, height_sub_step, sea_height_sub_step, max_land_level, height_region_size, height_relief_weight)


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


## Bank, water, bank, from the edge into the tile.
func river_mesh() -> Mesh:
	return _cached(&"river_band", func() -> Mesh:
		var bank: float = river_bank_width * hex_size
		return LowPolyMeshes.mitred_band(
			hex_size,
			PackedFloat32Array([bank, river_water_width * hex_size, bank]),
			PackedFloat32Array([river_bank_height, river_water_height, river_bank_height]),
			PackedColorArray([river_bank_color, river_water_color, river_bank_color])
		))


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


func _build_tile(climate_id: StringName, kind: StringName) -> Mesh:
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
	mesh.surface_set_material(0, _textured(texture))
	return mesh


func _build_forest(texture: Texture2D) -> Mesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if tree_models.is_empty():
		return super.forest_mesh()
	var sources: Array[Mesh] = []
	for model: PackedScene in tree_models:
		sources.append(_mesh_of(model))
	var scale: float = hex_size * HexLayout.SQRT3 / model_hex_width * tree_scale * _tree_size_percent / 100.0
	var spots: PackedVector2Array = forest_spots()
	var merged: SurfaceTool = SurfaceTool.new()
	for i: int in spots.size():
		var spot: Vector3 = Vector3(spots[i].x, 0, spots[i].y) * hex_size
		# Every tree a little different in size and turn, so a forest does not look stamped.
		var size: float = scale * (0.8 + 0.1 * (i % 4))
		var basis: Basis = Basis(Vector3.UP, i * 1.3).scaled(Vector3(size, size, size))
		merged.append_from(sources[tree_model_at(i)], 0, Transform3D(basis, spot))
	merged.commit(mesh)
	mesh.surface_set_material(0, _textured(texture))
	return mesh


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
