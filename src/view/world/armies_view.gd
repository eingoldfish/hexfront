class_name ArmiesView
extends Node3D
## Draws every army as a figure on its tile and keeps the figures in sync with the GameState.
## One node per army is fine here: there are a few dozen armies, not thousands of tiles.
## Reads the state only (CLAUDE.md rule 2).

const MOVE_SECONDS: float = 0.25

var _layout: HexLayout
var _visuals: ArmyVisualSet
var _figures: Dictionary[int, MeshInstance3D] = {}


func setup(layout: HexLayout, visuals: ArmyVisualSet) -> void:
	_layout = layout
	_visuals = visuals


## Adds, moves and removes figures so they match `state`. Cheap enough to call after every
## command; only figures whose tile changed are animated.
func sync(state: GameState, animate: bool = true) -> void:
	var alive: Dictionary[int, bool] = {}
	for army: Army in state.armies:
		alive[army.id] = true
		var target: Vector3 = _layout.to_world(army.hex)
		if not _figures.has(army.id):
			_figures[army.id] = _create_figure(army, _player_index(state, army.owner_id))
			_figures[army.id].position = target
		elif _figures[army.id].position != target:
			_move(_figures[army.id], target, animate)
	for army_id: int in _figures.keys():
		if not alive.has(army_id):
			_figures[army_id].queue_free()
			_figures.erase(army_id)


## The figure of an army, or null. Used by tests and later by selection effects.
func figure(army_id: int) -> MeshInstance3D:
	return _figures.get(army_id)


func _create_figure(army: Army, player_index: int) -> MeshInstance3D:
	var figure_node: MeshInstance3D = MeshInstance3D.new()
	figure_node.name = "Army%d" % army.id
	figure_node.mesh = _visuals.army_mesh()
	figure_node.material_override = _visuals.army_material(player_index)
	add_child(figure_node)
	return figure_node


func _move(figure_node: MeshInstance3D, target: Vector3, animate: bool) -> void:
	if not animate or not is_inside_tree():
		figure_node.position = target
		return
	var tween: Tween = create_tween()
	tween.tween_property(figure_node, "position", target, MOVE_SECONDS).set_trans(Tween.TRANS_SINE)


static func _player_index(state: GameState, player_id: int) -> int:
	for i: int in state.players.size():
		if state.players[i].id == player_id:
			return i
	return 0
