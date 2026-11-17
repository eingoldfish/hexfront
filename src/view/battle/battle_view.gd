class_name BattleView
extends Node3D
## A battle the player fights (ADR 0009): shows the arena and the squads, runs the battle
## simulation in real time and turns taps into orders.
##
## All rules live in BattleSim (ADR 0010). This view only steps it, gives it the player's
## orders and lets the battle AI lead the other side. It never touches the GameState; when
## the battle is over it emits `finished`, and the caller writes the result back.

signal finished
signal selection_changed

## One centimetre of the simulation in metres of the view.
const CM: float = 0.01
## Speeds of the fast-forward button (ADR 0009).
const SPEEDS: Array[int] = [1, 2, 5]
## A tap this close to a squad means the squad, not the ground.
const PICK_RADIUS_CM: int = 320
## How fast figures follow their squad, so steps look like smooth movement.
const FOLLOW_PER_SECOND: float = 12.0
## How long a line of fire or a shell flash stays on screen.
const FIRE_SECONDS: float = 0.12
## Trees stand on the rim of a clump, so squads inside it stay visible.
const TREES_PER_CLUMP: int = 6
const TREE_RIM: float = 0.82

var sim: BattleSim
var human_side: int = BattleSim.ATTACKER
var paused: bool = false
var speed: int = 1

var _visuals: BattleVisualSet
var _camera: BattleCamera
var _selected: Array[int] = []
var _step_debt: float = 0.0
var _announced: bool = false
## Per squad id: the node holding its figures, and the figure nodes themselves.
var _squad_nodes: Dictionary[int, Node3D] = {}
var _figures: Dictionary[int, Array] = {}
var _rings: Dictionary[int, MeshInstance3D] = {}
var _fire_mesh: ImmediateMesh = ImmediateMesh.new()
var _fire_lines: PackedVector3Array = []
var _fire_ages: PackedFloat32Array = []


## Builds the scene for a battle. `player_index_by_side` picks each side's colour.
func start(setup: BattleSetup, playing_side: int, visuals: BattleVisualSet, player_index_by_side: Array[int]) -> void:
	sim = setup.sim
	human_side = playing_side
	_visuals = visuals
	_camera = BattleCamera.new()
	add_child(_camera)
	_camera.frame_arena(Vector2(sim.arena.width, sim.arena.height) * CM)
	_camera.current = true
	_build_arena()
	for squad: BattleSquad in sim.squads:
		_build_squad(squad, visuals.figure_material(player_index_by_side[squad.side]))
	var fire: MeshInstance3D = MeshInstance3D.new()
	fire.name = "Fire"
	fire.mesh = _fire_mesh
	fire.material_override = visuals.fire_material()
	add_child(fire)
	_refresh_figures()


func _process(delta: float) -> void:
	advance(delta)


## Lets `seconds` of real time pass: runs the due simulation steps and moves the figures.
func advance(seconds: float) -> void:
	if sim == null:
		return
	if not paused and not sim.is_over():
		_step_debt += seconds * sim.rules.steps_per_second * speed
		while _step_debt >= 1.0 and not sim.is_over():
			_step_debt -= 1.0
			_step()
	_follow(seconds)
	_age_fire(seconds)
	if sim.is_over() and not _announced:
		_announced = true
		_selected.clear()
		_refresh_rings()
		finished.emit()


## A tap on the screen: a squad of the player's own is selected, an enemy squad is attacked
## by the selection, and anywhere else the selection is sent there. No orders while paused
## (concept decision 1).
func tap_screen(screen_point: Vector2) -> void:
	var ground: Vector3 = _camera.ground_point_at(screen_point)
	tap(Vector2i(roundi(ground.x / CM), roundi(ground.z / CM)))


