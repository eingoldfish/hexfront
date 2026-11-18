class_name ResourceBar
extends Control
## Top-right bar: what the player owns of every resource and what the next turn brings.
## Built from the resource catalog, so a new resource shows up without new code.

var _label: Label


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
	panel.add_child(_label)


func show_state(state: GameState, player_id: int) -> void:
	_label.text = build_text(state, player_id)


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
