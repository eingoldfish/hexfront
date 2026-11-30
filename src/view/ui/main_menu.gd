class_name MainMenu
extends Control
## The main menu (ADR 0023, question D): continue the latest match, pick up an older one,
## or start a new one with map radius, map type, number of bots, game mode, difficulty and seed.
##
## It only shows and asks; the app starts, loads and deletes matches.

signal continue_pressed
signal load_pressed(save_name: String)
signal delete_pressed(save_name: String)
signal new_game_pressed(settings: NewGameSettings)

## Touch targets are at least about 48 dp high.
const BUTTON_HEIGHT: float = 80.0
const MODE_NAMES: Dictionary[StringName, String] = {
	GameMode.CLASSIC: "Klassisch: Hauptstädte",
	GameMode.DOMINANCE: "Dominanz: alle Städte",
}
const DIFFICULTY_NAMES: Dictionary[StringName, String] = {
	Difficulty.EASY: "Leicht",
	Difficulty.NORMAL: "Normal",
	Difficulty.HARD: "Schwer",
}

## Limits of the map radius and how many players a map takes (ADR 0025).
var _map_gen: MapGenSettings = MapGenSettings.load_default()
var _land_radius: int = _map_gen.land_radius_default
var _map_type_index: int = maxi(_map_gen.map_types.find(_map_gen.map_type(&"")), 0)
var _bot_count: int = 2
var _mode_index: int = 0
var _difficulty_index: int = 1

var _pages: Dictionary[StringName, Control] = {}
var _continue_button: Button
var _saves_button: Button
var _saves_list: VBoxContainer
var _radius_slider: HSlider
var _radius_label: Label
var _map_type_button: Button
var _bots_button: Button
var _mode_button: Button
var _difficulty_button: Button
var _seed_edit: LineEdit
var _summaries: Array[SaveSummary] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.043, 0.063, 0.125)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_build_start_page()
	_build_saves_page()
	_build_new_game_page()
	_show_page(&"start")


## Shows the saved matches, newest first. "Fortsetzen" continues the newest one that is not
## over.
func show_saves(summaries: Array[SaveSummary]) -> void:
	_summaries = summaries
	_continue_button.disabled = continuable_save() == ""
	_saves_button.disabled = summaries.is_empty()
	for child: Node in _saves_list.get_children():
		_saves_list.remove_child(child)
		child.queue_free()
	for summary: SaveSummary in summaries:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		var open: Button = _button(summary_text(summary, _map_gen), 900)
		open.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Every row is equally wide; a text too long for it is cut, not the layout stretched.
		open.clip_text = true
		open.disabled = not summary.is_readable
		open.pressed.connect(func() -> void: load_pressed.emit(summary.save_name))
		row.add_child(open)
		var remove: Button = _button("Löschen", 180)
		remove.pressed.connect(func() -> void: delete_pressed.emit(summary.save_name))
		row.add_child(remove)
		_saves_list.add_child(row)
	if summaries.is_empty() and _pages[&"saves"].visible:
		_show_page(&"start")


## The save "Fortsetzen" opens: the newest match that can be read and is not over. Empty if
## there is none.
func continuable_save() -> String:
	for summary: SaveSummary in _summaries:
		if summary.is_readable and not summary.is_over:
			return summary.save_name
	return ""


## What the player has set for a new match.
func settings() -> NewGameSettings:
	var result: NewGameSettings = NewGameSettings.new()
	result.land_radius = _land_radius
	result.map_type = _map_type().id
	result.bot_count = _bot_count
	result.game_mode = MODE_NAMES.keys()[_mode_index]
	result.difficulty = Difficulty.all()[_difficulty_index]
	result.seed_text = _seed_edit.text
	return result


func shown_page() -> StringName:
	for page_name: StringName in _pages:
		if _pages[page_name].visible:
			return page_name
	return &""


func is_continue_enabled() -> bool:
	return not _continue_button.disabled


## The texts of the listed saves, in order (for tests).
func save_texts() -> Array[String]:
	var result: Array[String] = []
	for row: Node in _saves_list.get_children():
		result.append((row.get_child(0) as Button).text)
	return result


