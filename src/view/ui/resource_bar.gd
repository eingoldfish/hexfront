class_name ResourceBar
extends Control
## Top-right row: what the player owns of every resource and what the next turn brings, and
## right of it, at the same height, the menu button with its three lines.
## Built from the resource catalog, so a new resource shows up without new code.

signal menu_pressed

## Touch targets are at least about 48 dp high.
const BUTTON_SIZE: float = 80.0
const LINE_COUNT: int = 3
const LINE_SIZE: Vector2 = Vector2(36, 5)

var _label: Label
var _menu: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_right", 16)
	margin.add_theme_constant_override(&"margin_top", 16)
	add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	margin.add_child(row)
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", UiStyle.panel())
	row.add_child(panel)
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 22)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_label)
	_menu = _menu_button()
	row.add_child(_menu)


func show_state(state: GameState, player_id: int) -> void:
	_label.text = build_text(state, player_id)


## E.g. "Forschung: Reiterei · noch 1 Runde", or "Forschung wählen" when nothing is running.
static func research_text(state: GameState, player_id: int) -> String:
	var research: PlayerResearch = state.research_of(player_id)
	if not research.is_researching():
		return "Forschung wählen" if not Research.available(state, player_id).is_empty() else "Forschung: alles erforscht"
	var tech: TechType = state.rules.techs.find(research.current_id)
	var turns: String = "1 Runde" if research.turns_left == 1 else "%d Runden" % research.turns_left
	return "Forschung: %s · noch %s" % [tech.display_name if tech != null else String(research.current_id), turns]


func text() -> String:
	return _label.text


## E.g. "Gold 10 (+2) · Nahrung 5 (+0) · Holz 6 (+0) · Eisen 0 (+0)".
static func build_text(state: GameState, player_id: int) -> String:
	var stockpile: Stockpile = state.stockpile_of(player_id)
	var income: Dictionary[StringName, int] = Economy.income(state, player_id)
	var parts: PackedStringArray = []
	for type: ResourceType in state.rules.resources.resource_types:
		parts.append("%s %d (+%d)" % [type.display_name, stockpile.amount(type.id), income.get(type.id, 0)])
	return " · ".join(parts)


## The menu symbol: three horizontal lines, one above the other. Drawn from rectangles, so
## it does not depend on a glyph the font may lack.
func _menu_button() -> Button:
	var button: Button = Button.new()
	button.name = "MenuButton"
	button.custom_minimum_size = Vector2(BUTTON_SIZE, BUTTON_SIZE)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: menu_pressed.emit())
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(center)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.name = "Lines"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", 8)
	center.add_child(lines)
	for i: int in LINE_COUNT:
		var line: ColorRect = ColorRect.new()
		line.custom_minimum_size = LINE_SIZE
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(line)
	return button


func menu_button() -> Button:
	return _menu