func tap(point: Vector2i) -> void:
	if paused or sim.is_over():
		return
	var squad: BattleSquad = _squad_near(point)
	if squad != null and squad.side == human_side:
		select([squad.id] as Array[int])
		return
	for squad_id: int in _selected:
		if squad != null:
			sim.order_attack(squad_id, squad.id)
		else:
			sim.order_move(squad_id, point)


## Selects these squads of the player (dead ones are left out).
func select(squad_ids: Array[int]) -> void:
	_selected.clear()
	for squad_id: int in squad_ids:
		var squad: BattleSquad = sim.find_squad(squad_id)
		if squad != null and squad.side == human_side and squad.is_alive():
			_selected.append(squad_id)
	_refresh_rings()
	selection_changed.emit()


func select_all() -> void:
	select(own_squad_ids())


func selected() -> Array[int]:
	return _selected.duplicate()


func own_squad_ids() -> Array[int]:
	var ids: Array[int] = []
	for squad: BattleSquad in sim.squads:
		if squad.side == human_side:
			ids.append(squad.id)
	return ids


func set_paused(value: bool) -> void:
	paused = value


## Switches to the next speed and returns it.
func next_speed() -> int:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	return speed


## The player breaks off the attack (only the attacker can, ADR 0009).
func retreat() -> void:
	if human_side == BattleSim.ATTACKER and not paused:
		sim.retreat_attacker()


func can_retreat() -> bool:
	return human_side == BattleSim.ATTACKER


## Figures shown for a squad right now (for tests: must follow its hit points).
func figures_shown(squad_id: int) -> int:
	var count: int = 0
	for figure: MeshInstance3D in _figures.get(squad_id, []):
		if figure.visible:
			count += 1
	return count


func squad_node(squad_id: int) -> Node3D:
	return _squad_nodes.get(squad_id)


func _step() -> void:
	if sim.steps_done % maxi(sim.rules.ai_think_interval, 1) == 0:
		BattleAi.give_orders(sim, 1 - human_side)
	sim.step()
	for shot: BattleShot in sim.shots:
		_show_shot(shot)
	_refresh_figures()


func _squad_near(point: Vector2i) -> BattleSquad:
	var best: BattleSquad = null
	var best_gap: int = PICK_RADIUS_CM * PICK_RADIUS_CM
	for squad: BattleSquad in sim.squads:
		if not squad.is_alive():
			continue
		var gap: int = BattleMath.distance_squared(squad.position, point)
		if gap <= best_gap:
			best = squad
			best_gap = gap
	return best


func _build_arena() -> void:
	var size: Vector2 = Vector2(sim.arena.width, sim.arena.height) * CM
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = size
	_add_mesh("Ground", ground_mesh, Vector3(size.x * 0.5, 0.0, size.y * 0.5), _visuals.ground_material())
	for hill: Vector3i in sim.arena.hills:
		_add_mesh("Hill", _visuals.hill_mesh(hill.z * CM), Vector3(hill.x * CM, 0.25, hill.y * CM), null)
	for river: Rect2i in sim.arena.rivers:
		var water: PlaneMesh = PlaneMesh.new()
		water.size = Vector2(river.size) * CM
		var middle: Vector2 = (Vector2(river.position) + Vector2(river.size) * 0.5) * CM
		_add_mesh("River", water, Vector3(middle.x, 0.02, middle.y), _visuals.river_material())
	for forest: Vector3i in sim.arena.forests:
		var center: Vector3 = Vector3(forest.x * CM, 0.03, forest.y * CM)
		_add_mesh("Forest", _visuals.forest_mesh(forest.z * CM), center, null)
		for i: int in TREES_PER_CLUMP:
			# Evenly around the clump; cosmetic, so no GameRng.
			var angle: float = TAU * i / TREES_PER_CLUMP
			var reach: float = forest.z * CM * TREE_RIM
			_add_mesh("Tree", _visuals.tree_mesh(), center + Vector3(cos(angle) * reach, 1.2, sin(angle) * reach), null)