## The texts of the choices for a new match: radius, map type, bots, mode, difficulty (for
## tests).
func choice_texts() -> Array[String]:
	return [_radius_label.text, _map_type_button.text, _bots_button.text, _mode_button.text, _difficulty_button.text]


## Sets the map radius as moving the slider would (for tests).
func set_land_radius(land_radius: int) -> void:
	_radius_slider.value = land_radius


func set_seed_text(text: String) -> void:
	_seed_edit.text = text


## Presses a button of the menu by its node name, as a tap would (for tests).
func press(button_name: String) -> void:
	(find_child(button_name, true, false) as Button).pressed.emit()


## E.g. "Runde 12 · Radius 21 · 2 Bots · Klassisch · Normal · 19.11.2026 14:30".
static func summary_text(summary: SaveSummary, map_gen: MapGenSettings) -> String:
	if not summary.is_readable:
		return "%s · nicht lesbar" % summary.save_name
	var parts: PackedStringArray = [
		"Runde %d" % summary.turn,
		"%s, Radius %d" % [map_gen.map_type(summary.map_type_id).display_name, map_gen.land_radius_of(summary.map_radius)],
		"1 Bot" if summary.bot_count == 1 else "%d Bots" % summary.bot_count,
		String(MODE_NAMES.get(summary.game_mode, String(summary.game_mode))).get_slice(":", 0),
		DIFFICULTY_NAMES.get(summary.difficulty, String(summary.difficulty)),
	]
	if summary.is_over:
		parts.append("gewonnen" if summary.is_won else "verloren")
	# The player's own clock, not world time.
	var local: int = summary.saved_at_unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(local)
	parts.append("%02d.%02d.%d %02d:%02d" % [date["day"], date["month"], date["year"], date["hour"], date["minute"]])
	return " · ".join(parts)


func _map_type() -> MapType:
	return _map_gen.map_types[_map_type_index] if not _map_gen.map_types.is_empty() else _map_gen.map_type(&"")


func _build_start_page() -> void:
	var column: VBoxContainer = _page(&"start", "Hexfront")
	_continue_button = _button("Fortsetzen", 520)
	_continue_button.name = "ContinueButton"
	_continue_button.disabled = true
	_continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	column.add_child(_continue_button)
	_saves_button = _button("Gespeicherte Partien", 520)
	_saves_button.name = "SavesButton"
	_saves_button.disabled = true
	_saves_button.pressed.connect(func() -> void: _show_page(&"saves"))
	column.add_child(_saves_button)
	var fresh: Button = _button("Neue Partie", 520)
	fresh.name = "NewGameButton"
	fresh.pressed.connect(func() -> void: _show_page(&"new_game"))
	column.add_child(fresh)


func _build_saves_page() -> void:
	var column: VBoxContainer = _page(&"saves", "Gespeicherte Partien")
	# Many saves scroll instead of leaving the screen.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1110, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_saves_list = VBoxContainer.new()
	_saves_list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_saves_list)
	column.add_child(_back_button("SavesBackButton"))


