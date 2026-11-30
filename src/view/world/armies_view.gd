class_name ArmiesView
extends Node3D
## Draws every army as a figure on its tile and keeps the figures in sync with the GameState.
## One node per army is fine here: there are a few dozen armies, not thousands of tiles.
## Reads the state only (CLAUDE.md rule 2).

const MOVE_SECONDS: float = 0.25
## Walk timing: each tile takes STEP_SECONDS until the whole walk would exceed
## MAX_WALK_SECONDS; longer walks then speed up instead of taking longer. So 1 tile = 0.25 s,
## 2 tiles = 0.5 s, and anything from 3 tiles on (e.g. a long road trip) = 0.6 s.
const STEP_SECONDS: float = 0.25
const MAX_WALK_SECONDS: float = 0.6

var _layout: HexLayout
var _visuals: ArmyVisualSet
var _figures: Dictionary[int, MeshInstance3D] = {}
var _walking: Dictionary[int, Tween] = {}
## Figures of troops on their way into another army; each goes away when it arrives.
var _joining: Array[MeshInstance3D] = []


func setup(layout: HexLayout, visuals: ArmyVisualSet) -> void:
	_layout = layout
	_visuals = visuals


## Adds, moves and removes figures so they match `state`. Cheap enough to call after every
## command; only figures whose tile changed are animated.
func sync(state: GameState, animate: bool = true) -> void:
	var alive: Dictionary[int, bool] = {}
	for army: Army in state.armies:
		# A militia stands only for its battle and is part of the city, not a figure of its own.
		if army.is_militia:
			continue
		alive[army.id] = true
		var target: Vector3 = _layout.to_world(army.hex)
		if not _figures.has(army.id):
			_figures[army.id] = _create_figure(army, _player_index(state, army.owner_id))
			_figures[army.id].position = target
		elif _figures[army.id].position != target and not _walking.has(army.id):
			_move(_figures[army.id], target, animate)
		# On water an army is drawn as its ship.
		_figures[army.id].mesh = _visuals.ship_mesh() if SeaTravel.is_at_sea(state, army) else _visuals.army_mesh()
		_mark_fired(_figures[army.id], army.fired_in_round == state.turn)
	for army_id: int in _figures.keys():
		if not alive.has(army_id):
			_figures[army_id].queue_free()
			_figures.erase(army_id)


## Puts the figure of an army that was just formed on `hex`, where its troops set out from,
## so its first walk can be played. sync() would only create it where the walk ends.
func appear(state: GameState, army: Army, hex: Vector2i) -> void:
	if _figures.has(army.id) or army.is_militia:
		return
	_figures[army.id] = _create_figure(army, _player_index(state, army.owner_id))
	_figures[army.id].position = _layout.to_world(hex)


## Lets a figure walk its route tile by tile, from centre to centre (a zigzag on the hex grid
## instead of a straight line across tile edges). `route` includes the start tile.
func walk(army_id: int, route: Array[Vector2i]) -> void:
	var figure_node: MeshInstance3D = _figures.get(army_id)
	if figure_node == null or route.size() < 2:
		return
	if _walking.has(army_id):
		_walking[army_id].kill()
	if not is_inside_tree():
		figure_node.position = _layout.to_world(route.back())
		return
	var tween: Tween = create_tween()
	var per_step: float = walk_duration(route.size() - 1) / (route.size() - 1)
	for i: int in range(1, route.size()):
		tween.tween_property(figure_node, "position", _layout.to_world(route[i]), per_step)
	_walking[army_id] = tween
	tween.finished.connect(func() -> void: _walking.erase(army_id))


## Plays the walk of troops that change over to another army of the same player: a figure
## of their own sets out from the tile they left, walks `route` and goes away when it reaches
## the army that takes them in. `on_water` draws it as a ship.
func walk_joining(player_index: int, route: Array[Vector2i], on_water: bool = false) -> void:
	if route.size() < 2 or not is_inside_tree():
		return
	var figure_node: MeshInstance3D = MeshInstance3D.new()
	figure_node.name = "Joining"
	figure_node.mesh = _visuals.ship_mesh() if on_water else _visuals.army_mesh()
	figure_node.material_override = _visuals.army_material(player_index)
	figure_node.position = _layout.to_world(route[0])
	add_child(figure_node, true)
	_joining.append(figure_node)
	var tween: Tween = create_tween()
	var per_step: float = walk_duration(route.size() - 1) / (route.size() - 1)
	for i: int in range(1, route.size()):
		tween.tween_property(figure_node, "position", _layout.to_world(route[i]), per_step)
	tween.finished.connect(func() -> void:
		_joining.erase(figure_node)
		figure_node.queue_free())


## The figures of troops on their way into another army (for tests).
func joining_figures() -> Array[MeshInstance3D]:
	return _joining.duplicate()


## Shows the viewer's own armies always and other armies only while they are in sight
## (ADR 0007: explored land out of sight shows terrain, not troops).
## `reveal_all` shows every army; only the debug view of the whole map uses it.
func apply_visibility(
	state: GameState, viewer_id: int, visible: Dictionary[Vector2i, bool], reveal_all: bool = false
) -> void:
	for army: Army in state.armies:
		var figure_node: MeshInstance3D = _figures.get(army.id)
		if figure_node != null:
			figure_node.visible = reveal_all or army.owner_id == viewer_id or visible.has(army.hex)


## Total duration of a walk over `steps` tiles: proportional at first, then capped.
static func walk_duration(steps: int) -> float:
	return minf(steps * STEP_SECONDS, MAX_WALK_SECONDS)


func is_walking(army_id: int) -> bool:
	return _walking.has(army_id)


## A puff of smoke over a figure whose guns fired this round (ADR 0028, J).
func _mark_fired(figure_node: MeshInstance3D, fired: bool) -> void:
	var mark: MeshInstance3D = figure_node.get_node_or_null(^"FiredMark")
	if mark == null and fired:
		mark = MeshInstance3D.new()
		mark.name = "FiredMark"
		mark.mesh = _visuals.fired_mark_mesh()
		mark.position = Vector3(0.0, _layout.hex_width() * 0.55, 0.0)
		figure_node.add_child(mark)
	if mark != null:
		mark.visible = fired


## True if the figure of the army shows that its guns fired this round (for tests).
func shows_fired(army_id: int) -> bool:
	var figure_node: MeshInstance3D = _figures.get(army_id)
	if figure_node == null:
		return false
	var mark: Node3D = figure_node.get_node_or_null(^"FiredMark")
	return mark != null and mark.visible


## Shells landing on `hex`: a few puffs that swell and vanish. Purely for show.
func show_impacts(hex: Vector2i, count: int) -> void:
	if not is_inside_tree():
		return
	var center: Vector3 = _layout.to_world(hex)
	for i: int in maxi(count, 1):
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.mesh = _visuals.impact_mesh()
		# Spread over the tile without randomness from the game: a fixed pattern.
		var angle: float = TAU * i / maxi(count, 1)
		puff.position = center + Vector3(cos(angle), 0.15, sin(angle)) * _layout.hex_width() * 0.22
		puff.scale = Vector3.ONE * 0.2
		add_child(puff)
		var tween: Tween = create_tween()
		tween.tween_interval(0.12 * i)
		tween.tween_property(puff, "scale", Vector3.ONE * 1.6, 0.35)
		tween.tween_property(puff, "scale", Vector3.ZERO, 0.4)
		tween.tween_callback(puff.queue_free)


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
