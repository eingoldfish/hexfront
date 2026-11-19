class_name TechDialog
extends Control
## The tech tree (ADR 0021): one row per branch, one button per technology with its price,
## its research time and what it does. A technology can be started if everything it requires
## is researched, nothing else is being researched and the player can pay.
##
## Emits a signal instead of changing the game; main turns it into a command.

signal research_chosen(tech_id: StringName)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 96.0
const BUTTON_WIDTH: float = 330.0

var _title: Label
var _rows: VBoxContainer
## Tech id per button, in the order they were added (for tests and presses).
var _tech_ids: Array[StringName] = []
var _buttons: Array[Button] = []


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
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 26)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var done: Button = Button.new()
	done.text = "Schließen"
	done.custom_minimum_size = Vector2(200, 72)
	done.add_theme_font_size_override(&"font_size", 22)
	done.pressed.connect(close)
	head.add_child(done)
	# The tree grows with the game; it scrolls instead of leaving the screen.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(BUTTON_WIDTH * 3 + 270, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_rows)
	visible = false


## Opens with the tree as this player has it.
func show_for(state: GameState, player_id: int) -> void:
	refresh(state, player_id)
	visible = true


## Rebuilds the buttons; call while open after something changed.
func refresh(state: GameState, player_id: int) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_tech_ids.clear()
	_buttons.clear()
	_title.text = ResourceBar.research_text(state, player_id)
	var catalog: TechCatalog = state.rules.techs
	for branch_id: StringName in catalog.branch_names:
		var techs: Array[TechType] = catalog.techs.filter(func(tech: TechType) -> bool: return tech.branch == branch_id)
		if techs.is_empty():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		_rows.add_child(row)
		var name_label: Label = Label.new()
		name_label.text = catalog.branch_names[branch_id]
		name_label.custom_minimum_size = Vector2(220, 0)
		name_label.add_theme_font_size_override(&"font_size", 22)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(name_label)
		for tech: TechType in techs:
			var button: Button = Button.new()
			button.text = tech_text(state, player_id, tech)
			button.custom_minimum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
			button.add_theme_font_size_override(&"font_size", 19)
			button.disabled = not StartResearchCommand.create(player_id, tech.id).validate(state)
			button.pressed.connect(func() -> void: research_chosen.emit(tech.id))
			row.add_child(button)
			_tech_ids.append(tech.id)
			_buttons.append(button)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func title() -> String:
	return _title.text


## Text and state of the button of a technology (for tests): {"text", "disabled"}.
func tech_button(tech_id: StringName) -> Dictionary:
	var index: int = _tech_ids.find(tech_id)
	return {"text": _buttons[index].text, "disabled": _buttons[index].disabled} if index >= 0 else {}


## Presses the button of a technology, as a tap would (for tests).
func press_tech(tech_id: StringName) -> void:
	_buttons[_tech_ids.find(tech_id)].pressed.emit()


## Two lines: name with its state or price, then what it does. E.g.
## "Reiterei · 10 Gold · 1 Runde" / "Kavallerie ausbilden".
static func tech_text(state: GameState, player_id: int, tech: TechType) -> String:
	var research: PlayerResearch = state.research_of(player_id)
	var first: String
	if research.has(tech.id):
		first = "%s · erforscht" % tech.display_name
	elif research.current_id == tech.id:
		first = "%s · läuft, noch %s" % [tech.display_name, _turns_text(research.turns_left)]
	else:
		var missing: Array[StringName] = Research.missing_requirements(state, player_id, tech)
		if not missing.is_empty():
			var names: PackedStringArray = []
			for required: StringName in missing:
				var other: TechType = state.rules.techs.find(required)
				names.append(other.display_name if other != null else String(required))
			first = "%s · braucht %s" % [tech.display_name, ", ".join(names)]
		else:
			var price: String = TilePanel.amounts_text(Research.price(state, player_id, tech), state.rules.resources)
			first = "%s · %s · %s" % [tech.display_name, price, _turns_text(maxi(tech.research_turns, 1))]
	return "%s\n%s" % [first, effect_text(state.rules, tech)]


## What a technology does, in a few words.
static func effect_text(rules: GameRules, tech: TechType) -> String:
	var parts: PackedStringArray = []
	for unit_id: StringName in tech.unlocks_unit_ids:
		var unit: UnitType = rules.units.find(unit_id)
		parts.append("%s ausbilden" % (unit.display_name if unit != null else String(unit_id)))
	if tech.army_size_bonus > 0:
		parts.append("Armeen mit %d Truppen mehr" % tech.army_size_bonus)
	for building_id: StringName in tech.building_yield_bonus:
		var building: BuildingType = rules.buildings.find(building_id)
		var bonus: Dictionary[StringName, int] = {}
		bonus.assign(tech.building_yield_bonus[building_id])
		parts.append("%s ausbaubar: %s" % [
			building.display_name if building != null else String(building_id),
			TilePanel.amounts_text_signed(bonus, rules.resources),
		])
	if tech.builds_bridges:
		parts.append("Wege am Fluss ohne Aufpreis")
	for building: BuildingType in rules.buildings.building_types:
		if building.required_tech_id == tech.id:
			parts.append("%s bauen" % building.display_name)
	for climate_id: StringName in rules.naval.water_access:
		if rules.naval.water_access[climate_id] == tech.id:
			parts.append("Schiffe befahren %s" % water_name(climate_id))
	return ", ".join(parts)


## The water kinds of the game in the player's words. The terrain data names them in
## English for the debug overlay; unknown kinds show their id.
static func water_name(climate_id: StringName) -> String:
	match climate_id:
		&"shallow_water":
			return "flaches Wasser"
		&"deep_ocean":
			return "tiefes Wasser"
	return String(climate_id)


static func _turns_text(turns: int) -> String:
	return "1 Runde" if turns == 1 else "%d Runden" % turns
