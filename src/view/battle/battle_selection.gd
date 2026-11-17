class_name BattleSelection
extends RefCounted
## Which of the player's figures are selected in a battle (ADR 0013, question B). Figures
## can be picked one by one, by troop, by kind of troop or all at once; nothing here knows
## a troop by name.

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


func select_type(unit_type_id: StringName) -> void:
	_replace(_sim.living_of(_side).filter(func(figure: BattleFigure) -> bool: return figure.unit_type.id == unit_type_id))


func select_figure(figure_id: int) -> void:
	var figure: BattleFigure = _sim.figure(figure_id)
	if figure != null and figure.is_alive and figure.side == _side:
		_replace([figure] as Array[BattleFigure])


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
