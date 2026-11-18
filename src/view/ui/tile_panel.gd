class_name TilePanel
extends Control
## Bottom-left panel for the tile the player tapped: what stands there and, in the territory
## of an own city, what can be built there (ADR 0019). One button per possible building; a
## button the player cannot pay for is disabled.
##
## Emits a signal instead of changing the game; main turns it into a command.

signal build_chosen(hex: Vector2i, building_id: StringName)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0

var _panel: PanelContainer
var _title: Label
var _buttons: VBoxContainer
var _hex: Vector2i = Vector2i.ZERO
var _is_shown: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 16)
	margin.add_theme_constant_override(&"margin_bottom", 16)
	add_child(margin)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", UiStyle.panel())
	margin.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	_panel.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 22)
	column.add_child(_title)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(_buttons)
	hide_panel()


## Shows what there is to say about `hex` for this player; hides itself if that is nothing.
func show_tile(state: GameState, player_id: int, hex: Vector2i) -> void:
	_hex = hex
	_clear_buttons()
	var title: String = describe(state, player_id, hex)
	var is_own_turn: bool = state.current_player().id == player_id
	for type: BuildingType in buildable(state, player_id, hex):
		var button: Button = Button.new()
		button.text = offer_text(type, state.rules.resources)
		button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		button.add_theme_font_size_override(&"font_size", 22)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = not is_own_turn or not state.stockpile_of(player_id).can_pay(type.cost)
		button.pressed.connect(func() -> void: build_chosen.emit(_hex, type.id))
		_buttons.add_child(button)
	_is_shown = title != "" or _buttons.get_child_count() > 0
	_title.text = title
	_title.visible = title != ""
	_panel.visible = _is_shown


func hide_panel() -> void:
	_is_shown = false
	_panel.visible = false


func is_shown() -> bool:
	return _is_shown


func shown_hex() -> Vector2i:
	return _hex


func title() -> String:
	return _title.text


## The offers as (text, disabled), in order (for tests).
func offers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for child: Node in _buttons.get_children():
		var button: Button = child
		result.append({"text": button.text, "disabled": button.disabled})
	return result


## Presses the offer at `index`, as a tap would (for tests).
func press_offer(index: int) -> void:
	(_buttons.get_child(index) as Button).pressed.emit()


## What the player may build on `hex`, whether they can pay for it or not.
static func buildable(state: GameState, player_id: int, hex: Vector2i) -> Array[BuildingType]:
	var result: Array[BuildingType] = []
	for type: BuildingType in state.rules.buildings.building_types:
		if BuildOnTileCommand.can_stand(state, player_id, hex, type):
			result.append(type)
	return result


## One line about the tile: the city or the building on it. Empty if there is neither or the
## player has not explored the tile.
static func describe(state: GameState, player_id: int, hex: Vector2i) -> String:
	if not FogOfWar.is_explored(state, player_id, hex):
		return ""
	var city: City = state.city_at(hex)
	if city != null:
		var owner: PlayerState = state.find_player(city.owner_id)
		var parts: PackedStringArray = [
			"Hauptstadt" if city.is_capital else "Stadt",
			owner.display_name if owner != null else "neutral",
			"Stufe %d" % city.level,
		]
		# How many people live in a foreign city is not the player's to know.
		if city.owner_id == player_id:
			parts.append("Bevölkerung %d" % Economy.population(state, city))
		return " · ".join(parts)
	var building: BuildingType = state.building_at(hex)
	if building != null:
		var effect: String = _amounts_text(building.yield_per_turn, state.rules.resources, "+")
		return building.display_name if effect == "" else "%s · %s je Runde" % [building.display_name, effect]
	# Something was done here this turn and the tile is the player's: say why nothing is offered.
	if state.worked_tiles.has(hex) and state.current_player().id == player_id:
		var land_of: City = state.find_city(Territory.city_by_hex(state).get(hex, -1))
		if land_of != null and land_of.owner_id == player_id:
			return "Hier geht erst nächste Runde wieder etwas."
	return ""


## E.g. "Feld · 2 Holz → +2 Nahrung".
static func offer_text(type: BuildingType, resources: ResourceCatalog) -> String:
	var parts: PackedStringArray = [type.display_name]
	var cost: String = _amounts_text(type.cost, resources, "")
	if cost != "":
		parts.append(cost)
	var gain: String = _amounts_text(type.yield_per_turn if not type.is_action else type.one_time_yield, resources, "+")
	var text: String = " · ".join(parts)
	return text if gain == "" else "%s → %s" % [text, gain]


static func _amounts_text(amounts: Dictionary[StringName, int], resources: ResourceCatalog, sign_text: String) -> String:
	var parts: PackedStringArray = []
	for type: ResourceType in resources.resource_types:
		if amounts.get(type.id, 0) > 0:
			parts.append("%s%d %s" % [sign_text, amounts[type.id], type.display_name])
	return ", ".join(parts)


func _clear_buttons() -> void:
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
