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
## A switch of the graphics page changed; `key` is the one given to add_graphics_toggle().
signal graphics_toggled(key: StringName, on: bool)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
## The menu takes at most this share of the screen's height.
const MAX_SCREEN_SHARE: float = 0.86
const PAGE_MAIN: int = 0
const PAGE_DEBUG: int = 1
const PAGE_GRAPHICS: int = 2
const PAGE_TITLES: Array[String] = ["Menü", "Debug", "Grafik"]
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
var _scroll: ScrollContainer
var _pages: VBoxContainer
## Switches for the effects of the graphics trial, two side by side so the page stays short.
var _graphics_page: VBoxContainer
var _graphics_grid: GridContainer
var _graphics_toggles: Dictionary[StringName, Button] = {}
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
	# The pages scroll under the title when they are higher than the screen.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_pages = VBoxContainer.new()
	_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_pages)
	_main_page = _page(_pages)
	_round = Label.new()
	_round.add_theme_font_size_override(&"font_size", 22)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_page.add_child(_round)
	_debug_button = _button(_main_page, "Debug", func() -> void: _show_page(PAGE_DEBUG))
	# Release builds have no debug aids, so there is nothing to switch.
	_debug_button.visible = OS.is_debug_build()
	_button(_main_page, "Hauptmenü", func() -> void:
		close()
		main_menu_pressed.emit())
	_button(_main_page, "Schließen", close)
	_debug_page = _page(_pages)
	_status_toggle = _toggle(STATUS_TEXT, func(on: bool) -> void: status_toggled.emit(on))
	_reveal_toggle = _toggle(REVEAL_TEXT, func(on: bool) -> void: reveal_map_toggled.emit(on))
	_free_move_toggle = _toggle(FREE_MOVE_TEXT, func(on: bool) -> void: free_move_toggled.emit(on))
	_resources_toggle = _toggle(RESOURCES_TEXT, func(on: bool) -> void: unlimited_resources_toggled.emit(on))
	_camera_toggle = _toggle(CAMERA_TEXT, func(on: bool) -> void: camera_sliders_toggled.emit(on))
	_gaps_toggle = _toggle(GAPS_TEXT, func(on: bool) -> void: tile_gaps_toggled.emit(on))
	_forest_toggle = _toggle(FOREST_TEXT, func(on: bool) -> void: forest_sliders_toggled.emit(on))
	_button(_debug_page, "Grafik", func() -> void: _show_page(PAGE_GRAPHICS))
	_button(_debug_page, "Zurück", func() -> void: _show_page(PAGE_MAIN))
	_graphics_page = _page(_pages)
	_graphics_grid = GridContainer.new()
	_graphics_grid.columns = 2
	_graphics_grid.add_theme_constant_override(&"h_separation", 8)
	_graphics_grid.add_theme_constant_override(&"v_separation", 8)
	_graphics_page.add_child(_graphics_grid)
	_button(_graphics_page, "Zurück", func() -> void: _show_page(PAGE_DEBUG))
	visible = false


## Opens on its first page with the round of `state`.
func show_for(state: GameState) -> void:
	_round.text = round_text(state)
	_show_page(PAGE_MAIN)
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


func is_graphics_page_open() -> bool:
	return visible and _graphics_page.visible


func _show_page(page: int) -> void:
	_title.text = PAGE_TITLES[page]
	_main_page.visible = page == PAGE_MAIN
	_debug_page.visible = page == PAGE_DEBUG
	_graphics_page.visible = page == PAGE_GRAPHICS
	_scroll.scroll_vertical = 0
	_fit_to_screen()


## The scrolling area is as high as its page, but never higher than the screen leaves room
## for; a longer page then scrolls.
func _fit_to_screen() -> void:
	var content: Vector2 = _pages.get_combined_minimum_size()
	var room: float = get_viewport_rect().size.y * MAX_SCREEN_SHARE - _title.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(content.x, minf(content.y, maxf(room, BUTTON_HEIGHT)))


## The area the pages scroll in (for tests).
func scroll_area() -> ScrollContainer:
	return _scroll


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
func _toggle(text: String, on_toggled: Callable, page: Container = null) -> Button:
	var button: Button = _button(_debug_page if page == null else page, "", func() -> void: pass)
	button.toggle_mode = true
	button.name = text.validate_node_name()
	var update: Callable = func(on: bool) -> void: button.text = "%s: %s" % [text, "an" if on else "aus"]
	update.call(false)
	button.toggled.connect(func(on: bool) -> void:
		update.call(on)
		on_toggled.call(on))
	return button


func _notification(what: int) -> void:
	# The screen was turned or resized while the menu is open.
	if what == NOTIFICATION_RESIZED and _scroll != null and visible:
		_fit_to_screen()


## Adds a switch to the graphics page, shown as on or off to begin with. Flipping it emits
## graphics_toggled with `key`.
func add_graphics_toggle(key: StringName, text: String, on: bool) -> void:
	var button: Button = _toggle(text, func(now_on: bool) -> void: graphics_toggled.emit(key, now_on), _graphics_grid)
	button.set_pressed_no_signal(on)
	button.text = "%s: %s" % [text, "an" if on else "aus"]
	_graphics_toggles[key] = button


## A switch of the graphics page by its key, or null (for tests).
func graphics_toggle(key: StringName) -> Button:
	return _graphics_toggles.get(key)


func press_graphics() -> void:
	_show_page(PAGE_GRAPHICS)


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
