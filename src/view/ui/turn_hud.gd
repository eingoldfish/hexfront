class_name TurnHud
extends Control
## The bar at the bottom centre of the world map. It grows to both sides with its buttons.
##
## - Nothing selected: the way to the tech tree and "end turn".
## - An own army selected: its troops as buttons, "build road" and "refill" where possible,
##   "disband" and "close". Tapping troops chooses them: a tap on a tile next to the army
##   then splits them off. "End turn" is gone until the army is let go.
##
## Emits signals instead of changing the game; main turns them into commands.

signal end_turn_pressed
signal build_road_pressed
signal refill_pressed
## The player wants the selected army's guns to fire: pick a target next (ADR 0028).
signal strike_pressed
signal research_pressed
## The player chose other troops of the shown army; empty means the whole army moves.
signal subset_changed(unit_indices: Array[int])
signal disband_chosen(army_id: int, unit_indices: Array[int])
## The player closed the army's bar.
signal deselect_pressed

const STRIKE_TEXT: String = "Beschießen"
## How long a notice stays before it fades, and how far below the top of the screen it sits
## (under the resource bar).
const NOTICE_SECONDS: float = 2.5
const NOTICE_TOP: float = 120.0
const NO_ARMY: int = -1
## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
const DISBAND_TEXT: String = "Auflösen"
const DISBAND_CONFIRM_TEXT: String = "Wirklich auflösen?"
const ARMY_TITLE: String = "Armee · Truppen antippen, dann ein Feld daneben, um sie abzutrennen"

var _army_id: int = NO_ARMY
var _is_disband_armed: bool = false

@onready var _bar: Control = $Margin
@onready var _button: Button = %EndTurnButton
@onready var _research_button: Button = %ResearchButton
@onready var _build_road_button: Button = %BuildRoadButton
@onready var _refill_button: Button = %RefillButton
@onready var _strike_button: Button = %StrikeButton
var _notice: PanelContainer
var _notice_label: Label
var _notice_tween: Tween
@onready var _disband_button: Button = %DisbandButton
@onready var _close_button: Button = %CloseButton
@onready var _army_title: Label = %ArmyTitle
@onready var _units: HBoxContainer = %Units


func _ready() -> void:
	_button.pressed.connect(func() -> void: end_turn_pressed.emit())
	_research_button.pressed.connect(func() -> void: research_pressed.emit())
	_build_road_button.pressed.connect(func() -> void: build_road_pressed.emit())
	_refill_button.pressed.connect(func() -> void: refill_pressed.emit())
	_strike_button.pressed.connect(func() -> void: strike_pressed.emit())
	_build_notice()
	_disband_button.pressed.connect(_on_disband_pressed)
	_close_button.pressed.connect(func() -> void: deselect_pressed.emit())
	_army_title.text = ARMY_TITLE


## Shows or hides the whole bar; hidden while the bar of a tile or city takes its place.
func set_bar_shown(shown: bool) -> void:
	_bar.visible = shown


func is_bar_shown() -> bool:
	return _bar.visible


## Shows the button only when the selected army may build a road where it stands.
func set_build_road_available(available: bool) -> void:
	_build_road_button.visible = available


func is_build_road_available() -> bool:
	return _build_road_button.visible


## Shows "Auffüllen" with its price while the selected army can be refilled where it stands;
## disabled if the player cannot pay.
func set_refill(available: bool, price: String = "", affordable: bool = true) -> void:
	_refill_button.visible = available
	_refill_button.text = "Auffüllen" if price == "" else "Auffüllen · %s" % price
	_refill_button.disabled = not affordable


## A short message near the top of the screen that goes away by itself, e.g. what a strike
## did (ADR 0028, J).
func show_notice(text: String) -> void:
	_notice_label.text = text
	_set_notice_shown(true)
	_notice.modulate.a = 1.0
	if _notice_tween != null:
		_notice_tween.kill()
	if not is_inside_tree():
		return
	_notice_tween = create_tween()
	_notice_tween.tween_interval(NOTICE_SECONDS)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.4)
	_notice_tween.tween_callback(func() -> void: _set_notice_shown(false))


## The message shown, or empty when none is (for tests).
func notice_text() -> String:
	return _notice_label.text if _notice.visible else ""


func _set_notice_shown(shown: bool) -> void:
	_notice.visible = shown
	_notice_label.visible = shown


