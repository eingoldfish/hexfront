class_name TurnHud
extends Control
## Bottom-right bar: current round and player, "build road" for the selected army and the
## "end turn" button. At the top, a short report after a battle.
## Emits a signal instead of changing the game; main turns it into a command.

signal end_turn_pressed
signal build_road_pressed

@onready var _label: Label = %TurnLabel
@onready var _button: Button = %EndTurnButton
@onready var _build_road_button: Button = %BuildRoadButton
@onready var _report_panel: Control = %ReportPanel
@onready var _report_label: Label = %ReportLabel

## How long a battle report stays on screen.
const REPORT_SECONDS: float = 6.0
## Counts reports, so an older report's timer does not hide a newer one.
var _report_number: int = 0


func _ready() -> void:
	_button.pressed.connect(func() -> void: end_turn_pressed.emit())
	_build_road_button.pressed.connect(func() -> void: build_road_pressed.emit())


## Shows the button only when the selected army may build a road where it stands.
func set_build_road_available(available: bool) -> void:
	_build_road_button.visible = available


func is_build_road_available() -> bool:
	return _build_road_button.visible


## Shows what a battle did to the viewing player for a few seconds. Battles between other
## players are not reported.
func show_battle_report(event: BattleResolvedEvent, viewer_id: int) -> void:
	var text: String = battle_report_text(event, viewer_id)
	if text.is_empty():
		return
	_report_label.text = text
	_report_panel.visible = true
	_report_number += 1
	var number: int = _report_number
	if is_inside_tree():
		get_tree().create_timer(REPORT_SECONDS).timeout.connect(func() -> void:
			if number == _report_number:
				_report_panel.visible = false)


func report_text() -> String:
	return _report_label.text if _report_panel.visible else ""


## The report from the viewer's side; empty if the viewer took no part.
static func battle_report_text(event: BattleResolvedEvent, viewer_id: int) -> String:
	var attacking: bool = event.attacker_owner_id == viewer_id
	if not attacking and event.defender_owner_id != viewer_id:
		return ""
	var own_lost: int = event.attacker_figures_lost if attacking else event.defender_figures_lost
	var enemy_lost: int = event.defender_figures_lost if attacking else event.attacker_figures_lost
	var headline: String = "Sieg!" if event.winner_id == viewer_id else "Niederlage!"
	if event.attacker_retreated:
		headline = "Rückzug!" if attacking else "Angriff abgewehrt!"
	return "%s Eigene Verluste: %d Figuren · Verluste des Gegners: %d Figuren" % [headline, own_lost, enemy_lost]


## Shows the round and whose turn it is; the button only works on the human's turn.
func show_state(state: GameState, human_player_id: int) -> void:
	var player: PlayerState = state.current_player()
	_label.text = "Runde %d · %s" % [state.turn, player.display_name]
	_button.disabled = player.id != human_player_id


func is_end_turn_enabled() -> bool:
	return not _button.disabled