func _build_new_game_page() -> void:
	var column: VBoxContainer = _page(&"new_game", "Neue Partie")
	_radius_label = Label.new()
	_radius_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radius_label.add_theme_font_size_override(&"font_size", 26)
	column.add_child(_radius_label)
	column.add_child(_build_radius_row())
	# Map type and bots share a row, so the page still fits a phone in landscape.
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", 8)
	column.add_child(pair)
	_map_type_button = _button("", 256)
	_map_type_button.name = "MapTypeButton"
	_map_type_button.pressed.connect(func() -> void:
		_map_type_index = (_map_type_index + 1) % maxi(_map_gen.map_types.size(), 1)
		_refresh_new_game())
	pair.add_child(_map_type_button)
	_bots_button = _button("", 256)
	_bots_button.name = "BotsButton"
	_bots_button.pressed.connect(func() -> void:
		_bot_count += 1
		if _bot_count > NewGameSettings.max_bots(_land_radius, _map_gen):
			_bot_count = NewGameSettings.min_bots()
		_refresh_new_game())
	pair.add_child(_bots_button)
	_mode_button = _button("", 520)
	_mode_button.name = "ModeButton"
	_mode_button.pressed.connect(func() -> void:
		_mode_index = (_mode_index + 1) % MODE_NAMES.size()
		_refresh_new_game())
	column.add_child(_mode_button)
	_difficulty_button = _button("", 520)
	_difficulty_button.name = "DifficultyButton"
	_difficulty_button.pressed.connect(func() -> void:
		_difficulty_index = (_difficulty_index + 1) % Difficulty.all().size()
		_refresh_new_game())
	column.add_child(_difficulty_button)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "Seed (leer lassen für Zufall)"
	_seed_edit.custom_minimum_size = Vector2(520, 64)
	_seed_edit.add_theme_font_size_override(&"font_size", 24)
	_seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	column.add_child(_seed_edit)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	column.add_child(row)
	row.add_child(_back_button("NewGameBackButton", 256))
	var start: Button = _button("Starten", 256)
	start.name = "StartButton"
	start.pressed.connect(func() -> void: new_game_pressed.emit(settings()))
	row.add_child(start)
	_refresh_new_game()


## The map radius: a slider for big jumps, − and + for single steps, and the number. A slow
## map is marked, since big maps take long on a phone.
func _build_radius_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var down: Button = _button("−", BUTTON_HEIGHT)
	down.name = "RadiusDownButton"
	down.pressed.connect(func() -> void: _radius_slider.value -= 1)
	row.add_child(down)
	_radius_slider = HSlider.new()
	_radius_slider.name = "RadiusSlider"
	_radius_slider.min_value = _map_gen.land_radius_min
	_radius_slider.max_value = _map_gen.land_radius_max
	_radius_slider.step = 1
	_radius_slider.value = _land_radius
	# With − and + as wide as the buttons below.
	_radius_slider.custom_minimum_size = Vector2(520 - 2 * BUTTON_HEIGHT - 16, BUTTON_HEIGHT)
	_radius_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_radius_slider.value_changed.connect(func(value: float) -> void:
		_land_radius = _map_gen.clamp_land_radius(roundi(value))
		_bot_count = clampi(_bot_count, NewGameSettings.min_bots(), NewGameSettings.max_bots(_land_radius, _map_gen))
		_refresh_new_game())
	row.add_child(_radius_slider)
	var up: Button = _button("+", BUTTON_HEIGHT)
	up.name = "RadiusUpButton"
	up.pressed.connect(func() -> void: _radius_slider.value += 1)
	row.add_child(up)
	return row


func _refresh_new_game() -> void:
	if _radius_label == null:
		return
	var slow: bool = _land_radius >= _map_gen.land_radius_slow
	_radius_label.text = "Kartenradius: %d%s" % [_land_radius, " · langsam" if slow else ""]
	_radius_label.add_theme_color_override(&"font_color", Color(1.0, 0.7, 0.3) if slow else Color.WHITE)
	_map_type_button.text = _map_type().display_name
	_bots_button.text = "1 Bot" if _bot_count == 1 else "%d Bots" % _bot_count
	_mode_button.text = "Modus: %s" % MODE_NAMES.values()[_mode_index]
	_difficulty_button.text = "Schwierigkeit: %s" % DIFFICULTY_NAMES[Difficulty.all()[_difficulty_index]]


## A centred column with a title; the pages of the menu are such columns.
func _page(page_name: StringName, title: String) -> VBoxContainer:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	center.add_child(column)
	var label: Label = Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 44)
	column.add_child(label)
	_pages[page_name] = center
	return column


func _show_page(page_name: StringName) -> void:
	for other: StringName in _pages:
		_pages[other].visible = other == page_name


func _back_button(node_name: String, width: float = 520) -> Button:
	var back: Button = _button("Zurück", width)
	back.name = node_name
	back.pressed.connect(func() -> void: _show_page(&"start"))
	return back


static func _button(text: String, width: float) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 26)
	return button
