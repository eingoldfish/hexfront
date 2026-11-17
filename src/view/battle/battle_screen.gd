class_name BattleScreen
extends Node
## Everything on screen during a battle the player fights: the BattleView, its buttons and
## its input, wired together. The caller starts it with a BattleSetup and gets `closed` once
## the player has seen the result; the outcome is then in `setup.sim` (ADR 0009).

signal closed

const HUD_SCENE: PackedScene = preload("res://src/view/battle/battle_hud.tscn")

var view: BattleView
var hud: BattleHud
var _names: Dictionary[int, String] = {}


func start(setup: BattleSetup, human_side: int, visuals: BattleVisualSet, player_index_by_side: Array[int]) -> void:
	view = BattleView.new()
	view.name = "BattleView"
	add_child(view)
	view.start(setup, human_side, visuals, player_index_by_side)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "BattleUi"
	add_child(layer)
	hud = HUD_SCENE.instantiate()
	layer.add_child(hud)
	var input: BattleInput = BattleInput.new()
	input.name = "BattleInput"
	add_child(input)

	var own: Array[int] = view.own_squad_ids()
	var names: Array[String] = []
	for squad_id: int in own:
		_names[squad_id] = view.sim.find_squad(squad_id).type.display_name
		names.append(_names[squad_id])
	hud.set_squads(own, names)
	hud.set_retreat_available(view.can_retreat())
	hud.set_speed(view.speed)

	input.tapped.connect(view.tap_screen)
	hud.squad_pressed.connect(func(squad_id: int) -> void: view.select([squad_id] as Array[int]))
	hud.all_pressed.connect(view.select_all)
	hud.pause_toggled.connect(view.set_paused)
	hud.speed_pressed.connect(func() -> void: hud.set_speed(view.next_speed()))
	hud.retreat_pressed.connect(view.retreat)
	hud.continue_pressed.connect(func() -> void: closed.emit())
	view.selection_changed.connect(_refresh_hud)
	view.finished.connect(_on_finished)
	# The player starts with everything selected, so the first tap already gives an order.
	view.select_all()


func _process(_delta: float) -> void:
	if view != null and not hud.is_result_shown():
		_refresh_hud()


func _refresh_hud() -> void:
	var alive: Dictionary[int, int] = {}
	for squad_id: int in view.own_squad_ids():
		alive[squad_id] = view.sim.find_squad(squad_id).figures_alive()
	hud.show_squads(view.selected(), alive, _names)


func _on_finished() -> void:
	_refresh_hud()
	hud.show_result(result_text(view.sim, view.human_side))


## The result from the player's side, with the losses of this battle in figures.
static func result_text(sim: BattleSim, human_side: int) -> String:
	var outcome: BattleOutcome = sim.outcome()
	var headline: String = "Sieg!" if outcome.winner_side == human_side else "Niederlage!"
	if outcome.attacker_retreated:
		headline = "Rückzug!" if human_side == BattleSim.ATTACKER else "Angriff abgewehrt!"
	var own_left: int = 0
	var enemy_left: int = 0
	for squad: BattleSquad in sim.squads:
		if squad.side == human_side:
			own_left += squad.figures_alive()
		else:
			enemy_left += squad.figures_alive()
	return "%s\nEigene Figuren übrig: %d · Figuren des Gegners übrig: %d" % [headline, own_left, enemy_left]
