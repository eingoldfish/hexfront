class_name TilePanel
extends Control
## The bar at the bottom centre for the tile the player tapped. It takes the place of the
## "end turn" bar while it is shown and grows to both sides with its buttons.
##
## - A tile in the territory of an own city: what stands there and what can be built or done
##   there (ADR 0019), one button each.
## - An own city: its level, population, morale and the like, and the buttons "Moral",
##   "Ausbauen" and "Ausbilden". Each opens a menu in the middle of the screen: the factors of
##   the morale (ADR 0027), the offers of that kind (ADR 0018, ADR 0020).
## - Anything else worth a line (a foreign city, a building): the line alone.
##
## A button the player cannot pay for is disabled. Emits signals instead of changing the
## game; main turns them into commands.

signal build_chosen(hex: Vector2i, building_id: StringName)
signal upgrade_chosen(city_id: int)
## The player wants to choose the improvement a city is still owed.
signal improvement_wanted(city_id: int)
signal train_chosen(city_id: int, unit_type_id: StringName)
signal building_upgrade_chosen(hex: Vector2i)
## The player wants a road on the shown tile.
signal road_chosen(hex: Vector2i)
## The player wants the building on the shown tile torn down.
signal demolish_chosen(hex: Vector2i)
signal training_cancelled(city_id: int)
signal repeat_chosen(city_id: int, repeat: bool)
## The player closed the bar.
signal closed

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
## Offers of this group are buttons of the bar itself.
const GROUP_BAR: StringName = &""
## Offers of these groups are listed in a menu in the middle of the screen.
const GROUP_UPGRADE: StringName = &"upgrade"
const GROUP_TRAIN: StringName = &"train"
const GROUP_MORALE: StringName = &"morale"
const GROUP_TITLES: Dictionary[StringName, String] = {
	GROUP_MORALE: "Moral", GROUP_UPGRADE: "Ausbauen", GROUP_TRAIN: "Ausbilden",
}

var _panel: PanelContainer
var _title: Label
var _buttons: HBoxContainer
var _menu: Control
var _menu_title: Label
var _menu_buttons: VBoxContainer
var _open_group: StringName = GROUP_BAR
var _hex: Vector2i = Vector2i.ZERO
var _is_shown: bool = false
## Everything on offer for the shown tile, in order: text, enabled, action, group.
var _offers: Array[Dictionary] = []
## Lines to read in the menus, by group: the factors of an own city's morale.
var _infos: Dictionary[StringName, Array] = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	margin.grow_horizontal = Control.GROW_DIRECTION_BOTH
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(_buttons)
	_build_menu()
	hide_panel()


## The menu in the middle of the screen for the offers of one group.
func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Covers the map while open, so no tap goes through to it.
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_menu)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.panel()
	style.bg_color.a = 1.0
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_menu_title = Label.new()
	_menu_title.add_theme_font_size_override(&"font_size", 26)
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_menu_title)
	_menu_buttons = VBoxContainer.new()
	_menu_buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(_menu_buttons)
	var done: Button = _new_button("Schließen", true, close_menu)
	done.alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(done)
	_menu.visible = false