func _add_mesh(node_name: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	if material != null:
		node.material_override = material
	add_child(node)
	return node


func _build_squad(squad: BattleSquad, material: Material) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Squad%d" % squad.id
	holder.position = _world(squad.position)
	add_child(holder)
	_squad_nodes[squad.id] = holder
	var places: Array[Vector3] = _visuals.formation(squad.type.figures)
	var figures: Array = []
	for i: int in squad.type.figures:
		var figure: MeshInstance3D = MeshInstance3D.new()
		figure.mesh = _visuals.figure_mesh()
		figure.material_override = material
		figure.position = places[i] + Vector3(0.0, 1.1, 0.0)
		holder.add_child(figure)
		figures.append(figure)
	_figures[squad.id] = figures
	var weapon: Mesh = _visuals.weapon_mesh(squad.type.id)
	if weapon != null:
		var weapon_node: MeshInstance3D = MeshInstance3D.new()
		weapon_node.name = "Weapon"
		weapon_node.mesh = weapon
		weapon_node.position = Vector3(0.0, 0.7, -1.6)
		holder.add_child(weapon_node)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "Selection"
	ring.mesh = _visuals.selection_mesh()
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.visible = false
	holder.add_child(ring)
	_rings[squad.id] = ring


## Shows as many figures per squad as it has left and hides destroyed squads.
func _refresh_figures() -> void:
	for squad: BattleSquad in sim.squads:
		var alive: int = squad.figures_alive()
		var figures: Array = _figures[squad.id]
		for i: int in figures.size():
			(figures[i] as MeshInstance3D).visible = i < alive
		_squad_nodes[squad.id].visible = squad.is_alive()
		if not squad.is_alive() and _selected.has(squad.id):
			_selected.erase(squad.id)
			_refresh_rings()
			selection_changed.emit()


func _refresh_rings() -> void:
	for squad_id: int in _rings:
		_rings[squad_id].visible = _selected.has(squad_id)


func _follow(seconds: float) -> void:
	var weight: float = clampf(seconds * FOLLOW_PER_SECOND * speed, 0.0, 1.0)
	for squad: BattleSquad in sim.squads:
		var holder: Node3D = _squad_nodes[squad.id]
		holder.position = holder.position.lerp(_world(squad.position), weight)


func _show_shot(shot: BattleShot) -> void:
	var height: Vector3 = Vector3(0.0, 1.4, 0.0)
	if shot.blast_radius > 0:
		# A burst of lines from the point of impact.
		var center: Vector3 = _world(shot.to) + Vector3(0.0, 0.3, 0.0)
		for i: int in 8:
			var angle: float = TAU * i / 8.0
			_add_fire_line(center, center + Vector3(cos(angle), 0.0, sin(angle)) * shot.blast_radius * CM)
	else:
		_add_fire_line(_world(shot.from) + height, _world(shot.to) + height)


func _add_fire_line(from: Vector3, to: Vector3) -> void:
	_fire_lines.append(from)
	_fire_lines.append(to)
	_fire_ages.append(0.0)


func _age_fire(seconds: float) -> void:
	var kept_lines: PackedVector3Array = []
	var kept_ages: PackedFloat32Array = []
	for i: int in _fire_ages.size():
		var age: float = _fire_ages[i] + seconds
		if age < FIRE_SECONDS:
			kept_lines.append(_fire_lines[i * 2])
			kept_lines.append(_fire_lines[i * 2 + 1])
			kept_ages.append(age)
	_fire_lines = kept_lines
	_fire_ages = kept_ages
	_fire_mesh.clear_surfaces()
	if _fire_lines.is_empty():
		return
	_fire_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for point: Vector3 in _fire_lines:
		_fire_mesh.surface_add_vertex(point)
	_fire_mesh.surface_end()


static func _world(point: Vector2i) -> Vector3:
	return Vector3(point.x * CM, 0.0, point.y * CM)
