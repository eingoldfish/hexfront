class_name MatchEndDialog
extends Control
## Shown when the match is over (ADR 0023): victory if the local player won, defeat if they
## are out or somebody else won. One button leads back to the main menu.
##
## Emits a signal instead of doing anything itself; main decides what a new match means.

signal new_match_pressed

var _title: Label
var _text: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Covers the map: the match is over, nothing on it can be ordered any more.
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.panel()
	style.bg_color.a = 1.0
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 40)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_text = Label.new()
	_text.add_theme_font_size_override(&"font_size", 24)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_text)
	var again: Button = Button.new()
	again.text = "Zum Hauptmenü"
	again.custom_minimum_size = Vector2(420, 80)
	again.add_theme_font_size_override(&"font_size", 26)
	again.pressed.connect(func() -> void: new_match_pressed.emit())
	column.add_child(again)
	visible = false


## Opens if the match is over; stays shut while it goes on.
func show_for(state: GameState, player_id: int) -> void:
	if not state.is_over:
		return
	_title.text = title_text(state, player_id)
	_text.text = reason_text(state, player_id)
	visible = true


func is_open() -> bool:
	return visible


func title() -> String:
	return _title.text


func text() -> String:
	return _text.text


static func title_text(state: GameState, player_id: int) -> String:
	return "Sieg" if state.winner_id == player_id else "Niederlage"


## One line on why the match ended, in the words of its mode.
static func reason_text(state: GameState, player_id: int) -> String:
	var rounds: String = "Runde %d" % state.turn
	if state.winner_id == player_id:
		if state.game_mode == GameMode.DOMINANCE:
			return "Du hast alle Städte deiner Gegner eingenommen. · %s" % rounds
		return "Du hältst die Hauptstädte aller Gegner. · %s" % rounds
	var winner: PlayerState = state.find_player(state.winner_id)
	if winner != null:
		return "%s hat die Partie gewonnen. · %s" % [winner.display_name, rounds]
	return "Du hast deine letzte Stadt verloren. · %s" % rounds