## Shows what there is to say about `hex` for this player; hides itself if that is nothing.
func show_tile(state: GameState, player_id: int, hex: Vector2i) -> void:
	# A menu stays open over a refresh of the same tile, e.g. when a bot's order comes in.
	var keep_group: StringName = _open_group if _is_shown and hex == _hex else GROUP_BAR
	_hex = hex
	_offers.clear()
	_infos.clear()
	var title: String = describe(state, player_id, hex)
	var is_own_turn: bool = state.current_player().id == player_id
	var stockpile: Stockpile = state.stockpile_of(player_id)
	for type: BuildingType in buildable(state, player_id, hex):
		_add_offer(
			offer_text(type, state.rules.resources, state.rules.buildings), is_own_turn and stockpile.can_pay(type.cost),
			func() -> void: build_chosen.emit(_hex, type.id)
		)
	if UpgradeBuildingCommand.can_upgrade(state, player_id, hex):
		var standing: BuildingType = state.building_at(hex)
		_add_offer(
			building_upgrade_text(state, hex), is_own_turn and stockpile.can_pay(standing.upgrade_cost),
			func() -> void: building_upgrade_chosen.emit(_hex)
		)
	var city: City = state.city_at(hex)
	if city != null and city.owner_id == player_id:
		_infos[GROUP_MORALE] = MoraleText.factor_lines(state, city)
		if city.open_choices > 0:
			_add_offer("Verbesserung wählen", is_own_turn, func() -> void: improvement_wanted.emit(city.id), GROUP_UPGRADE)
		var step: CityLevelRule = state.rules.city.next_level(city)
		if step != null:
			var can_upgrade: bool = (
				is_own_turn and stockpile.can_pay(step.cost)
				and Economy.population(state, city) >= step.required_population
			)
			_add_offer(upgrade_text(state, city, step), can_upgrade, func() -> void: upgrade_chosen.emit(city.id), GROUP_UPGRADE)
		if city.is_training():
			_add_offer(
				"Wiederholen ausschalten" if city.repeat_training else "Wiederholen einschalten", is_own_turn,
				func() -> void: repeat_chosen.emit(city.id, not city.repeat_training), GROUP_TRAIN
			)
			_add_offer("Ausbildung abbrechen", is_own_turn, func() -> void: training_cancelled.emit(city.id), GROUP_TRAIN)
		else:
			for type: UnitType in CityTraining.trainable_types(state, player_id):
				_add_offer(
					train_text(type, state.rules.resources), is_own_turn and stockpile.can_pay(type.cost),
					func() -> void: train_chosen.emit(city.id, type.id), GROUP_TRAIN
				)
	# Last, so the offers of the tile's own kind come first.
	if BuildTileRoadCommand.can_build(state, player_id, hex):
		var road_price: Dictionary[StringName, int] = Research.road_cost(state, player_id, hex)
		_add_offer(road_text(road_price, state.rules.resources), is_own_turn and stockpile.can_pay(road_price), func() -> void: road_chosen.emit(_hex))
	if DemolishBuildingCommand.can_demolish(state, player_id, hex):
		var demolish_price: Dictionary[StringName, int] = state.rules.economy.demolish_cost
		_add_offer(demolish_text(demolish_price, state.rules.resources), is_own_turn and stockpile.can_pay(demolish_price), func() -> void: demolish_chosen.emit(_hex))
	_is_shown = title != "" or not _offers.is_empty()
	_title.text = title
	_title.visible = title != ""
	_panel.visible = _is_shown
	_fill_bar()
	if keep_group != GROUP_BAR and _is_shown and _has_group(keep_group):
		open_menu(keep_group)
	else:
		close_menu()


func hide_panel() -> void:
	_is_shown = false
	_panel.visible = false
	close_menu()


func is_shown() -> bool:
	return _is_shown


func shown_hex() -> Vector2i:
	return _hex


func title() -> String:
	return _title.text


## Everything on offer as (text, disabled, group), in order, whether it is a button of the
## bar or an entry of a menu (for tests).
func offers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for offer: Dictionary in _offers:
		result.append({"text": offer["text"], "disabled": not offer["enabled"], "group": offer["group"]})
	return result


## Takes the offer at `index`, as a tap on its button would (for tests).
func press_offer(index: int) -> void:
	_take(_offers[index])


## The texts of the buttons in the bar, in order (for tests).
func bar_texts() -> Array[String]:
	var result: Array[String] = []
	for child: Node in _buttons.get_children():
		result.append((child as Button).text)
	return result


## Opens the menu in the middle of the screen with the offers of `group`.
func open_menu(group: StringName) -> void:
	_open_group = group
	_menu_title.text = GROUP_TITLES.get(group, "")
	_clear(_menu_buttons)
	for text: String in _infos.get(group, []):
		var line: Label = Label.new()
		line.text = text
		line.add_theme_font_size_override(&"font_size", 22)
		_menu_buttons.add_child(line)
	for offer: Dictionary in _offers:
		if offer["group"] == group:
			_menu_buttons.add_child(_new_button(offer["text"], offer["enabled"], _take.bind(offer)))
	_menu.visible = true


func close_menu() -> void:
	_open_group = GROUP_BAR
	if _menu != null:
		_menu.visible = false


## The group whose menu is open, or GROUP_BAR if none is.
func open_group() -> StringName:
	return _open_group


## The texts of the entries of the open menu, in order (for tests).
func menu_texts() -> Array[String]:
	var result: Array[String] = []
	for child: Node in _menu_buttons.get_children():
		result.append((child as Button).text if child is Button else (child as Label).text)
	return result


func _add_offer(text: String, is_enabled: bool, on_pressed: Callable, group: StringName = GROUP_BAR) -> void:
	_offers.append({"text": text, "enabled": is_enabled, "action": on_pressed, "group": group})


func _has_group(group: StringName) -> bool:
	return _infos.has(group) or _offers.any(func(offer: Dictionary) -> bool: return offer["group"] == group)


## A taken offer closes its menu: what it changed shows on the map and in the bar.
func _take(offer: Dictionary) -> void:
	close_menu()
	(offer["action"] as Callable).call()


