class_name WorldMapView
extends Node3D
## Draws a HexMap: one MultiMeshInstance3D per layer (tiles, each relief, forest, rivers),
## so the whole map costs a handful of draw calls regardless of its size (CLAUDE.md, mobile
## performance). Reads the map only; it never changes it (CLAUDE.md rule 2).

const LAYER_TILES: StringName = &"Tiles"
const LAYER_FOREST: StringName = &"Forest"
const LAYER_RIVERS: StringName = &"Rivers"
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
## What apply_exploration() last drew: for whom, whether everything, and how many tiles were
## explored then. Only tiles explored since are looked at again; big maps have 128,000.
var _explored_viewer: int = -1
var _explored_reveal_all: bool = false
var _explored_count: int = -1
var _exploration_is_current: bool = false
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
	var _by_hex: Dictionary[Vector2i, PackedInt32Array] = {}
	var _by_hex_built: bool = false

	## The instances standing on `hex`. Looked up when only a few tiles change, instead of
	## going over every instance.
	func instances_on(hex: Vector2i) -> PackedInt32Array:
		if not _by_hex_built:
			_by_hex_built = true
			for i: int in hexes.size():
				if not _by_hex.has(hexes[i]):
					_by_hex[hexes[i]] = PackedInt32Array()
				_by_hex[hexes[i]].append(i)
		return _by_hex.get(hex, PackedInt32Array())


## Rebuilds every layer for `map`. Called once per match, not per frame.
func show_map(map: HexMap, visuals: TerrainVisualSet) -> void:
	_clear()
	_add_base(map, visuals)
	_add_tiles(map, visuals)
	for relief: TerrainRelief in map.catalog.reliefs:
		_add_relief(map, visuals, relief.id)
	_add_forest(map, visuals)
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
	_drop_layers([LAYER_FOREST])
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
	base.position = Vector3(0.0, BASE_DROP, 0.0)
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
	sea.position = Vector3(0.0, visuals.tile_offset(edge_climate) - OPEN_SEA_DROP, 0.0)
	add_child(sea)


func _add_tiles(map: HexMap, visuals: TerrainVisualSet) -> void:
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		var climate: TerrainClimate = map.get_climate(hex)
		transforms.append(Transform3D(Basis.IDENTITY, _ground(hex) + Vector3(0, visuals.tile_offset(climate), 0)))
		colors.append(visuals.tile_color(climate.id, _zone_id(map, hex)))
		hexes.append(hex)
	_add_layer(LAYER_TILES, visuals.tile_mesh(), transforms, colors, hexes)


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
			colors.append(visuals.relief_color(relief_id, map.get_climate(hex).id, _zone_id(map, hex)))
			hexes.append(hex)
	_add_layer(relief_id, mesh, transforms, colors, hexes)
	_mark_tall(relief_id)


static func _zone_id(map: HexMap, hex: Vector2i) -> StringName:
	var zone: TerrainZone = map.get_zone(hex)
	return zone.id if zone != null else &""


func _add_forest(map: HexMap, visuals: TerrainVisualSet) -> void:
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		if map.has_forest(hex):
			transforms.append(Transform3D(_turned(hex), _ground(hex)))
			colors.append(visuals.forest_tint(_zone_id(map, hex)))
			hexes.append(hex)
	_add_layer(LAYER_FOREST, visuals.forest_mesh(), transforms, colors, hexes)
	_mark_tall(LAYER_FOREST)


## One strip per river edge, lying on the shared edge of the two tiles.
func _add_rivers(map: HexMap, visuals: TerrainVisualSet) -> void:
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if not map.contains(other) or not map.has_river(hex, other):
				continue
			var a: Vector3 = _ground(hex)
			var b: Vector3 = _ground(other)
			# The edge runs perpendicular to the line between the two tile centres.
			var across: Vector3 = (b - a).normalized()
			var along: Vector3 = Vector3(-across.z, 0, across.x)
			# -across keeps the basis right-handed; a mirrored basis would flip the faces.
			transforms.append(Transform3D(Basis(along, Vector3.UP, -across), (a + b) * 0.5))
			colors.append(Color.WHITE)
			hexes.append(hex)
	_add_layer(LAYER_RIVERS, visuals.river_mesh(), transforms, colors, hexes)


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
	_exploration_is_current = false


