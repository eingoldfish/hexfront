class_name BattleSelection
extends RefCounted
## Which of the player's figures are selected in a battle (ADR 0013, question B). Figures
## can be picked one by one, by troop (a tap on the site), by kind of troop (the bar; kinds
## add up) or all at once. Nothing here knows a troop by name.

signal changed

var _sim: BattleSim
var _side: int = 0
## Selected figure ids.
var _ids: Dictionary[int, bool] = {}


func _init(sim: BattleSim, own_side: int) -> void:
	_sim = sim
	_side = own_side


## Ids of the selected figures that are still alive.
func ids() -> Array[int]:
	var result: Array[int] = []
	for figure: BattleFigure in _sim.living_of(_side):
		if _ids.has(figure.id):
			result.append(figure.id)
	return result


## The selection as a set, for drawing.
func as_set() -> Dictionary[int, bool]:
	return _ids


func is_empty() -> bool:
	return ids().is_empty()


func clear() -> void:
	_replace([] as Array[BattleFigure])


func select_all() -> void:
	_replace(_sim.living_of(_side))


func select_troop(unit_index: int) -> void:
	_replace(_sim.living_of(_side).filter(func(figure: BattleFigure) -> bool: return figure.unit_index == unit_index))


func select_figure(figure_id: int) -> void:
	var figure: BattleFigure = _sim.figure(figure_id)
	if figure != null and figure.is_alive and figure.side == _side:
		_replace([figure] as Array[BattleFigure])


## Adds every living figure of a kind of troop to the selection, or takes them out again
## if they are all in it already. So several kinds can be picked one after the other and
## ordered about together.
func toggle_type(unit_type_id: StringName) -> void:
	var of_kind: Array[BattleFigure] = _of_type(unit_type_id)
	var remove: bool = is_type_selected(unit_type_id)
	for figure: BattleFigure in of_kind:
		if remove:
			_ids.erase(figure.id)
		else:
			_ids[figure.id] = true
	changed.emit()


## True if every living figure of this kind of troop is selected (and there is one).
func is_type_selected(unit_type_id: StringName) -> bool:
	var of_kind: Array[BattleFigure] = _of_type(unit_type_id)
	return not of_kind.is_empty() and of_kind.all(func(figure: BattleFigure) -> bool: return _ids.has(figure.id))


func _of_type(unit_type_id: StringName) -> Array[BattleFigure]:
	return _sim.living_of(_side).filter(func(figure: BattleFigure) -> bool: return figure.unit_type.id == unit_type_id)


## True if exactly the living figures of this troop are selected.
func is_troop_selected(unit_index: int) -> bool:
	var selected: Array[int] = ids()
	var troop: Array[BattleFigure] = _sim.living_of(_side).filter(func(figure: BattleFigure) -> bool: return figure.unit_index == unit_index)
	if troop.is_empty() or troop.size() != selected.size():
		return false
	return troop.all(func(figure: BattleFigure) -> bool: return _ids.has(figure.id))


## A tap on one of the player's own figures: the first tap takes its whole troop, a tap on
## a figure of the troop already selected takes that figure alone.
func tap_figure(figure: BattleFigure) -> void:
	if is_troop_selected(figure.unit_index):
		select_figure(figure.id)
	else:
		select_troop(figure.unit_index)


func _replace(figures: Array[BattleFigure]) -> void:
	_ids.clear()
	for figure: BattleFigure in figures:
		_ids[figure.id] = true
	changed.emit()
