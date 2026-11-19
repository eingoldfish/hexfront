class_name ResourceBar
extends Control
## Top-right bar: what the player owns of every resource and what the next turn brings, and
## below it the button to the tech tree, which also says what is being researched.
## Built from the resource catalog, so a new resource shows up without new code.

signal research_pressed
signal menu_pressed

var _label: Label
var _research_button: Button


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
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", UiStyle.panel())
	margin.add_child(panel)
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 22)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	column.add_child(_label)
	_research_button = Button.new()
	_research_button.custom_minimum_size = Vector2(0, 72)
	_research_button.add_theme_font_size_override(&"font_size", 22)
	_research_button.pressed.connect(func() -> void: research_pressed.emit())
	_research_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	column.add_child(row)
	row.add_child(_research_button)
	var menu: Button = Button.new()
	menu.name = "MenuButton"
	menu.text = "Menü"
	menu.custom_minimum_size = Vector2(120, 72)
	menu.add_theme_font_size_override(&"font_size", 22)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu)


func show_state(state: GameState, player_id: int) -> void:
	_label.text = build_text(state, player_id)
	_research_button.text = research_text(state, player_id)


func research_button_text() -> String:
	return _research_button.text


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
