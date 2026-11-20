class_name WorldMapView
extends Node3D
## Draws a HexMap: one MultiMeshInstance3D per layer (tiles, each relief, forest, rivers),
## so the whole map costs a handful of draw calls regardless of its size (CLAUDE.md, mobile
## performance). Reads the map only; it never changes it (CLAUDE.md rule 2).

const LAYER_TILES: StringName = &"Tiles"
const LAYER_FOREST: StringName = &"Forest"
const LAYER_RIVERS: StringName = &"Rivers"
const LAYER_DECOR: StringName = &"Decor"
const LAYER_COAST: StringName = &"Coast"
## Bits of the variant of a coast piece: which of its ends flares.
const COAST_LEFT_FLARES: int = 1
const COAST_RIGHT_FLARES: int = 2
const LAYER_BASE: StringName = &"Base"
const LAYER_OPEN_SEA: StringName = &"OpenSea"
## The open sea lies a hair under the tops of the water tiles: their sides vanish in it, and
## it never flickers against them.
const OPEN_SEA_DROP: float = 0.005
const LAYER_ROADS: StringName = &"Roads"
const LAYER_ROAD_HUBS: StringName = &"RoadHubs"
## The base plate sits below the (slightly lowered) water tiles.
const BASE_DROP: float = -0.12

var layout: HexLayout = HexLayout.new()
var _layers: Dictionary[StringName, MultiMeshInstance3D] = {}
## The instance data handed to each MultiMesh. Kept because a MultiMesh cannot be read back
## without a real renderer (headless tests), and the data is what decides what is drawn.
var _layer_data: Dictionary[StringName, LayerData] = {}
## The sight last applied, to skip the pass over all instances when it did not change.
var _shown_visible: Dictionary[Vector2i, bool] = {}
var _shown_dimming: float = 0.0
var _visibility_is_current: bool = false
## How often apply_visibility() really went over the instances (for tests).
var visibility_pass_count: int = 0
## Layers that stand up from their tile (hills, mountains, forest). They are drawn only on
## explored tiles, so the clouds over the rest can lie low without a peak poking through.
var _tall_layers: Array[StringName] = []
## The forest layers drawn, one per kind of forest of the visual set.
var _forest_layers: Array[StringName] = []
## The sea beyond the map and the shade it is drawn in.
var _open_sea: MeshInstance3D
var _open_sea_dimming: float = 0.0
## What apply_exploration() last drew, to skip the pass when nothing changed.
var _exploration_key: String = ""
## Instances a layer hides because their tile is unexplored (for tests).
var _hidden_counts: Dictionary[StringName, int] = {}


class LayerData:
	extends RefCounted
	var transforms: Array[Transform3D] = []
	## Colours currently drawn (after fog dimming).
	var colors: PackedColorArray = []
	## Undimmed colours and the tile each instance belongs to, for apply_visibility().
	var base_colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []


## Rebuilds every layer for `map`. Called once per match, not per frame.
func show_map(map: HexMap, visuals: TerrainVisualSet) -> void:
	_clear()
	# The other views share this layout, so what stands on a tile follows its height.
	layout.heights = visuals.tile_heights(map)
	visuals.prepare_map(map, layout)
	_add_base(map, visuals)
	_add_tiles(map, visuals)
	for relief: TerrainRelief in map.catalog.reliefs:
		_add_relief(map, visuals, relief.id)
	_add_forest(map, visuals)
	_add_decor(map, visuals)
	_add_coast(map, visuals)
	_add_rivers(map, visuals)
	_add_roads(map, visuals)


## Rebuilds only the road layers, e.g. after a road was built. The caller re-applies fog
## dimming afterwards (new layers start undimmed).
func refresh_roads(map: HexMap, visuals: TerrainVisualSet) -> void:
	_drop_layers([LAYER_ROADS, LAYER_ROAD_HUBS])
	_add_roads(map, visuals)


