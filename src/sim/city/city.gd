class_name City
extends RefCounted
## A city on the world map (ADR 0018). It stands on one tile, belongs to a player or to
## nobody, and owns a territory around it (see Territory).

## Owner of a neutral city: no player has this id.
const NO_OWNER: int = -1
const FIRST_LEVEL: int = 1
## Upper bound for saved levels; how many levels exist is content (CityRules).
const MAX_LEVEL: int = 100
## Upper bound for saved training times.
const MAX_TRAINING_TURNS: int = 1000
## Morale not worked out yet: a new or newly conquered city takes its target (Morale).
const MORALE_UNSET: int = -1
## Upper bound for saved morale; the scale itself is content (MoraleRules).
const MAX_MORALE: int = 1000
const NEVER_CONQUERED: int = 0

## Counts every change of a city's id, tile or level, in any match. Lookups worked out from
## the cities (GameState's city index, Territory) are kept until this or the number of cities
## changes. Only caches read it, so it never touches what a match plays out.
static var layout_changes: int = 0

var id: int = 0:
	set(value):
		id = value
		City.layout_changes += 1
var hex: Vector2i = Vector2i.ZERO:
	set(value):
		hex = value
		City.layout_changes += 1
var owner_id: int = NO_OWNER
## A player's first city. Decides the classic victory (ADR 0023).
var is_capital: bool = false
## The player whose capital this is, whoever owns it now; NO_OWNER for other cities.
var capital_of: int = NO_OWNER
var level: int = FIRST_LEVEL:
	set(value):
		level = value
		City.layout_changes += 1
## Ids of the improvements chosen at its upgrades (CityImprovement), in that order.
var improvements: Array[StringName] = []
## Improvements the owner may still choose for upgrades already paid.
var open_choices: int = 0
## The troop being trained here (UnitType id), or empty if the city trains nothing.
var training_unit_id: StringName = &""
## Turns until it is ready. 0 with a troop set: ready, but there was no room for it yet.
var training_turns_left: int = 0
## Train the same troop again whenever one is done, as long as the owner can pay.
var repeat_training: bool = false
## How content the people are with their owner (ADR 0027); MORALE_UNSET until first worked
## out. Neutral cities have none.
var morale: int = MORALE_UNSET
## The round the city was last taken by force, or NEVER_CONQUERED.
var conquered_round: int = NEVER_CONQUERED


static func create(city_id: int, position: Vector2i, owner: int, capital: bool) -> City:
	var city: City = City.new()
	city.id = city_id
	city.hex = position
	city.owner_id = owner
	city.is_capital = capital
	city.capital_of = owner if capital else NO_OWNER
	return city


func is_training() -> bool:
	return training_unit_id != &""


func clear_training() -> void:
	training_unit_id = &""
	training_turns_left = 0
	repeat_training = false


func is_neutral() -> bool:
	return owner_id == NO_OWNER


func to_dict() -> Dictionary:
	return {
		"id": id,
		"hex": [hex.x, hex.y],
		"owner_id": owner_id,
		"is_capital": is_capital,
		"capital_of": capital_of,
		"level": level,
		"improvements": improvements.map(func(id: StringName) -> String: return String(id)),
		"open_choices": open_choices,
		"training_unit_id": String(training_unit_id),
		"training_turns_left": training_turns_left,
		"repeat_training": repeat_training,
		"morale": morale,
		"conquered_round": conquered_round,
	}


static func is_valid_dict(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_int(data, "owner_id", NO_OWNER, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "is_capital", TYPE_BOOL)
		and DictCheck.has_int(data, "capital_of", NO_OWNER, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int(data, "level", FIRST_LEVEL, MAX_LEVEL)
		and DictCheck.has_int(data, "open_choices", 0, MAX_LEVEL)
		and DictCheck.has_type(data, "training_unit_id", TYPE_STRING)
		and DictCheck.has_int(data, "training_turns_left", 0, MAX_TRAINING_TURNS)
		and DictCheck.has_type(data, "repeat_training", TYPE_BOOL)
		and DictCheck.has_type(data, "improvements", TYPE_ARRAY)
		and (data["improvements"] as Array).all(func(id: Variant) -> bool: return id is String)
		# Saves from before morale (ADR 0027) have neither.
		and (not data.has("morale") or DictCheck.has_int(data, "morale", MORALE_UNSET, MAX_MORALE))
		and (not data.has("conquered_round") or DictCheck.has_int(data, "conquered_round", NEVER_CONQUERED, DictCheck.MAX_SAFE_JSON_INT))
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> City:
	var position: Array = data["hex"]
	var city: City = create(
		int(data["id"]), Vector2i(int(position[0]), int(position[1])), int(data["owner_id"]),
		bool(data["is_capital"])
	)
	city.level = int(data["level"])
	city.capital_of = int(data["capital_of"])
	city.open_choices = int(data["open_choices"])
	city.training_unit_id = StringName(String(data["training_unit_id"]))
	city.training_turns_left = int(data["training_turns_left"])
	city.repeat_training = bool(data["repeat_training"])
	city.morale = int(data.get("morale", MORALE_UNSET))
	city.conquered_round = int(data.get("conquered_round", NEVER_CONQUERED))
	for improvement_id: String in data["improvements"]:
		city.improvements.append(StringName(improvement_id))
	return city
