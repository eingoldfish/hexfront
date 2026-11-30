class_name BattleFiguresView
extends Node3D
## Draws the figures of a battle: one MultiMesh per kind of troop, so hundreds of figures
## cost a few draw calls (CLAUDE.md, mobile performance). Also the markers under selected
## figures, short puffs of smoke where abilities are used or land, and a ring where called
## guns will land until their shells are down.
##
## The simulation moves figures in steps; between two steps this view glides them from
## where they were to where they are. It reads the simulation and never changes it.

const MAX_PUFFS: int = 64
const PUFF_SECONDS: float = 0.45
const LAYER_SELECTION: StringName = &"Selection"
const LAYER_PUFFS: StringName = &"Puffs"
const LAYER_TARGETS: StringName = &"SupportTargets"

var _sim: BattleSim
var _site_view: BattleSiteView
var _visuals: BattleVisualSet
## Per figure id: its MultiMesh, its instance in it, where it was a step ago, its heading.
var _meshes: Array[MultiMesh] = []
var _instances: PackedInt32Array = []
var _previous: PackedVector2Array = []
var _yaw: PackedFloat32Array = []
var _was_alive: PackedByteArray = []
var _selection_mesh: MultiMesh
var _puff_mesh: MultiMesh
var _target_mesh: MultiMesh
var _puff_age: PackedFloat32Array = []
var _puff_origin: PackedVector3Array = []
var _puff_size: PackedFloat32Array = []
var _next_puff: int = 0
## Instances per unit type id (for tests).
var figure_counts: Dictionary[StringName, int] = {}


