class_name BuildingsView
extends Node3D
## Draws the buildings standing on tiles: one MultiMesh per kind of building and level, so
## an upgraded building shows one more house. Like cities they appear once their tile is
## explored and stay (ADR 0007). Reads the state only.

var _layout: HexLayout
var _visuals: CityVisualSet
## Key: building id and drawn level (_layer_key).
var _layers: Dictionary[StringName, MultiMeshInstance3D] = {}
## The level each shown building is drawn at (for tests).
var _drawn_levels: Dictionary[Vector2i, int] = {}
## Tiles drawn per building id (readable without a renderer, for tests).
var _shown: Dictionary[StringName, Array] = {}
var _shown_key: String = ""
## How often the layers were really rebuilt (for tests).
var rebuild_count: int = 0


func setup(layout: HexLayout, visuals: CityVisualSet) -> void:
	_layout = layout
	_visuals = visuals


## Brings the layers in line with `state` as `viewer_id` knows it. Cheap enough to call after
## every command. `reveal_all` shows everything; only the debug view uses it.
func sync(state: GameState, viewer_id: int, reveal_all: bool = false) -> void:
	var tiles: ExploredTiles = state.explored.get(viewer_id)
	var key: String = "%d|%s|%d|%d" % [viewer_id, reveal_all, tiles.explored_count() if tiles != null else 0, state.buildings.hash()]
	key += "|%d" % state.building_levels.hash()
	if key == _shown_key:
		return
	_shown_key = key
	rebuild_count += 1
	_shown.clear()
	_drawn_levels.clear()
	var by_layer: Dictionary[StringName, Array] = {}
	for hex: Vector2i in state.buildings:
		if reveal_all or FogOfWar.is_explored(state, viewer_id, hex):
			var building_id: StringName = state.buildings[hex]
			if not _shown.has(building_id):
				_shown[building_id] = []
			_shown[building_id].append(hex)
			var level: int = clampi(state.building_level(hex), 1, _visuals.max_drawn_building_level())
			_drawn_levels[hex] = level
			var layer_key: StringName = _layer_key(building_id, level)
			if not by_layer.has(layer_key):
				by_layer[layer_key] = []
				_layer(state.rules.buildings.find(building_id), level)
			by_layer[layer_key].append(hex)
	for layer_key: StringName in _layers:
		var hexes: Array = by_layer.get(layer_key, [])
		var multimesh: MultiMesh = _layers[layer_key].multimesh
		multimesh.instance_count = hexes.size()
		for i: int in hexes.size():
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _layout.to_world(hexes[i])))


## The level the building on `hex` is drawn at, 0 if none is shown there.
func drawn_level(hex: Vector2i) -> int:
	return _drawn_levels.get(hex, 0)


## The tiles drawn for one kind of building.
func shown(building_id: StringName) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(_shown.get(building_id, []))
	return result


static func _layer_key(building_id: StringName, level: int) -> StringName:
	return StringName("%s|%d" % [building_id, level])


func _layer(type: BuildingType, level: int) -> MultiMeshInstance3D:
	var key: StringName = _layer_key(type.id, level)
	if not _layers.has(key):
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "Building_%s_%d" % [type.id, level]
		instance.multimesh = MultiMesh.new()
		instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		instance.multimesh.mesh = _visuals.building_mesh(type.visual_key, level)
		add_child(instance)
		_layers[key] = instance
	return _layers[key]