## Rebuilds only the forest layer, after a forest was cleared or planted. The caller
## re-applies fog dimming afterwards.
func refresh_forest(map: HexMap, visuals: TerrainVisualSet) -> void:
	_drop_layers(_forest_layers)
	_add_forest(map, visuals)


func _drop_layers(layer_names: Array[StringName]) -> void:
	for layer_name: StringName in layer_names:
		if _layers.has(layer_name):
			var old: Node = _layers[layer_name]
			remove_child(old)
			old.free()
			_layers.erase(layer_name)
			_layer_data.erase(layer_name)


## The MultiMeshInstance3D of one layer (tile layer, a relief id, forest or rivers), or null.
func layer(layer_name: StringName) -> MultiMeshInstance3D:
	return _layers.get(layer_name)


## Transforms and colours of one layer's instances, or null if the layer does not exist.
func layer_data(layer_name: StringName) -> LayerData:
	return _layer_data.get(layer_name)


## Radius of the drawn map in world units, measured to the outer tile corners.
func world_radius(map: HexMap) -> float:
	return layout.hex_width() * (map.radius + 1)


## Ground plate under all tiles. A hexagon map of pointy-top tiles has its corners at
## 0°, 60°, …, so the plate (built pointy-top) is turned by 30°.
func _add_base(map: HexMap, visuals: TerrainVisualSet) -> void:
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = String(LAYER_BASE)
	base.mesh = visuals.base_mesh(world_radius(map))
	base.rotation = Vector3(0.0, deg_to_rad(30.0), 0.0)
	base.position = Vector3(0.0, BASE_DROP + layout.height_range().x, 0.0)
	add_child(base)
	_add_open_sea(map, visuals)


## The sea beyond the map: the colour of its outermost tiles goes on without an edge. It
## starts under the outermost ring of tiles, so nothing shows between it and the map.
func _add_open_sea(map: HexMap, visuals: TerrainVisualSet) -> void:
	var edge_climate: TerrainClimate = map.get_climate(Vector2i(map.radius, 0))
	var sea: MeshInstance3D = MeshInstance3D.new()
	sea.name = String(LAYER_OPEN_SEA)
	sea.mesh = visuals.open_sea_mesh(world_radius(map) - layout.hex_width(), edge_climate.id)
	sea.rotation = Vector3(0.0, deg_to_rad(30.0), 0.0)
	# Under the lowest tile, so no tile at the edge sinks into it.
	sea.position = Vector3(0.0, visuals.tile_offset(edge_climate) + layout.height_range().x - OPEN_SEA_DROP, 0.0)
	add_child(sea)
	_open_sea = sea
	_open_sea_dimming = visuals.out_of_sight_dimming()


## One layer per tile mesh of the visual set (tile_key). A set with a single tile shape gets
## the one layer LAYER_TILES.
func _add_tiles(map: HexMap, visuals: TerrainVisualSet) -> void:
	var transforms: Dictionary[StringName, Array] = {}
	var colors: Dictionary[StringName, PackedColorArray] = {}
	var hexes: Dictionary[StringName, Array] = {}
	for hex: Vector2i in map.all_hexes():
		var climate: TerrainClimate = map.get_climate(hex)
		var key: StringName = visuals.tile_key(climate, map.get_relief(hex), hex)
		if not transforms.has(key):
			transforms[key] = [] as Array[Transform3D]
			colors[key] = PackedColorArray()
			hexes[key] = [] as Array[Vector2i]
		# Tiles with a shape of their own are turned, so the same hill does not repeat.
		var basis: Basis = _turned(hex) if visuals.tile_is_tall(key) else Basis.IDENTITY
		transforms[key].append(Transform3D(basis, _ground(hex) + Vector3(0, visuals.tile_offset(climate), 0)))
		colors[key].append(visuals.tile_color(climate.id) * visuals.tile_tint(climate, hex))
		hexes[key].append(hex)
	for key: StringName in transforms:
		var layer_name: StringName = tile_layer_name(key)
		_add_layer(layer_name, visuals.tile_mesh(key), transforms[key], colors[key], hexes[key])
		if visuals.tile_is_tall(key):
			_mark_tall(layer_name)


