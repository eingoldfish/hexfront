class_name BattleScreen
extends Node
## A battle the human plays (ADR 0013): runs the simulation at the chosen speed, draws it,
## and turns taps and button presses into selection and orders.
##
## The screen never touches the GameState. It gets the pending battle, plays it out in its
## own BattleSim and hands back the BattleResolvedCommand through `finished`; whoever
## started it submits that command (CLAUDE.md rules 2 and 3).
##
## A battle starts paused. While paused the player can look around and select, but give no
## orders (concept decision 1).
##
## The player's guns beyond the site (ADR 0028, H) are called with their button, then a tap
## on the site picks where the shells land. Like an order, this only works while the battle
## runs.

## The battle is over; `command` carries its result.
signal finished(command: BattleResolvedCommand)

const SPEEDS: Array[int] = [1, 2, 4]
## More steps than this are never run in one frame; a slow device then falls behind the
## clock instead of freezing.
const MAX_STEPS_PER_FRAME: int = 8
## The battle stays on screen this long after it is decided.
const END_SECONDS: float = 1.5
## A tap picks the figure nearest to the finger within this many screen pixels.
const PICK_RADIUS_PX: float = 60.0
const NO_SIDE: int = -1
const NOT_AIMING: int = -1

@export var visuals: BattleVisualSet

var sim: BattleSim
var selection: BattleSelection
var is_paused: bool = true
var _human_side: int = NO_SIDE
var _attacker_owner_id: int = 0
var _speed_index: int = 0
## Simulation steps owed to the clock; the fraction is how far the frame lies between two.
var _step_debt: float = 0.0
var _end_timer: float = 0.0
var _is_reported: bool = false
## Indices into sim.supports of the player's own guns, in the order of their buttons.
var _own_supports: Array[int] = []
## The button whose guns wait for a target, or NOT_AIMING.
var _aiming: int = NOT_AIMING

@onready var _site_view: BattleSiteView = %BattleSite
@onready var _figures_view: BattleFiguresView = %BattleFigures
@onready var _camera: WorldCamera = %BattleCamera
@onready var _input: BattleInput = %BattleInput
@onready var _hud: BattleHud = %BattleHud


func _ready() -> void:
	_input.use_camera(_camera)
	_input.ground_tapped.connect(on_ground_tapped)
	_hud.pause_pressed.connect(toggle_pause)
	_hud.speed_pressed.connect(next_speed)
	_hud.retreat_confirmed.connect(retreat)
	_hud.type_pressed.connect(func(type_id: StringName) -> void: selection.toggle_type(type_id))
	_hud.all_pressed.connect(func() -> void: selection.select_all())
	_hud.clear_pressed.connect(func() -> void: selection.clear())
	_hud.free_pressed.connect(release_selection)
	_hud.support_pressed.connect(aim_support)


## Sets up the state's pending battle for the human player to play.
func start(state: GameState, human_player_id: int) -> void:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	_attacker_owner_id = attacker.owner_id
	_human_side = NO_SIDE
	if attacker.owner_id == human_player_id:
		_human_side = BattleFigure.ATTACKER
	elif defender.owner_id == human_player_id:
		_human_side = BattleFigure.DEFENDER
	sim = BattleSim.from_state(state, human_player_id)
	selection = BattleSelection.new(sim, maxi(_human_side, 0))
	selection.changed.connect(_refresh_hud)
	is_paused = true
	_speed_index = 0
	_step_debt = 0.0
	_end_timer = 0.0
	_is_reported = false
	_site_view.show_site(sim.site, visuals)
	var player_indices: Array[int] = [_player_index(state, attacker.owner_id), _player_index(state, defender.owner_id)]
	_figures_view.setup(sim, _site_view, visuals, player_indices)
	_camera.configure(_site_view.world_radius())
	_camera.set_view_size(_site_view.world_radius() * 0.55)
	_focus_on_own_figures()
	var own_army: Army = attacker if _human_side == BattleFigure.ATTACKER else defender
	_hud.show_army(own_army, state.rules.units, _human_side == BattleFigure.ATTACKER)
	_own_supports.clear()
	_aiming = NOT_AIMING
	for i: int in sim.supports.size():
		if sim.supports[i].side == _human_side and not sim.supports[i].fires_by_itself:
			_own_supports.append(i)
	_hud.show_supports(_own_supports.size())
	_refresh_hud()


func _process(delta: float) -> void:
	advance(delta)


## Lets `seconds` of real time pass: runs the simulation steps that are due and redraws.
func advance(seconds: float) -> void:
	if sim == null:
		return
	if not is_paused and not sim.is_over():
		_step_debt += seconds * SPEEDS[_speed_index] * sim.rules.steps_per_second
		var steps: int = mini(int(_step_debt), MAX_STEPS_PER_FRAME)
		for _step: int in steps:
			_figures_view.remember_positions()
			sim.step()
			_figures_view.show_effects(sim.effects)
			if sim.is_over():
				break
		# Whatever could not be run this frame is dropped: the battle slows down, the
		# picture does not stutter.
		_step_debt = minf(_step_debt - steps, 1.0)
		if steps > 0:
			_refresh_hud()
	_figures_view.draw(clampf(_step_debt, 0.0, 1.0) if not sim.is_over() else 1.0, seconds, selection.as_set())
	if sim.is_over() and not _is_reported:
		_end_timer += seconds
		if _end_timer >= END_SECONDS:
			_is_reported = true
			finished.emit(sim.result_command(_attacker_owner_id))


