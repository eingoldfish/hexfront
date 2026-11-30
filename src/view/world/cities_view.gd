class_name CitiesView
extends Node3D
## Draws every city as a model on its tile and the borders of the territories as coloured
## lines. One node per city is fine: there are a few dozen cities. The borders are one
## MultiMesh. Reads the state only (CLAUDE.md rule 2).
##
## Cities and borders appear once their tile is explored and stay, like terrain (ADR 0007).
## Over the viewer's own cities in unrest stands a warning sign (ADR 0027, H); how other
## players' cities feel is not the viewer's to know.

const BORDERS: StringName = &"Borders"

var _layout: HexLayout
var _visuals: CityVisualSet
var _models: Dictionary[int, MeshInstance3D] = {}
## What each model shows: owner index, capital and visible. Set again only when it changes.
var _model_looks: Dictionary[int, Vector3i] = {}
var _borders: MultiMeshInstance3D
## One entry per drawn piece of border: the tile it belongs to and the direction of the edge.
var _border_edges: Array[Vector3i] = []
## Warning signs by city id, made when a city first needs one.
var _unrest_marks: Dictionary[int, MeshInstance3D] = {}
## What the borders were last built from, to skip the rebuild when nothing changed.
var _shown_key: String = ""
## How often the borders were really rebuilt (for tests).
var border_rebuild_count: int = 0


func setup(layout: HexLayout, visuals: CityVisualSet) -> void:
	_layout = layout
	_visuals = visuals
	_borders = MultiMeshInstance3D.new()
	_borders.name = String(BORDERS)
	_borders.multimesh = MultiMesh.new()
	_borders.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_borders.multimesh.use_colors = true
	_borders.multimesh.mesh = visuals.border_mesh()
	add_child(_borders)


## Brings models and borders in line with `state` as `viewer_id` knows it. Cheap enough to
## call after every command. `reveal_all` shows everything; only the debug view uses it.
func sync(state: GameState, viewer_id: int, reveal_all: bool = false) -> void:
	var alive: Dictionary[int, bool] = {}
	for city: City in state.cities:
		alive[city.id] = true
		if not _models.has(city.id):
			_models[city.id] = _create_model(city)
		var model: MeshInstance3D = _models[city.id]
		var owner_index: int = _player_index(state, city.owner_id)
		var shown: bool = reveal_all or FogOfWar.is_explored(state, viewer_id, city.hex)
		# Big maps have thousands of cities (ADR 0025): only what changed is set again.
		var look: Vector3i = Vector3i(owner_index, 1 if city.is_capital else 0, 1 if shown else 0)
		if _model_looks.get(city.id, Vector3i(-2, -2, -2)) == look:
			continue
		_model_looks[city.id] = look
		model.mesh = _visuals.city_mesh(city.is_capital, owner_index)
		model.material_override = _visuals.city_material(owner_index)
		model.visible = shown
	for city_id: int in _models.keys():
		if not alive.has(city_id):
			_models[city_id].queue_free()
			_models.erase(city_id)
			_model_looks.erase(city_id)
			_unrest_marks.erase(city_id)
	_sync_unrest(state, viewer_id)
	_sync_borders(state, viewer_id, reveal_all)


## True if the warning sign over this city is shown (for tests).
func shows_unrest(city_id: int) -> bool:
	return _unrest_marks.has(city_id) and _unrest_marks[city_id].visible


func _sync_unrest(state: GameState, viewer_id: int) -> void:
	var troubled: Dictionary[int, bool] = {}
	for city: City in state.cities_of(viewer_id):
		if Morale.has_unrest(state, city):
			troubled[city.id] = true
			if not _unrest_marks.has(city.id):
				var mark: MeshInstance3D = MeshInstance3D.new()
				mark.name = "Unrest"
				mark.mesh = _visuals.unrest_mark_mesh()
				_models[city.id].add_child(mark)
				_unrest_marks[city.id] = mark
	for city_id: int in _unrest_marks:
		_unrest_marks[city_id].visible = troubled.has(city_id)


## The model of a city, or null (for tests).
func model(city_id: int) -> MeshInstance3D:
	return _models.get(city_id)


## The drawn pieces of border as (q, r, direction) (readable without a renderer, for tests).
func border_edges() -> Array[Vector3i]:
	return _border_edges.duplicate()


func _create_model(city: City) -> MeshInstance3D:
	var model_node: MeshInstance3D = MeshInstance3D.new()
	model_node.name = "City%d" % city.id
	model_node.position = _layout.to_world(city.hex)
	add_child(model_node)
	return model_node


## A border piece lies on every edge between a tile of a city and a tile that is not that
## city's, drawn on the city's side of the edge.
func _sync_borders(state: GameState, viewer_id: int, reveal_all: bool) -> void:
	var key: String = _border_key(state, viewer_id, reveal_all)
	if key == _shown_key:
		return
	_shown_key = key
	border_rebuild_count += 1
	_border_edges.clear()
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
	for hex: Vector2i in _border_tiles(state, viewer_id, reveal_all, owners):
		if not owners.has(hex) or (not reveal_all and not FogOfWar.is_explored(state, viewer_id, hex)):
			continue
		var city: City = state.find_city(owners[hex])
		var color: Color = _visuals.border_color(_player_index(state, city.owner_id))
		for direction: int in HexMath.DIRECTION_COUNT:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if owners.get(other, -1) == city.id:
				continue
			_border_edges.append(Vector3i(hex.x, hex.y, direction))
			transforms.append(_edge_transform(hex, other))
			colors.append(color)
	var multimesh: MultiMesh = _borders.multimesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])


## The tiles to look at for borders: all territory, or the explored tiles when there are
## fewer of those. On a big map most of the territory is not explored for a long time.
func _border_tiles(state: GameState, viewer_id: int, reveal_all: bool, owners: Dictionary[Vector2i, int]) -> Array:
	var tiles: ExploredTiles = state.explored.get(viewer_id)
	if reveal_all or tiles == null or tiles.explored_count() >= owners.size():
		return owners.keys()
	var result: Array = []
	for index: int in tiles.explored_since(0):
		result.append(state.map.hex_at(index))
	return result


func _edge_transform(hex: Vector2i, other: Vector2i) -> Transform3D:
	var a: Vector3 = _layout.to_world(hex)
	var b: Vector3 = _layout.to_world(other)
	# The edge runs perpendicular to the line between the two tile centres.
	var across: Vector3 = (b - a).normalized()
	var along: Vector3 = Vector3(-across.z, 0, across.x)
	# -across keeps the basis right-handed; a mirrored basis would flip the faces.
	return Transform3D(Basis(along, Vector3.UP, -across), (a + b) * 0.5 - across * _visuals.border_inset())


## Everything the borders depend on: who looks, how much they have explored, and where the
## cities are, how big they are and whose they are.
func _border_key(state: GameState, viewer_id: int, reveal_all: bool) -> String:
	var tiles: ExploredTiles = state.explored.get(viewer_id)
	var parts: PackedStringArray = [str(viewer_id), str(reveal_all), str(tiles.explored_count() if tiles != null else 0)]
	for city: City in state.cities:
		parts.append("%d:%d:%d:%d:%d" % [city.id, city.hex.x, city.hex.y, city.owner_id, city.level])
	return "|".join(parts)


## Index of the owner in GameState.players, or CityVisualSet.NEUTRAL.
static func _player_index(state: GameState, player_id: int) -> int:
	for i: int in state.players.size():
		if state.players[i].id == player_id:
			return i
	return CityVisualSet.NEUTRAL