## The layer that holds the tiles of one tile key.
static func tile_layer_name(key: StringName) -> StringName:
	return LAYER_TILES if key == &"" else StringName("%s_%s" % [LAYER_TILES, key])


func _add_relief(map: HexMap, visuals: TerrainVisualSet, relief_id: StringName) -> void:
	var mesh: Mesh = visuals.relief_mesh(relief_id)
	if mesh == null:
		return
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		if map.get_relief(hex).id == relief_id and not map.get_climate(hex).is_water:
			transforms.append(Transform3D(_turned(hex), _ground(hex)))
			colors.append(visuals.relief_color(relief_id, map.get_climate(hex).id))
			hexes.append(hex)
	_add_layer(relief_id, mesh, transforms, colors, hexes)
	_mark_tall(relief_id)


func _add_forest(map: HexMap, visuals: TerrainVisualSet) -> void:
	# The usual forest layer always exists, also without a forest of its kind on the map.
	var transforms: Dictionary[StringName, Array] = {&"": [] as Array[Transform3D]}
	var hexes: Dictionary[StringName, Array] = {&"": [] as Array[Vector2i]}
	for hex: Vector2i in map.all_hexes():
		if not map.has_forest(hex):
			continue
		var key: StringName = visuals.forest_key(map.get_climate(hex).id)
		if not transforms.has(key):
			transforms[key] = [] as Array[Transform3D]
			hexes[key] = [] as Array[Vector2i]
		transforms[key].append(Transform3D(_turned(hex) * visuals.forest_variation(hex), _ground(hex)))
		hexes[key].append(hex)
	_forest_layers.clear()
	for key: StringName in transforms:
		var layer_name: StringName = forest_layer_name(key)
		var colors: PackedColorArray = PackedColorArray()
		colors.resize(transforms[key].size())
		colors.fill(Color.WHITE)
		_add_layer(layer_name, visuals.forest_mesh(key), transforms[key], colors, hexes[key])
		_mark_tall(layer_name)
		_forest_layers.append(layer_name)


## Small decoration, one layer per kind. It lies low, so it is not hidden under the clouds:
## they cover it.
func _add_decor(map: HexMap, visuals: TerrainVisualSet) -> void:
	for decor: TerrainVisualSet.DecorLayer in visuals.decor_layers(map, layout):
		var colors: PackedColorArray = PackedColorArray()
		colors.resize(decor.transforms.size())
		colors.fill(Color.WHITE)
		_add_layer(decor_layer_name(decor.name), decor.mesh, decor.transforms, colors, decor.hexes)


static func decor_layer_name(key: StringName) -> StringName:
	return StringName("%s_%s" % [LAYER_DECOR, key])


## The layer that holds the forests of one forest key.
static func forest_layer_name(key: StringName) -> StringName:
	return LAYER_FOREST if key == &"" else StringName("%s_%s" % [LAYER_FOREST, key])


