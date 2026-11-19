class_name BattleDialog
extends Control
## Covers the world map while a battle the human takes part in is open (ADR 0012): first the
## choice between playing and computing, then the result.
##
## It only shows and asks. The choice goes out as a signal and main turns it into the
## command; the dialog never changes the game (CLAUDE.md rule 2). While it is open it
## swallows all touches, so nothing on the map can be tapped.

## The player wants to fight the battle themselves.
signal play_chosen
## The player wants the battle computed.
signal compute_chosen
## The player has read the result.
signal closed

@onready var _title: Label = %BattleTitle
@onready var _attacker: Label = %AttackerLabel
@onready var _defender: Label = %DefenderLabel
@onready var _result: Label = %ResultLabel
@onready var _play_button: Button = %PlayButton
@onready var _compute_button: Button = %ComputeButton
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_play_button.pressed.connect(func() -> void: play_chosen.emit())
	_compute_button.pressed.connect(func() -> void: compute_chosen.emit())
	_continue_button.pressed.connect(_close)


func is_open() -> bool:
	return visible


## Asks how the state's pending battle is to be fought.
func show_choice(state: GameState, human_player_id: int) -> void:
	var battle: PendingBattle = state.pending_battle
	var attacker: Army = state.find_army(battle.attacker_army_id)
	var defender: Army = state.find_army(battle.defender_army_id)
	_title.text = "Du greifst an" if attacker.owner_id == human_player_id else "Du wirst angegriffen"
	_attacker.text = "Angreifer: %s\n%s" % [_player_name(state, attacker.owner_id), army_summary(attacker, state.rules.units)]
	_defender.text = "Verteidiger: %s\n%s" % [defender_name(state, defender), army_summary(defender, state.rules.units)]
	_show_page(true)
	# A battle at sea is always computed (ADR 0022); who loses goes down with the ship.
	if SeaTravel.is_water(state, battle.hex):
		_title.text = "Seegefecht: " + _title.text
		_play_button.visible = false


## Shows how a battle ended, from the human's point of view.
func show_result(event: BattleResolvedEvent, human_player_id: int) -> void:
	var human_attacked: bool = event.attacker_owner_id == human_player_id
	_title.text = result_title(event.outcome, human_attacked)
	var own_lost: int = event.attacker_figures_lost if human_attacked else event.defender_figures_lost
	var enemy_lost: int = event.defender_figures_lost if human_attacked else event.attacker_figures_lost
	_result.text = "Eigene Verluste: %d Figuren\nVerluste des Gegners: %d Figuren" % [own_lost, enemy_lost]
	if event.captured_city_id != BattleResolvedEvent.NO_CITY:
		_result.text += "\n" + ("Die Stadt ist eingenommen." if human_attacked else "Die Stadt ist verloren.")
	_show_page(false)


## Who defends: the owner, and for a militia that it is the city that fights.
static func defender_name(state: GameState, defender: Army) -> String:
	var player: PlayerState = state.find_player(defender.owner_id)
	if not defender.is_militia:
		return player.display_name if player != null else "?"
	return "Stadt von %s" % player.display_name if player != null else "Neutrale Stadt"


## One line listing an army's troops with their figures, e.g. "Infanterie 8 · Kavallerie 5".
static func army_summary(army: Army, units: UnitCatalog) -> String:
	var parts: PackedStringArray = []
	for unit: Unit in army.units:
		parts.append("%s %d" % [units.find(unit.type_id).display_name, unit.figures])
	return " · ".join(parts)


static func result_title(outcome: StringName, human_attacked: bool) -> String:
	match outcome:
		BattleOutcome.ATTACKER_WON:
			return "Sieg" if human_attacked else "Niederlage"
		BattleOutcome.DEFENDER_WON:
			return "Niederlage" if human_attacked else "Sieg"
		BattleOutcome.ATTACKER_RETREATED:
			return "Rückzug" if human_attacked else "Angriff abgewehrt"
	return "Gefecht beendet"


func _show_page(is_choice: bool) -> void:
	_attacker.visible = is_choice
	_defender.visible = is_choice
	_play_button.visible = is_choice
	_compute_button.visible = is_choice
	_result.visible = not is_choice
	_continue_button.visible = not is_choice
	visible = true


## Makes room for the battle screen. The dialog comes back with the result.
func hide_for_battle() -> void:
	visible = false


func _close() -> void:
	visible = false
	closed.emit()


static func _player_name(state: GameState, player_id: int) -> String:
	var player: PlayerState = state.find_player(player_id)
	return player.display_name if player != null else "?"