func _build_notice() -> void:
	_notice = PanelContainer.new()
	_notice.name = "Notice"
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.position.y = NOTICE_TOP
	_notice.add_theme_stylebox_override(&"panel", (get_node(^"Margin/Panel") as PanelContainer).get_theme_stylebox(&"panel"))
	_notice_label = Label.new()
	_notice_label.add_theme_font_size_override(&"font_size", 24)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.visible = false
	_notice.add_child(_notice_label)
	add_child(_notice)


## The "fire" button of an army with guns (ADR 0028): hidden for an army without guns,
## pressable when there is a target, otherwise shown greyed with the reason.
func set_strike(shown: bool, ready: bool = false, text: String = STRIKE_TEXT) -> void:
	_strike_button.visible = shown
	_strike_button.disabled = not ready
	_strike_button.text = text


func strike_text() -> String:
	return _strike_button.text if _strike_button.visible else ""


func is_strike_ready() -> bool:
	return _strike_button.visible and not _strike_button.disabled


func press_strike() -> void:
	_strike_button.pressed.emit()


func is_refill_available() -> bool:
	return _refill_button.visible


func refill_text() -> String:
	return _refill_button.text


## The research button's text and whether "end turn" works: only on the human's turn.
func show_state(state: GameState, human_player_id: int) -> void:
	_button.disabled = state.current_player().id != human_player_id or state.is_over
	_research_button.text = ResourceBar.research_text(state, human_player_id)


func is_end_turn_enabled() -> bool:
	return not _button.disabled


func is_end_turn_shown() -> bool:
	return _button.visible


func research_button_text() -> String:
	return _research_button.text


## Shows the troops of `army` with `subset` chosen, in place of "end turn".
func show_army(state: GameState, army: Army, subset: Array[int]) -> void:
	_army_id = army.id
	for child: Node in _units.get_children():
		_units.remove_child(child)
		child.queue_free()
	for i: int in army.units.size():
		var toggle: Button = Button.new()
		toggle.text = unit_text(army.units[i], state.rules.units)
		toggle.toggle_mode = true
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		toggle.add_theme_font_size_override(&"font_size", 22)
		toggle.set_pressed_no_signal(subset.has(i))
		toggle.toggled.connect(func(_pressed: bool) -> void: _on_choice_changed(true))
		_units.add_child(toggle)
	_set_army_mode(true)
	_on_choice_changed(false)


## Back to the bar for when nothing is selected.
func hide_army() -> void:
	_army_id = NO_ARMY
	_set_army_mode(false)


func is_army_shown() -> bool:
	return _army_id != NO_ARMY


## Indices of the chosen troops, in the order of the army.
func chosen() -> Array[int]:
	var indices: Array[int] = []
	for i: int in _units.get_child_count():
		if (_units.get_child(i) as Button).button_pressed:
			indices.append(i)
	return indices


## The texts of the troops, in order (for tests).
func unit_texts() -> Array[String]:
	var result: Array[String] = []
	for child: Node in _units.get_children():
		result.append((child as Button).text)
	return result


## Chooses or lets go the troop at `index`, as a tap would (for tests).
func toggle_unit(index: int) -> void:
	var toggle: Button = _units.get_child(index)
	toggle.button_pressed = not toggle.button_pressed


func press_disband() -> void:
	_disband_button.pressed.emit()


func is_disband_enabled() -> bool:
	return not _disband_button.disabled


func disband_text() -> String:
	return _disband_button.text


## E.g. "Infanterie 6/8".
static func unit_text(unit: Unit, units: UnitCatalog) -> String:
	var type: UnitType = units.find(unit.type_id)
	if type == null:
		return "%s %d" % [unit.type_id, unit.figures]
	return "%s %d/%d" % [type.display_name, unit.figures, type.full_figures()]


func _set_army_mode(is_army: bool) -> void:
	_army_title.visible = is_army
	_units.visible = is_army
	_disband_button.visible = is_army
	_close_button.visible = is_army
	_button.visible = not is_army
	_research_button.visible = not is_army
	if not is_army:
		_build_road_button.visible = false
		_refill_button.visible = false
		_strike_button.visible = false


func _on_choice_changed(by_player: bool) -> void:
	_disband_button.disabled = chosen().is_empty()
	# A changed choice needs a fresh confirmation.
	_is_disband_armed = false
	_disband_button.text = DISBAND_TEXT
	if by_player:
		subset_changed.emit(chosen())


func _on_disband_pressed() -> void:
	if not _is_disband_armed:
		_is_disband_armed = true
		_disband_button.text = DISBAND_CONFIRM_TEXT
		return
	disband_chosen.emit(_army_id, chosen())