## One strip per river edge, lying on the shared edge of the two tiles.
func _add_rivers(map: HexMap, visuals: TerrainVisualSet) -> void:
	# One layer per shape of piece: the usual one always, the others where a set draws
	# rivers beside their edge and their ends differ.
	var transforms: Dictionary[int, Array] = {0: [] as Array[Transform3D]}
	var colors: Dictionary[int, PackedColorArray] = {0: PackedColorArray()}
	var hexes: Dictionary[int, Array] = {0: [] as Array[Vector2i]}
	var beside_edge: bool = visuals.river_lies_on_lower_tile()
	var flows: Dictionary[Vector3i, int] = RiverFlow.directions(map)
	for hex: Vector2i in map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if not map.contains(other) or not map.has_river(hex, other):
				continue
			var piece: Transform3D = _river_transform(hex, other, beside_edge)
			var variant: int = _river_ends(map, hex, other, piece) if beside_edge else 0
			if not transforms.has(variant):
				transforms[variant] = [] as Array[Transform3D]
				colors[variant] = PackedColorArray()
				hexes[variant] = [] as Array[Vector2i]
			transforms[variant].append(piece)
			# The alpha says which way the water flows along the piece: 1 towards its +X,
			# 0.5 towards its -X. Only a set with running water reads it.
			var downstream: Vector2i = RiverFlow.corner(hex, direction, flows[Vector3i(hex.x, hex.y, direction)])
			var corner_at: Vector3 = (_ground(hex) + _ground(other) + _ground(downstream - hex - other)) / 3.0
			var towards_plus: bool = (corner_at - piece.origin).dot(piece.basis.x) > 0.0
			colors[variant].append(Color(1.0, 1.0, 1.0, 1.0 if towards_plus else 0.5))
			hexes[variant].append(hex)
	for variant: int in transforms:
		var mesh: Mesh = visuals.river_mesh(variant & COAST_LEFT_FLARES != 0, variant & COAST_RIGHT_FLARES != 0)
		_add_layer(river_layer_name(variant), mesh, transforms[variant], colors[variant], hexes[variant])


## The layer of the river pieces with these ends (the bits of a coast piece's variant).
static func river_layer_name(variant: int) -> StringName:
	return LAYER_RIVERS if variant == 0 else StringName("%s_%d" % [LAYER_RIVERS, variant])


## Which ends of a river piece beside its edge flare. A piece lies on the lower of its two
## tiles. Where the river goes on along that tile's next edge, on the same tile, the two
## pieces meet cut short. Everywhere else the end flares up to the tile's next edge: the
## river goes on beyond that edge or behind it, and the pieces then touch along it instead
## of ending in a gap before the corner.
func _river_ends(map: HexMap, hex: Vector2i, other: Vector2i, piece: Transform3D) -> int:
	var own: Vector2i = hex if layout.height_of(hex) <= layout.height_of(other) else other
	var across: Vector2i = other if own == hex else hex
	var direction: int = HexMath.direction_to(own, across)
	var variant: int = 0
	for turn: int in [-1, 1]:
		var beside: Vector2i = HexMath.neighbor(own, posmod(direction + turn, HexMath.DIRECTION_COUNT))
		var goes_on_here: bool = map.contains(beside) and map.has_river(own, beside) and layout.height_of(own) <= layout.height_of(beside)
		if goes_on_here:
			continue
		var towards: Vector3 = _ground(beside) - _ground(own)
		variant |= COAST_RIGHT_FLARES if Vector3(towards.x, 0.0, towards.z).dot(piece.basis.x) > 0.0 else COAST_LEFT_FLARES
	return variant


## A strip of beach on every water tile along each of its edges to land, at the foot of the
## land. Four layers, by whether each end of a strip flares or is cut short.
func _add_coast(map: HexMap, visuals: TerrainVisualSet) -> void:
	if visuals.coast_mesh(false, false) == null:
		return
	var transforms: Dictionary[int, Array] = {}
	var hexes: Dictionary[int, Array] = {}
	for hex: Vector2i in map.all_hexes():
		if not map.get_climate(hex).is_water:
			continue
		for direction: int in HexMath.DIRECTION_COUNT:
			if not _is_land(map, HexMath.neighbor(hex, direction)):
				continue
			var piece: Transform3D = _river_transform(hex, HexMath.neighbor(hex, direction), true)
			# An end flares where the tile beside it there is water too: the coast then
			# goes on along that tile.
			var variant: int = 0
			for turn: int in [-1, 1]:
				var beside: Vector2i = HexMath.neighbor(hex, posmod(direction + turn, HexMath.DIRECTION_COUNT))
				if _is_land(map, beside):
					continue
				var towards: Vector3 = _ground(beside) - _ground(hex)
				variant |= COAST_RIGHT_FLARES if Vector3(towards.x, 0.0, towards.z).dot(piece.basis.x) > 0.0 else COAST_LEFT_FLARES
			if not transforms.has(variant):
				transforms[variant] = [] as Array[Transform3D]
				hexes[variant] = [] as Array[Vector2i]
			transforms[variant].append(piece)
			hexes[variant].append(hex)
	for variant: int in transforms:
		var colors: PackedColorArray = PackedColorArray()
		colors.resize(transforms[variant].size())
		colors.fill(Color.WHITE)
		var mesh: Mesh = visuals.coast_mesh(variant & COAST_LEFT_FLARES != 0, variant & COAST_RIGHT_FLARES != 0)
		_add_layer(coast_layer_name(variant), mesh, transforms[variant], colors, hexes[variant])


