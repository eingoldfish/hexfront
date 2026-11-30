class_name WorldInteraction
extends Node
## Turns hex taps of the local human player into army selection, move and attack commands.
##
## Tap an own army to select it: the tiles it can reach light up, and foreign armies it can
## attack are marked in a different colour, so an attack never happens unnoticed (ADR 0012).
## Own armies the selected one can join are marked too; tapping one merges the armies
## (ADR 0020). With set_subset() only some troops of the army are on the move: the lit tiles
## are theirs, and a tap splits them off or lets them change over to another army.
## Tap a lit tile to move there, a marked army or city to attack it. After "fire" (aiming,
## ADR 0028) only the armies the guns can reach are marked; tapping one fires, tapping anything
## else stops aiming. Tap anything else to deselect. The game only changes through commands submitted to
## the session (CLAUDE.md rules 2 and 3); reachability comes from ArmyMovement, the same rules
## the move command validates with, so a highlighted tile is always a legal move.

signal selection_changed(army_id: int)
## A tap that was no order for an army: the player wants to know about this tile.
signal tile_tapped(hex: Vector2i)

const NO_ARMY: int = -1

var _session: GameSession
var _highlight: HexHighlight
var _visuals: ArmyVisualSet
var _human_id: int = 0
var _selected_id: int = NO_ARMY
## Indices of the troops of the selected army that are on the move; empty for all of them.
var _subset: Array[int] = []
## The tile the player last asked about, marked while no army is selected.
var _has_marked_tile: bool = false
var _marked_tile: Vector2i = Vector2i.ZERO
## Debug tool: any army can be selected, also a bot's, and a tap moves it to any free tile
## it could stand on.
var _free_move: bool = false
## The selected army's guns are about to fire: the next tap picks the target.
var _aiming: bool = false


func setup(session: GameSession, highlight: HexHighlight, visuals: ArmyVisualSet, human_player_id: int) -> void:
	_session = session
	_highlight = highlight
	_visuals = visuals
	_human_id = human_player_id


func set_free_move(enabled: bool) -> void:
	_free_move = enabled
	var selected: Army = _session.state.find_army(_selected_id)
	if not enabled and selected != null and selected.owner_id != _human_id:
		_select(NO_ARMY)


func selected_army_id() -> int:
	return _selected_id


## Starts or stops picking a target for the selected army's guns. Only starts if they have
## something to fire at.
func set_aiming(enabled: bool) -> void:
	var selected: Army = _session.state.find_army(_selected_id)
	_aiming = enabled and selected != null and not RangedStrike.targets(_session.state, selected).is_empty()
	refresh()


func is_aiming() -> bool:
	return _aiming


## Puts only these troops of the selected army on the move; an empty list means all again.
func set_subset(indices: Array[int]) -> void:
	_subset = indices.duplicate()
	refresh()


func subset() -> Array[int]:
	return _subset.duplicate()


## The troops a tap would move: the chosen ones, or the whole army.
func _moving_indices(army: Army) -> Array[int]:
	return _subset if not _subset.is_empty() else ArmySplit.all_indices(army)