func speed() -> int:
	return SPEEDS[_speed_index]


func toggle_pause() -> void:
	is_paused = not is_paused
	_aiming = NOT_AIMING
	_refresh_hud()


func next_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEEDS.size()
	_refresh_hud()


## The attacking player breaks off the battle.
func retreat() -> void:
	if _human_side == BattleFigure.ATTACKER and not sim.is_over():
		sim.retreat()
		_refresh_hud()


## Takes back the orders of the selected figures: they act on their own again.
func release_selection() -> void:
	if can_give_orders():
		sim.release(selection.ids())


## The guns behind button `button` wait for the next tap to fire there; pressed again, they
## stop waiting.
func aim_support(button: int) -> void:
	if button == _aiming or button < 0 or button >= _own_supports.size():
		_aiming = NOT_AIMING
	elif can_give_orders() and sim.can_call_support(_own_supports[button]):
		_aiming = button
	_refresh_hud()


func aiming_support() -> int:
	return _aiming


## Orders are taken while the battle runs, not in the pause (concept decision 1).
func can_give_orders() -> bool:
	return not is_paused and not sim.is_over() and _human_side != NO_SIDE


## A tap on the battle site, in its centimetres (ADR 0013, questions B and D):
## - on one of the player's figures: select its troop, or the figure alone if its troop is
##   selected already;
## - on an enemy figure, with a selection: the selection attacks that figure's troop;
## - on the ground, with a selection: the selection goes there.
func on_ground_tapped(point_cm: Vector2i) -> void:
	if sim == null or _human_side == NO_SIDE:
		return
	if _aiming != NOT_AIMING:
		if can_give_orders() and sim.site.is_inside(sim.site.cell_at(point_cm)):
			sim.call_support(_own_supports[_aiming], point_cm)
		_aiming = NOT_AIMING
		_refresh_hud()
		return
	var tapped: BattleFigure = _figure_near(point_cm)
	if tapped != null and tapped.side == _human_side:
		selection.tap_figure(tapped)
		return
	if selection.is_empty() or not can_give_orders():
		return
	if tapped != null:
		sim.give_order(selection.ids(), BattleOrder.attack(tapped.side, tapped.unit_index))
	elif sim.site.is_inside(sim.site.cell_at(point_cm)):
		sim.give_order(selection.ids(), BattleOrder.move_to(point_cm))


## The living figure nearest to a point, if it is within a finger's width of it.
func _figure_near(point_cm: Vector2i) -> BattleFigure:
	var reach: int = _pick_radius_cm()
	var best: BattleFigure = null
	var best_squared: int = reach * reach
	for figure: BattleFigure in sim.figures:
		if not figure.is_alive:
			continue
		var squared: int = BattleSim.distance_squared(figure.position, point_cm)
		if squared <= best_squared:
			best = figure
			best_squared = squared
	return best


## The pick radius on the ground: the same number of pixels at every zoom.
func _pick_radius_cm() -> int:
	var metres_per_pixel: float = _camera.size / maxf(1.0, _camera.get_viewport().get_visible_rect().size.y)
	return int(PICK_RADIUS_PX * metres_per_pixel / BattleSiteView.CM)


func _focus_on_own_figures() -> void:
	var ids: Array[int] = []
	for figure: BattleFigure in sim.living_of(maxi(_human_side, 0)):
		ids.append(figure.id)
	_focus_on(ids)


func _focus_on(figure_ids: Array[int]) -> void:
	if figure_ids.is_empty():
		return
	var sum: Vector2i = Vector2i.ZERO
	for figure_id: int in figure_ids:
		sum += sim.figure(figure_id).position
	_camera.focus_on(BattleSiteView.to_world(sum / figure_ids.size()))


func _refresh_hud() -> void:
	var own_side: int = maxi(_human_side, 0)
	var by_type: Dictionary[StringName, int] = {}
	for figure: BattleFigure in sim.living_of(own_side):
		by_type[figure.unit_type.id] = by_type.get(figure.unit_type.id, 0) + 1
	var selected_types: Array[StringName] = []
	for type_id: StringName in by_type:
		if selection.is_type_selected(type_id):
			selected_types.append(type_id)
	_hud.show_state(by_type, selected_types, is_paused, speed(), _status_text())
	var used: Array[bool] = []
	for index: int in _own_supports:
		used.append(sim.supports[index].is_used)
	_hud.show_support_state(used, _aiming, can_give_orders())


func _status_text() -> String:
	if sim.is_over():
		return "Gefecht entschieden"
	if _aiming != NOT_AIMING:
		return "Tippe auf das Ziel des Beschusses"
	if is_paused and sim.step_count == 0:
		return "Sieh dich um, dann „Weiter“"
	return "Pause – keine Befehle" if is_paused else ""


static func _player_index(state: GameState, player_id: int) -> int:
	for i: int in state.players.size():
		if state.players[i].id == player_id:
			return i
	# Nobody: the militia of a neutral city.
	return BattleVisualSet.NEUTRAL
