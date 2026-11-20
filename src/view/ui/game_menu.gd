class_name GameMenu
extends Control
## The menu behind the three lines at the top right: the round and whose turn it is, the
## way back to the main menu and, in debug builds, the "Debug" page where every debug aid is
## switched on and off: the status display (FPS, seed, hex, version), the view of the whole
## map, moving armies anywhere and resources that never run out.
##
## Emits signals instead of changing anything; main reacts to them.

signal main_menu_pressed
signal status_toggled(shown: bool)
signal reveal_map_toggled(revealed: bool)
signal free_move_toggled(enabled: bool)
signal unlimited_resources_toggled(enabled: bool)
signal camera_sliders_toggled(shown: bool)
signal tile_gaps_toggled(shown: bool)
signal forest_sliders_toggled(shown: bool)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
const STATUS_TEXT: String = "Statusanzeige"
const REVEAL_TEXT: String = "Karte aufdecken"
const FREE_MOVE_TEXT: String = "Frei bewegen"
const RESOURCES_TEXT: String = "Unbegrenzte Rohstoffe"
const CAMERA_TEXT: String = "Kamera-Regler"
const GAPS_TEXT: String = "Tile-Lücken"
const FOREST_TEXT: String = "Wald-Regler"

var _title: Label
var _round: Label
var _main_page: VBoxContainer
var _debug_page: VBoxContainer
var _debug_button: Button
var _status_toggle: Button
var _gaps_toggle: Button
var _forest_toggle: Button
var _reveal_toggle: Button
var _free_move_toggle: Button
var _resources_toggle: Button
var _camera_toggle: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Covers the map while open, so no tap goes through to it.
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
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
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 26)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_main_page = _page(column)
	_round = Label.new()
	_round.add_theme_font_size_override(&"font_size", 22)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_page.add_child(_round)
	_debug_button = _button(_main_page, "Debug", func() -> void: _show_page(true))
	# Release builds have no debug aids, so there is nothing to switch.
	_debug_button.visible = OS.is_debug_build()
	_button(_main_page, "Hauptmenü", func() -> void:
		close()
		main_menu_pressed.emit())
	_button(_main_page, "Schließen", close)
	_debug_page = _page(column)
	_status_toggle = _toggle(STATUS_TEXT, func(on: bool) -> void: status_toggled.emit(on))
	_reveal_toggle = _toggle(REVEAL_TEXT, func(on: bool) -> void: reveal_map_toggled.emit(on))
	_free_move_toggle = _toggle(FREE_MOVE_TEXT, func(on: bool) -> void: free_move_toggled.emit(on))
	_resources_toggle = _toggle(RESOURCES_TEXT, func(on: bool) -> void: unlimited_resources_toggled.emit(on))
	_camera_toggle = _toggle(CAMERA_TEXT, func(on: bool) -> void: camera_sliders_toggled.emit(on))
	_gaps_toggle = _toggle(GAPS_TEXT, func(on: bool) -> void: tile_gaps_toggled.emit(on))
	_forest_toggle = _toggle(FOREST_TEXT, func(on: bool) -> void: forest_sliders_toggled.emit(on))
	_button(_debug_page, "Zurück", func() -> void: _show_page(false))
	visible = false


## Opens on its first page with the round of `state`.
func show_for(state: GameState) -> void:
	_round.text = round_text(state)
	_show_page(false)
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func is_debug_page_open() -> bool:
	return visible and _debug_page.visible


func round_label_text() -> String:
	return _round.text


## E.g. "Runde 3 · Spieler".
static func round_text(state: GameState) -> String:
	return "Runde %d · %s" % [state.turn, state.current_player().display_name]


func _show_page(is_debug: bool) -> void:
	_title.text = "Debug" if is_debug else "Menü"
	_main_page.visible = not is_debug
	_debug_page.visible = is_debug


func _page(parent: Container) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 8)
	parent.add_child(page)
	return page


func _button(page: Container, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_pressed)
	page.add_child(button)
	return button


## A switch on the debug page; its text says whether it is on.
func _toggle(text: String, on_toggled: Callable) -> Button:
	var button: Button = _button(_debug_page, "", func() -> void: pass)
	button.toggle_mode = true
	button.name = text.validate_node_name()
	var update: Callable = func(on: bool) -> void: button.text = "%s: %s" % [text, "an" if on else "aus"]
	update.call(false)
	button.toggled.connect(func(on: bool) -> void:
		update.call(on)
		on_toggled.call(on))
	return button


## The switches of the debug page by their text (for tests).
func debug_toggle(text: String) -> Button:
	match text:
		STATUS_TEXT:
			return _status_toggle
		REVEAL_TEXT:
			return _reveal_toggle
		FREE_MOVE_TEXT:
			return _free_move_toggle
		RESOURCES_TEXT:
			return _resources_toggle
		CAMERA_TEXT:
			return _camera_toggle
		GAPS_TEXT:
			return _gaps_toggle
		FOREST_TEXT:
			return _forest_toggle
	return null


func press_debug() -> void:
	_debug_button.pressed.emit()