static func coast_layer_name(variant: int) -> StringName:
	return StringName("%s_%d" % [LAYER_COAST, variant])


func _is_land(map: HexMap, hex: Vector2i) -> bool:
	return map.contains(hex) and not map.get_climate(hex).is_water


## Where the river piece on the edge between two tiles lies. On the edge it lies on the
## higher of the two tiles, where it is seen from above. Beside the edge it lies at the
## foot of the step, on the lower tile and at its height, reaching from the edge into it.
func _river_transform(hex: Vector2i, other: Vector2i, on_lower_tile: bool) -> Transform3D:
	var a: Vector3 = _ground(hex)
	var b: Vector3 = _ground(other)
	if on_lower_tile and b.y < a.y:
		var swap: Vector3 = a
		a = b
		b = swap
	var height: float = a.y if on_lower_tile else maxf(a.y, b.y)
	a.y = height
	b.y = height
	# The edge runs perpendicular to the line between the two tile centres.
	var across: Vector3 = (b - a).normalized()
	var along: Vector3 = Vector3(-across.z, 0, across.x)
	# -across keeps the basis right-handed; a mirrored basis would flip the faces. Its
	# local +z points from the edge into the tile at `a`.
	return Transform3D(Basis(along, Vector3.UP, -across), (a + b) * 0.5)


## A hub on every road tile and a piece from centre to centre between neighbouring road tiles.
func _add_roads(map: HexMap, visuals: TerrainVisualSet) -> void:
	var hub_transforms: Array[Transform3D] = []
	var hub_colors: PackedColorArray = []
	var hub_hexes: Array[Vector2i] = []
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		if not map.has_road(hex):
			continue
		hub_transforms.append(Transform3D(Basis.IDENTITY, _ground(hex)))
		hub_colors.append(Color.WHITE)
		hub_hexes.append(hex)
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if not map.contains(other) or not map.has_road(other):
				continue
			var a: Vector3 = _ground(hex)
			var b: Vector3 = _ground(other)
			var along: Vector3 = (b - a).normalized()
			# x along the road, y up, z = x × y keeps the basis right-handed.
			transforms.append(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), (a + b) * 0.5))
			colors.append(Color.WHITE)
			hexes.append(hex)
	_add_layer(LAYER_ROADS, visuals.road_mesh(), transforms, colors, hexes)
	_add_layer(LAYER_ROAD_HUBS, visuals.road_hub_mesh(), hub_transforms, hub_colors, hub_hexes)


func _add_layer(
	layer_name: StringName, mesh: Mesh, transforms: Array[Transform3D], colors: PackedColorArray,
	hexes: Array[Vector2i]
) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = String(layer_name)
	instance.multimesh = multimesh
	add_child(instance)
	_layers[layer_name] = instance
	var data: LayerData = LayerData.new()
	data.transforms = transforms
	data.colors = colors.duplicate()
	data.base_colors = colors
	data.hexes = hexes
	_layer_data[layer_name] = data
	# A new layer starts undimmed, so the next apply_visibility() must not be skipped.
	_visibility_is_current = false
	# And complete: the next apply_exploration() must hide what is unexplored again.
	_exploration_key = ""