func on_hex_tapped(hex: Vector2i) -> void:
	if not _is_human_turn():
		_select(NO_ARMY)
		return
	var state: GameState = _session.state
	if _aiming:
		_aiming = false
		var strike: RangedStrikeCommand = RangedStrikeCommand.create(_human_id, _selected_id, hex)
		if strike.validate(state):
			_session.submit(strike)
		refresh()
		return
	var tapped: Army = state.army_at(hex)
	var mover: Army = state.find_army(_selected_id)
	if mover != null and mover.owner_id == _human_id and hex != mover.hex:
		# Splitting off, changing over or merging: chosen troops go anywhere they can, the
		# whole army only onto another own army (to a free tile it simply moves).
		var parting: MoveUnitsCommand = MoveUnitsCommand.create(_human_id, mover.id, _moving_indices(mover), hex)
		if parting.validate(state):
			_subset.clear()
			_session.submit(parting)
			if state.find_army(_selected_id) == null:
				_select(NO_ARMY)
			refresh()
			return
	if not _subset.is_empty():
		# A tap elsewhere ends the choice of troops and counts as an ordinary tap.
		_subset.clear()
	# A second tap on the selected army lets it go and asks about its tile instead: the city
	# or the land it stands on.
	if tapped != null and (tapped.owner_id == _human_id or _free_move) and tapped.id != _selected_id:
		_has_marked_tile = false
		_select(tapped.id)
		return
	var selected: Army = state.find_army(_selected_id) if tapped == null or tapped.id != _selected_id else null
	if selected != null and _free_move:
		var jump: DebugMoveArmyCommand = DebugMoveArmyCommand.create(_human_id, selected.id, hex)
		if jump.validate(state):
			_session.submit(jump)
			refresh()
			return
	# The target of an attack is a foreign army or a foreign city, which may be empty; the
	# command knows which tiles count.
	if selected != null and selected.owner_id == _human_id:
		var attack: AttackArmyCommand = AttackArmyCommand.create(_human_id, selected.id, hex)
		if attack.validate(state):
			_session.submit(attack)
			refresh()
			return
	if selected != null and selected.owner_id == _human_id and ArmyMovement.can_reach(state, selected, hex):
		_session.submit(MoveArmyCommand.create(_human_id, selected.id, hex))
		refresh()
		return
	_has_marked_tile = true
	_marked_tile = hex
	_select(NO_ARMY)
	refresh()
	tile_tapped.emit(hex)


## Lets go of the selected army and of the marked tile, as the close button of a bar does.
func deselect() -> void:
	_has_marked_tile = false
	_select(NO_ARMY)
	refresh()


## Takes the mark off the tile the player asked about.
func clear_marked_tile() -> void:
	_has_marked_tile = false
	refresh()


## Redraws the highlights for the current selection; call after every applied command.
func refresh() -> void:
	var selected: Army = _session.state.find_army(_selected_id)
	if selected == null or not _is_human_turn():
		if _has_marked_tile:
			_highlight.show_hexes({_marked_tile: _visuals.selected_color()} as Dictionary[Vector2i, Color])
		else:
			_highlight.clear()
		return
	var colored: Dictionary[Vector2i, Color] = {}
	if _aiming:
		for hex: Vector2i in RangedStrike.targets(_session.state, selected):
			colored[hex] = _visuals.strike_color()
		colored[selected.hex] = _visuals.selected_color()
		_highlight.show_hexes(colored)
		return
	if not _subset.is_empty() and not ArmySplit.is_selection(selected, _subset):
		# The army changed under the choice (a battle, a merger): the choice is void.
		_subset.clear()
	if not _subset.is_empty():
		for hex: Vector2i in ArmySplit.reachable(_session.state, selected, _subset):
			colored[hex] = _visuals.reachable_color()
	else:
		for hex: Vector2i in ArmyMovement.reachable(_session.state, selected):
			colored[hex] = _visuals.reachable_color()
		if selected.owner_id == _human_id:
			for hex: Vector2i in ArmyMovement.attackable(_session.state, selected):
				colored[hex] = _visuals.attack_color()
	if selected.owner_id == _human_id:
		for hex: Vector2i in ArmySplit.joinable(_session.state, selected, _moving_indices(selected)):
			colored[hex] = _visuals.join_color()
	colored[selected.hex] = _visuals.selected_color()
	_highlight.show_hexes(colored)


func _select(army_id: int) -> void:
	var changed: bool = army_id != _selected_id
	if changed:
		_subset.clear()
		_aiming = false
	_selected_id = army_id
	refresh()
	if changed:
		selection_changed.emit(army_id)


func _is_human_turn() -> bool:
	var state: GameState = _session.state
	return Command.is_turn_of(state, _human_id)