func _mark_tall(layer_name: StringName) -> void:
	if not _tall_layers.has(layer_name):
		_tall_layers.append(layer_name)


## Draws hills, mountains and forest only on tiles `viewer_id` has explored; under the
## clouds they are shrunk to nothing. `reveal_all` draws them everywhere (debug view of the
## whole map). Does nothing if the explored area is the same as last time.
func apply_exploration(state: GameState, viewer_id: int, reveal_all: bool = false) -> void:
	var tiles: ExploredTiles = state.explored.get(viewer_id)
	var count: int = tiles.explored_count() if tiles != null else 0
	var same_view: bool = _exploration_is_current and viewer_id == _explored_viewer and reveal_all == _explored_reveal_all
	if same_view and count == _explored_count:
		return
	if same_view and not reveal_all and tiles != null and count > _explored_count:
		_show_newly_explored(state, tiles.explored_since(_explored_count))
	else:
		_apply_exploration_everywhere(state, viewer_id, reveal_all)
	_explored_viewer = viewer_id
	_explored_reveal_all = reveal_all
	_explored_count = count
	_exploration_is_current = true


func _apply_exploration_everywhere(state: GameState, viewer_id: int, reveal_all: bool) -> void:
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


func _show_newly_explored(state: GameState, newly_explored: PackedInt32Array) -> void:
	for layer_name: StringName in _tall_layers:
		var data: LayerData = _layer_data.get(layer_name)
		if data == null:
			continue
		var multimesh: MultiMesh = _layers[layer_name].multimesh
		for index: int in newly_explored:
			for i: int in data.instances_on(state.map.hex_at(index)):
				multimesh.set_instance_transform(i, data.transforms[i])
				_hidden_counts[layer_name] -= 1


## How many instances of a layer are hidden because their tile is unexplored (for tests).
func hidden_count(layer_name: StringName) -> int:
	return _hidden_counts.get(layer_name, 0)


## Darkens every instance on a tile that is not in `visible` (ADR 0007: explored but out of
## sight). Does nothing if sight and layers are the same as last time, so it can be called
## after every command.
func apply_visibility(visible: Dictionary[Vector2i, bool], dimming: float) -> void:
	var same_dimming: bool = _visibility_is_current and dimming == _shown_dimming
	if same_dimming and visible == _shown_visible:
		return
	visibility_pass_count += 1
	var out_of_sight: Color = Color(1.0 - dimming, 1.0 - dimming, 1.0 - dimming, 1.0)
	if same_dimming:
		# Only the tiles that came into sight or left it; a big map has 128,000 tiles.
		var changed: Array[Vector2i] = []
		for hex: Vector2i in visible:
			if not _shown_visible.has(hex):
				changed.append(hex)
		for hex: Vector2i in _shown_visible:
			if not visible.has(hex):
				changed.append(hex)
		for layer_name: StringName in _layer_data:
			var data: LayerData = _layer_data[layer_name]
			for hex: Vector2i in changed:
				for i: int in data.instances_on(hex):
					_dim(layer_name, data, i, visible, out_of_sight)
	else:
		for layer_name: StringName in _layer_data:
			var data: LayerData = _layer_data[layer_name]
			for i: int in data.hexes.size():
				_dim(layer_name, data, i, visible, out_of_sight)
	_shown_visible = visible.duplicate()
	_shown_dimming = dimming
	_visibility_is_current = true


func _dim(layer_name: StringName, data: LayerData, i: int, visible: Dictionary[Vector2i, bool], out_of_sight: Color) -> void:
	var color: Color = data.base_colors[i] if visible.has(data.hexes[i]) else data.base_colors[i] * out_of_sight
	if color != data.colors[i]:
		data.colors[i] = color
		_layers[layer_name].multimesh.set_instance_color(i, color)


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
