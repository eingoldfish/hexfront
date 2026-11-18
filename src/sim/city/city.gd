class_name City
extends RefCounted
## A city on the world map (ADR 0018). It stands on one tile, belongs to a player or to
## nobody, and owns a territory around it (see Territory).

## Owner of a neutral city: no player has this id.
const NO_OWNER: int = -1
const FIRST_LEVEL: int = 1
## Upper bound for saved levels; how many levels exist is content (CityRules).
const MAX_LEVEL: int = 100

var id: int = 0
var hex: Vector2i = Vector2i.ZERO
var owner_id: int = NO_OWNER
## A player's first city. Decides the classic victory (ADR 0023).
var is_capital: bool = false
var level: int = FIRST_LEVEL
## Ids of the improvements chosen at its upgrades (CityImprovement), in that order.
var improvements: Array[StringName] = []
## Improvements the owner may still choose for upgrades already paid.
var open_choices: int = 0


static func create(city_id: int, position: Vector2i, owner: int, capital: bool) -> City:
	var city: City = City.new()
	city.id = city_id
	city.hex = position
	city.owner_id = owner
	city.is_capital = capital
	return city


func is_neutral() -> bool:
	return owner_id == NO_OWNER


func to_dict() -> Dictionary:
	return {
		"id": id,
		"hex": [hex.x, hex.y],
		"owner_id": owner_id,
		"is_capital": is_capital,
		"level": level,
		"improvements": improvements.map(func(id: StringName) -> String: return String(id)),
		"open_choices": open_choices,
	}


static func is_valid_dict(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_int_array(data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS)
		and DictCheck.has_int(data, "owner_id", NO_OWNER, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "is_capital", TYPE_BOOL)
		and DictCheck.has_int(data, "level", FIRST_LEVEL, MAX_LEVEL)
		and DictCheck.has_int(data, "open_choices", 0, MAX_LEVEL)
		and DictCheck.has_type(data, "improvements", TYPE_ARRAY)
		and (data["improvements"] as Array).all(func(id: Variant) -> bool: return id is String)
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> City:
	var position: Array = data["hex"]
	var city: City = create(
		int(data["id"]), Vector2i(int(position[0]), int(position[1])), int(data["owner_id"]),
		bool(data["is_capital"])
	)
	city.level = int(data["level"])
	city.open_choices = int(data["open_choices"])
	for improvement_id: String in data["improvements"]:
		city.improvements.append(StringName(improvement_id))
	return city
