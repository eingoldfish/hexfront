class_name CitiesView
extends Node3D
## Draws every city as a model on its tile and the borders of the territories as low walls
## of stripes in the owner's colour, standing on the tiles at their drawn height. One node per
## city is fine: there are a few dozen cities. The borders are one MultiMesh. Reads the state only (CLAUDE.md rule 2).
##
## Cities and borders appear once their tile is explored and stay, like terrain (ADR 0007).

const BORDERS: StringName = &"Borders"
## Two neighbouring edges of a hexagon meet at 120 degrees: a line set in from the edges by
## d meets its neighbour d * tan(30 degrees) before the corner.
const CORNER_REACH: float = 0.5773502691896257

var _layout: HexLayout
var _visuals: CityVisualSet
var _models: Dictionary[int, MeshInstance3D] = {}
var _borders: MultiMeshInstance3D
## One entry per drawn piece of border: the tile it belongs to and the direction of the edge.
var _border_edges: Array[Vector3i] = []
## Where each of those pieces lies (a MultiMesh cannot be read back without a renderer).
var _border_transforms: Array[Transform3D] = []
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
	# Markings are no things in the world: they cast no shadow.
	_borders.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		model.mesh = _visuals.city_mesh(city.is_capital, owner_index)
		model.material_override = _visuals.city_material(owner_index)
		model.visible = reveal_all or FogOfWar.is_explored(state, viewer_id, city.hex)
	for city_id: int in _models.keys():
		if not alive.has(city_id):
			_models[city_id].queue_free()
			_models.erase(city_id)
	_sync_borders(state, viewer_id, reveal_all)


## The model of a city, or null (for tests).
func model(city_id: int) -> MeshInstance3D:
	return _models.get(city_id)


## The drawn pieces of border as (q, r, direction) (readable without a renderer, for tests).
func border_edges() -> Array[Vector3i]:
	return _border_edges.duplicate()


## Where the drawn pieces of border lie, in the order of border_edges() (for tests).
func border_transforms() -> Array[Transform3D]:
	return _border_transforms.duplicate()


func _create_model(city: City) -> MeshInstance3D:
	var model_node: MeshInstance3D = MeshInstance3D.new()
	model_node.name = "City%d" % city.id
	model_node.position = _layout.to_world(city.hex)
	add_child(model_node)
	return model_node


## A border piece lies on every edge between a tile of a player's city and a tile that is
## not that city's, drawn on the city's side of the edge. Neutral cities have none.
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
	for hex: Vector2i in owners:
		if not reveal_all and not FogOfWar.is_explored(state, viewer_id, hex):
			continue
		var city: City = state.find_city(owners[hex])
		# Villages and other cities nobody holds have a territory but show no border.
		if city.is_neutral():
			continue
		var color: Color = _visuals.border_color(_player_index(state, city.owner_id))
		for direction: int in HexMath.DIRECTION_COUNT:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if owners.get(other, -1) == city.id:
				continue
			_border_edges.append(Vector3i(hex.x, hex.y, direction))
			transforms.append(_edge_transform(hex, direction, owners))
			colors.append(color)
	_border_transforms = transforms
	var multimesh: MultiMesh = _borders.multimesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])


## A border piece stands on its own tile, at that tile's drawn height, just inside the edge
## in `direction`. Tiles stand at different heights, so the two sides of a shared edge are
## two pieces on two levels. Its ends reach exactly to the next piece of the same border,
## so the border is one unbroken line around the territory.
func _edge_transform(hex: Vector2i, direction: int, owners: Dictionary[Vector2i, int]) -> Transform3D:
	var across: Vector3 = _across(hex, direction)
	var along: Vector3 = Vector3(-across.z, 0, across.x)
	var inset: float = _visuals.border_inset()
	var middle: Vector3 = _layout.to_world(hex) + across * (_layout.hex_width() * 0.5 - inset)
	# How far each end is moved along the edge: positive makes the piece longer.
	var ends: Vector2 = Vector2.ZERO
	for turn: int in [-1, 1]:
		var next_direction: int = posmod(direction + turn, HexMath.DIRECTION_COUNT)
		var next_across: Vector3 = _across(hex, next_direction)
		# Around the corner the border either goes on along this tile's next edge (the two
		# pieces meet a little before the corner) or along the neighbouring tile of the
		# same territory (they meet a little past it).
		var stays_on_this_tile: bool = owners.get(HexMath.neighbor(hex, next_direction), -1) != owners[hex]
		var reach: float = inset * CORNER_REACH * (-1.0 if stays_on_this_tile else 1.0)
		if next_across.dot(along) > 0.0:
			ends.y = reach
		else:
			ends.x = reach
	var length: float = _layout.size + ends.x + ends.y
	middle += along * (ends.y - ends.x) * 0.5
	# -across keeps the basis right-handed; a mirrored basis would flip the faces.
	return Transform3D(Basis(along * (length / _layout.size), Vector3.UP, -across), middle)


## Unit vector on the ground from a tile's centre towards its neighbour in `direction`.
func _across(hex: Vector2i, direction: int) -> Vector3:
	var a: Vector3 = _layout.to_world(hex)
	var b: Vector3 = _layout.to_world(HexMath.neighbor(hex, direction))
	return Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()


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