## `player_index_of_side` gives the index into GameState.players for attacker and defender.
func setup(sim: BattleSim, site_view: BattleSiteView, visuals: BattleVisualSet, player_index_of_side: Array[int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_sim = sim
	_site_view = site_view
	_visuals = visuals
	figure_counts.clear()
	var count: int = sim.figures.size()
	_meshes.resize(count)
	_instances.resize(count)
	_previous.resize(count)
	_yaw.resize(count)
	_was_alive.resize(count)
	for figure: BattleFigure in sim.figures:
		figure_counts[figure.unit_type.id] = figure_counts.get(figure.unit_type.id, 0) + 1
	var by_type: Dictionary[StringName, MultiMesh] = {}
	var used: Dictionary[StringName, int] = {}
	for figure: BattleFigure in sim.figures:
		var type_id: StringName = figure.unit_type.id
		if not by_type.has(type_id):
			by_type[type_id] = _add_layer(StringName("Figures_%s" % type_id), visuals.figure_mesh(type_id), figure_counts[type_id])
			used[type_id] = 0
		_meshes[figure.id] = by_type[type_id]
		_instances[figure.id] = used[type_id]
		used[type_id] += 1
		by_type[type_id].set_instance_color(_instances[figure.id], visuals.player_color(player_index_of_side[figure.side]))
		_previous[figure.id] = Vector2(figure.position)
		# Everyone starts facing the middle of the site.
		_yaw[figure.id] = _heading(Vector2(figure.position), Vector2.ZERO, 0.0)
		_was_alive[figure.id] = 1
	_selection_mesh = _add_layer(LAYER_SELECTION, visuals.selection_mesh(), count)
	_selection_mesh.visible_instance_count = 0
	_puff_mesh = _add_layer(LAYER_PUFFS, visuals.effect_mesh(), MAX_PUFFS)
	_target_mesh = _add_layer(LAYER_TARGETS, visuals.support_target_mesh(), maxi(sim.supports.size(), 1))
	_target_mesh.visible_instance_count = 0
	_puff_age.resize(MAX_PUFFS)
	_puff_age.fill(PUFF_SECONDS)
	_puff_origin.resize(MAX_PUFFS)
	_puff_size.resize(MAX_PUFFS)
	draw(1.0, 0.0, {})


## Remembers where every figure stands. Call right before each simulation step.
func remember_positions() -> void:
	for figure: BattleFigure in _sim.figures:
		_previous[figure.id] = Vector2(figure.position)


## Starts a puff for every effect of the simulation's last step.
func show_effects(effects: Array[BattleEffect]) -> void:
	for effect: BattleEffect in effects:
		var at: Vector2i = effect.from if effect.kind == BattleEffect.SHOT else effect.to
		var size: float = 0.8 if effect.kind == BattleEffect.SHOT else maxf(effect.radius * BattleSiteView.CM, 0.6)
		_puff_age[_next_puff] = 0.0
		_puff_origin[_next_puff] = BattleSiteView.to_world(at, _site_view.height_at(at) + 1.5)
		_puff_size[_next_puff] = size
		_puff_mesh.set_instance_color(_next_puff, _visuals.effect_color(effect.visual_key))
		_next_puff = (_next_puff + 1) % MAX_PUFFS
	

## Places everything for this frame. `between` (0..1) is how far the frame lies between the
## last two simulation steps; `delta` the time since the last frame; `selected` the ids of
## the selected figures.
func draw(between: float, delta: float, selected: Dictionary[int, bool]) -> void:
	var marked: int = 0
	for figure: BattleFigure in _sim.figures:
		var now: Vector2 = Vector2(figure.position)
		var shown: Vector2 = _previous[figure.id].lerp(now, between)
		var point: Vector2i = Vector2i(shown)
		var origin: Vector3 = BattleSiteView.to_world(point, _site_view.height_at(point))
		origin.x = shown.x * BattleSiteView.CM
		origin.z = shown.y * BattleSiteView.CM
		var mesh: MultiMesh = _meshes[figure.id]
		var instance: int = _instances[figure.id]
		if not figure.is_alive:
			if _was_alive[figure.id] == 1:
				# Fallen figures stay where they fell, flat and darkened.
				_was_alive[figure.id] = 0
				var fallen: Basis = Basis(Vector3.UP, _yaw[figure.id]) * Basis(Vector3.RIGHT, PI * 0.5)
				mesh.set_instance_transform(instance, Transform3D(fallen, origin + Vector3(0, 0.3, 0)))
				mesh.set_instance_color(instance, mesh.get_instance_color(instance).darkened(0.6))
			continue
		_yaw[figure.id] = _heading(_previous[figure.id], _facing_point(figure, now), _yaw[figure.id])
		mesh.set_instance_transform(instance, Transform3D(Basis(Vector3.UP, _yaw[figure.id]), origin))
		if selected.has(figure.id):
			_selection_mesh.set_instance_transform(marked, Transform3D(Basis.IDENTITY, origin))
			_selection_mesh.set_instance_color(marked, _visuals.selection_color())
			marked += 1
	_selection_mesh.visible_instance_count = marked
	_draw_targets()
	_draw_puffs(delta)


## How many target rings of called guns are shown right now (for tests).
func target_count() -> int:
	return _target_mesh.visible_instance_count


func _draw_targets() -> void:
	var shown: int = 0
	for support: BattleSupport in _sim.supports:
		if not support.is_used or _sim.step_count > support.last_landing_step:
			continue
		var point: Vector2i = support.target_point
		var size: float = (_sim.rules.support_scatter_cm + support.blast_radius()) * BattleSiteView.CM
		var origin: Vector3 = BattleSiteView.to_world(point, _site_view.height_at(point))
		_target_mesh.set_instance_transform(shown, Transform3D(Basis.IDENTITY.scaled(Vector3(size, 1.0, size)), origin))
		_target_mesh.set_instance_color(shown, _visuals.support_target_color())
		shown += 1
	_target_mesh.visible_instance_count = shown


## How many figures are marked as selected right now (for tests).
func marked_count() -> int:
	return _selection_mesh.visible_instance_count


func _draw_puffs(delta: float) -> void:
	for i: int in MAX_PUFFS:
		if _puff_age[i] >= PUFF_SECONDS:
			_puff_mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		_puff_age[i] += delta
		var life: float = clampf(_puff_age[i] / PUFF_SECONDS, 0.0, 1.0)
		var grown: float = _puff_size[i] * (0.5 + life)
		_puff_mesh.set_instance_transform(
			i, Transform3D(Basis.IDENTITY.scaled(Vector3(grown, grown * (1.0 - life), grown)), _puff_origin[i] + Vector3(0, life, 0))
		)


## Where a figure looks: at its target if it has one, otherwise where it is going.
func _facing_point(figure: BattleFigure, now: Vector2) -> Vector2:
	var target: BattleFigure = _sim.figure(figure.target_id)
	if target != null and target.is_alive:
		return Vector2(target.position)
	return now


## The yaw that turns a figure (which faces -Z) from `from` towards `to`; `fallback` if the
## two are the same point.
static func _heading(from: Vector2, to: Vector2, fallback: float) -> float:
	var direction: Vector2 = to - from
	if direction.length_squared() < 1.0:
		return fallback
	return atan2(-direction.x, -direction.y)


func _add_layer(layer_name: StringName, mesh: Mesh, count: int) -> MultiMesh:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = layer_name
	instance.multimesh = multimesh
	add_child(instance)
	return multimesh