func _mark_tall(layer_name: StringName) -> void:
	if not _tall_layers.has(layer_name):
		_tall_layers.append(layer_name)


## Draws hills, mountains and forest only on tiles `viewer_id` has explored; under the
## clouds they are shrunk to nothing. `reveal_all` draws them everywhere (debug view of the
## whole map). Does nothing if the explored area is the same as last time.
func apply_exploration(state: GameState, viewer_id: int, reveal_all: bool = false) -> void:
	var tiles: ExploredTiles = state.explored.get(viewer_id)
	var key: String = "%d|%s|%d" % [viewer_id, reveal_all, tiles.explored_count() if tiles != null else 0]
	if key == _exploration_key:
		return
	_exploration_key = key
	var hidden: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for layer_name: StringName in _tall_layers:
		var data: LayerData = _layer_data.get(layer_name)
		if data == null:
			continue
		var multimesh: MultiMesh = _layers[layer_name].multimesh
		var count: int = 0
		for i: int in data.hexes.size():
			var shown: bool = reveal_all or FogOfWar.is_explored(state, viewer_id, data.hexes[i])
			multimesh.set_instance_transform(i, data.transforms[i] if shown else hidden)
			count += 0 if shown else 1
		_hidden_counts[layer_name] = count


## How many instances of a layer are hidden because their tile is unexplored (for tests).
func hidden_count(layer_name: StringName) -> int:
	return _hidden_counts.get(layer_name, 0)


## Darkens every instance on a tile that is not in `visible` (ADR 0007: explored but out of
## sight). Does nothing if sight and layers are the same as last time, so it can be called
## after every command.
func apply_visibility(visible: Dictionary[Vector2i, bool], dimming: float) -> void:
	if _visibility_is_current and dimming == _shown_dimming and visible == _shown_visible:
		return
	_shown_visible = visible.duplicate()
	_shown_dimming = dimming
	_visibility_is_current = true
	visibility_pass_count += 1
	var out_of_sight: Color = Color(1.0 - dimming, 1.0 - dimming, 1.0 - dimming, 1.0)
	# The open sea is drawn in the shade of water out of sight. Without any dimming (the
	# debug view of the whole map) a set that can lighten it shows it in full light too.
	if _open_sea != null:
		_open_sea.set_instance_shader_parameter(&"lighten", 1.0 / maxf(1.0 - _open_sea_dimming, 0.01) if dimming == 0.0 else 1.0)
	for layer_name: StringName in _layer_data:
		var data: LayerData = _layer_data[layer_name]
		var multimesh: MultiMesh = _layers[layer_name].multimesh
		for i: int in data.hexes.size():
			var color: Color = data.base_colors[i] if visible.has(data.hexes[i]) else data.base_colors[i] * out_of_sight
			if color != data.colors[i]:
				data.colors[i] = color
				multimesh.set_instance_color(i, color)


func _ground(hex: Vector2i) -> Vector3:
	return layout.to_world(hex)


## A fixed per-tile rotation in 60° steps, so repeated decorations do not look stamped.
## Derived from the coordinates, not from GameRng: purely cosmetic, never part of the game.
func _turned(hex: Vector2i) -> Basis:
	var step: int = posmod(hex.x * 7 + hex.y * 13, HexMath.DIRECTION_COUNT)
	return Basis(Vector3.UP, step * TAU / HexMath.DIRECTION_COUNT)


func _clear() -> void:
	for child: Node in get_children():
		# Already out of the tree, so freeing now is safe and leaves nothing pending.
		remove_child(child)
		child.free()
	_layers.clear()
	_layer_data.clear()
	_tall_layers.clear()
	_hidden_counts.clear()
	_open_sea = null