## The bar's buttons: the offers of the tile itself, one button per menu, and "close".
func _fill_bar() -> void:
	_clear(_buttons)
	for offer: Dictionary in _offers:
		if offer["group"] == GROUP_BAR:
			_buttons.add_child(_new_button(bar_text(offer["text"]), offer["enabled"], _take.bind(offer)))
	for group: StringName in [GROUP_MORALE, GROUP_UPGRADE, GROUP_TRAIN]:
		if _has_group(group):
			var opener: Button = _new_button(GROUP_TITLES[group], true, open_menu.bind(group))
			opener.alignment = HORIZONTAL_ALIGNMENT_CENTER
			opener.custom_minimum_size.x = 200
			_buttons.add_child(opener)
	var close: Button = _new_button("Schließen", true, func() -> void: closed.emit())
	close.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_buttons.add_child(close)


## An offer on a button of the bar: the name above, the rest below, so the bar stays narrow.
static func bar_text(offer: String) -> String:
	var cut: int = offer.find(" · ")
	return offer if cut < 0 else "%s\n%s" % [offer.substr(0, cut), offer.substr(cut + 3)]


func _new_button(text: String, is_enabled: bool, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 22)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not is_enabled
	button.pressed.connect(on_pressed)
	return button


func _clear(container: Container) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


## E.g. "Ausbauen · 5 Holz, 3 Eisen → Verbesserung nach Wahl".
static func upgrade_text(state: GameState, city: City, step: CityLevelRule) -> String:
	var rules: GameRules = state.rules
	var text: String = "Ausbauen"
	var cost: String = _amounts_text(step.cost, rules.resources, "")
	if cost != "":
		text += " · " + cost
	if Research.next_upgrade_brings_choice(state, city):
		return text + " → Verbesserung nach Wahl"
	var gain: String = _amounts_text(rules.city.plain_upgrade_yield, rules.resources, "+")
	return text if gain == "" else "%s → %s" % [text, gain]


## E.g. "Infanterie ausbilden · 4 Nahrung, 4 Gold · 1 Runde".
static func train_text(type: UnitType, resources: ResourceCatalog) -> String:
	var parts: PackedStringArray = ["%s ausbilden" % type.display_name]
	var cost: String = _amounts_text(type.cost, resources, "")
	if cost != "":
		parts.append(cost)
	parts.append(_turns_text(maxi(type.training_turns, 1)))
	return " · ".join(parts)


## E.g. "Bildet aus: Kavallerie · noch 2 Runden · wiederholt".
static func training_text(city: City, units: UnitCatalog) -> String:
	var type: UnitType = units.find(city.training_unit_id)
	var name: String = type.display_name if type != null else String(city.training_unit_id)
	var parts: PackedStringArray = ["Bildet aus: %s" % name]
	parts.append("noch %s" % _turns_text(city.training_turns_left) if city.training_turns_left > 0 else "fertig, wartet auf Platz in der Stadt")
	if city.repeat_training:
		parts.append("wiederholt")
	return " · ".join(parts)


static func _turns_text(turns: int) -> String:
	return "1 Runde" if turns == 1 else "%d Runden" % turns


