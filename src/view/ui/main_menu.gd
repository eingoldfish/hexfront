class_name MainMenu
extends Control
## The main menu (ADR 0023, question D): continue the latest match, pick up an older one,
## or start a new one with map size, number of bots, game mode, difficulty and seed.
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

var _map_sizes: Array[MapSizePreset] = []
var _size_index: int = 0
var _bot_count: int = 1
var _mode_index: int = 0
var _difficulty_index: int = 1

var _pages: Dictionary[StringName, Control] = {}
var _continue_button: Button
var _saves_button: Button
var _saves_list: VBoxContainer
var _size_button: Button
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


## Sets the sizes a new match can have; the middle one is preselected.
func set_map_sizes(sizes: Array[MapSizePreset]) -> void:
	_map_sizes = sizes
	@warning_ignore("integer_division")
	_size_index = sizes.size() / 2
	_bot_count = clampi(2, NewGameSettings.min_bots(_size()), NewGameSettings.max_bots(_size()))
	_refresh_new_game()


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
		var open: Button = _button(summary_text(summary, _map_sizes), 900)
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
	result.map_size = _size()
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


## The texts of the choices for a new match: size, bots, mode, difficulty (for tests).
func choice_texts() -> Array[String]:
	return [_size_button.text, _bots_button.text, _mode_button.text, _difficulty_button.text]


func set_seed_text(text: String) -> void:
	_seed_edit.text = text


## Presses a button of the menu by its node name, as a tap would (for tests).
func press(button_name: String) -> void:
	(find_child(button_name, true, false) as Button).pressed.emit()


## E.g. "Runde 12 · Mittel · 2 Bots · Klassisch · Normal · 19.11.2026 14:30".
static func summary_text(summary: SaveSummary, sizes: Array[MapSizePreset]) -> String:
	if not summary.is_readable:
		return "%s · nicht lesbar" % summary.save_name
	var size_name: String = "Radius %d" % summary.map_radius
	for size: MapSizePreset in sizes:
		# Saves from before the open sea around the land hold the land radius alone.
		if size.map_radius() == summary.map_radius or size.radius == summary.map_radius:
			size_name = size.display_name
	var parts: PackedStringArray = [
		"Runde %d" % summary.turn,
		size_name,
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


func _size() -> MapSizePreset:
	return _map_sizes[_size_index] if not _map_sizes.is_empty() else MapSizePreset.new()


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
	_size_button = _button("", 520)
	_size_button.name = "SizeButton"
	_size_button.pressed.connect(func() -> void:
		_size_index = (_size_index + 1) % maxi(_map_sizes.size(), 1)
		_bot_count = clampi(_bot_count, NewGameSettings.min_bots(_size()), NewGameSettings.max_bots(_size()))
		_refresh_new_game())
	column.add_child(_size_button)
	_bots_button = _button("", 520)
	_bots_button.name = "BotsButton"
	_bots_button.pressed.connect(func() -> void:
		_bot_count += 1
		if _bot_count > NewGameSettings.max_bots(_size()):
			_bot_count = NewGameSettings.min_bots(_size())
		_refresh_new_game())
	column.add_child(_bots_button)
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


func _refresh_new_game() -> void:
	if _size_button == null:
		return
	_size_button.text = "Karte: %s" % _size().display_name
	_bots_button.text = "Gegner: %s" % ("1 Bot" if _bot_count == 1 else "%d Bots" % _bot_count)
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
