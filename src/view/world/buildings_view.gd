class_name BuildingsView
extends Node3D
## Draws the buildings standing on tiles: one MultiMesh per kind of building. Like cities
## they appear once their tile is explored and stay (ADR 0007). Reads the state only.

var _layout: HexLayout
var _visuals: CityVisualSet
var _layers: Dictionary[StringName, MultiMeshInstance3D] = {}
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
	if key == _shown_key:
		return
	_shown_key = key
	rebuild_count += 1
	_shown.clear()
	for hex: Vector2i in state.buildings:
		if reveal_all or FogOfWar.is_explored(state, viewer_id, hex):
			var building_id: StringName = state.buildings[hex]
			if not _shown.has(building_id):
				_shown[building_id] = []
			_shown[building_id].append(hex)
	for building_id: StringName in _layers:
		_layers[building_id].multimesh.instance_count = 0
	for building_id: StringName in _shown:
		var multimesh: MultiMesh = _layer(state.rules.buildings.find(building_id)).multimesh
		var hexes: Array = _shown[building_id]
		multimesh.instance_count = hexes.size()
		for i: int in hexes.size():
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _layout.to_world(hexes[i])))


## The tiles drawn for one kind of building.
func shown(building_id: StringName) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(_shown.get(building_id, []))
	return result


func _layer(type: BuildingType) -> MultiMeshInstance3D:
	if not _layers.has(type.id):
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "Building_%s" % type.id
		instance.multimesh = MultiMesh.new()
		instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		instance.multimesh.mesh = _visuals.building_mesh(type.visual_key)
		add_child(instance)
		_layers[type.id] = instance
	return _layers[type.id]