## E.g. "Markt · +2 Gold je Runde", "Kaserne · +1 Miliz".
static func improvement_text(improvement: CityImprovement, resources: ResourceCatalog) -> String:
	var effects: PackedStringArray = []
	var gain: String = _amounts_text(improvement.yield_per_turn, resources, "+")
	if gain != "":
		effects.append(gain + " je Runde")
	if improvement.extra_militia_units > 0:
		effects.append("+%d Miliz" % improvement.extra_militia_units)
	if improvement.extra_sight > 0:
		effects.append("+%d Sicht" % improvement.extra_sight)
	if improvement.has_wall:
		effects.append("Mauer mit Toren im Gefecht")
	if improvement.defense_bonus_percent > 0:
		effects.append("+%d %% Schutz berechnet" % improvement.defense_bonus_percent)
	if improvement.morale_bonus > 0:
		effects.append("+%d Moral" % improvement.morale_bonus)
	return improvement.display_name if effects.is_empty() else "%s · %s" % [improvement.display_name, ", ".join(effects)]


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
		if city.owner_id != player_id:
			return " · ".join(parts)
		var inhabitants: int = Economy.population(state, city)
		var step: CityLevelRule = state.rules.city.next_level(city)
		if step != null and inhabitants < step.required_population:
			parts.append("Bevölkerung %d von %d für den Ausbau" % [inhabitants, step.required_population])
		else:
			parts.append("Bevölkerung %d" % inhabitants)
		var lines: PackedStringArray = [" · ".join(parts), MoraleText.line(state, city)]
		var chosen: PackedStringArray = []
		for improvement: CityImprovement in state.rules.city.improvements_of(city):
			chosen.append(improvement.display_name)
		if not chosen.is_empty():
			lines.append("Verbesserungen: %s" % ", ".join(chosen))
		if city.is_training():
			lines.append(training_text(city, state.rules.units))
		return "\n".join(lines)
	var building: BuildingType = state.building_at(hex)
	if building != null:
		# What it yields depends on the level it was built up to.
		var level: int = state.building_level(hex)
		var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(state)
		var effect: String = _amounts_text(Economy.building_yield(state, hex, owners), state.rules.resources, "+")
		var name: String = building.display_name if level <= 1 else "%s · Stufe %d" % [building.display_name, level]
		var parts: PackedStringArray = [name]
		if effect != "":
			var boost: int = Economy.boost_percent(state, hex, owners)
			parts.append("%s je Runde" % effect if boost == 0 else "%s je Runde (+%d %%)" % [effect, boost])
		if building.boosts_building_id != &"":
			parts.append("%d Einwohner" % Economy.building_population(state, hex, owners))
			parts.append(boost_text(building, state.rules.buildings))
		return " · ".join(parts)
	# Something was done here this turn and the tile is the player's: say why nothing is offered.
	if state.worked_tiles.has(hex) and state.current_player().id == player_id:
		var land_of: City = state.find_city(Territory.city_by_hex(state).get(hex, -1))
		if land_of != null and land_of.owner_id == player_id:
			return "Hier geht erst nächste Runde wieder etwas."
	return ""


## E.g. "Mine daneben +50 %", what a building does for the ones it helps. Empty if none.
static func boost_text(type: BuildingType, buildings: BuildingCatalog) -> String:
	var helped: BuildingType = buildings.find(type.boosts_building_id) if buildings != null else null
	return "" if helped == null else "%s daneben +%d %%" % [helped.display_name, type.boost_yield_percent]


## E.g. "Feld · 2 Holz → +2 Nahrung" or "Schmiede · 5 Holz, 2 Eisen → Mine daneben +50 %".
static func offer_text(type: BuildingType, resources: ResourceCatalog, buildings: BuildingCatalog = null) -> String:
	var parts: PackedStringArray = [type.display_name]
	var cost: String = _amounts_text(type.cost, resources, "")
	if cost != "":
		parts.append(cost)
	var gain: String = _amounts_text(type.yield_per_turn if not type.is_action else type.one_time_yield, resources, "+")
	if gain == "":
		gain = boost_text(type, buildings)
	var text: String = " · ".join(parts)
	return text if gain == "" else "%s → %s" % [text, gain]


## E.g. "Abreißen · 1 Gold".
static func demolish_text(price: Dictionary[StringName, int], resources: ResourceCatalog) -> String:
	var cost: String = _amounts_text(price, resources, "")
	return "Abreißen" if cost == "" else "Abreißen · %s" % cost


## E.g. "Weg · 1 Holz".
static func road_text(price: Dictionary[StringName, int], resources: ResourceCatalog) -> String:
	var cost: String = _amounts_text(price, resources, "")
	return "Weg" if cost == "" else "Weg · %s" % cost


## E.g. "Feld ausbauen · 3 Holz → +1 Nahrung".
static func building_upgrade_text(state: GameState, hex: Vector2i) -> String:
	var building: BuildingType = state.building_at(hex)
	var text: String = "%s ausbauen" % building.display_name
	var cost: String = _amounts_text(building.upgrade_cost, state.rules.resources, "")
	if cost != "":
		text += " · " + cost
	var gain: String = _amounts_text(Research.next_level_gain(state, hex), state.rules.resources, "+")
	return text if gain == "" else "%s → %s" % [text, gain]


## E.g. "4 Gold, 2 Nahrung", in the order of the resource catalog.
static func amounts_text(amounts: Dictionary[StringName, int], resources: ResourceCatalog) -> String:
	return _amounts_text(amounts, resources, "")


## E.g. "+1 Nahrung".
static func amounts_text_signed(amounts: Dictionary[StringName, int], resources: ResourceCatalog) -> String:
	return _amounts_text(amounts, resources, "+")


static func _amounts_text(amounts: Dictionary[StringName, int], resources: ResourceCatalog, sign_text: String) -> String:
	var parts: PackedStringArray = []
	for type: ResourceType in resources.resource_types:
		if amounts.get(type.id, 0) > 0:
			parts.append("%s%d %s" % [sign_text, amounts[type.id], type.display_name])
	return ", ".join(parts)
