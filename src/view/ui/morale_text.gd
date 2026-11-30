class_name MoraleText
extends RefCounted
## The morale of a city in the player's words (ADR 0027, H): one line for the city bar and
## the factors as a list.

const RISING: String = "↑"
const FALLING: String = "↓"
const STEADY: String = "→"


## E.g. "Moral 42 ↓ · Besatzung 0 von 2 · Unruhe" or "Moral 75 → · keine Besatzung nötig".
static func line(state: GameState, city: City) -> String:
	var now: int = Morale.current(state, city)
	var next: int = Morale.next_value(state, city)
	var arrow: String = RISING if next > now else FALLING if next < now else STEADY
	var parts: PackedStringArray = ["Moral %d %s" % [now, arrow]]
	var needed: int = Morale.required_garrison(state, city)
	if needed == 0:
		parts.append("keine Besatzung nötig")
	else:
		parts.append("Besatzung %d von %d" % [mini(Morale.garrison(state, city), needed), needed])
	if Morale.has_unrest(state, city):
		parts.append("Unruhe")
	return " · ".join(parts)


## The factors of the city's target, one line each, then the target and what follows from
## the morale now.
static func factor_lines(state: GameState, city: City) -> Array[String]:
	var rules: MoraleRules = state.rules.morale
	var lines: Array[String] = []
	for factor: Morale.Factor in Morale.factors(state, city):
		lines.append("%s %s" % [factor_name(state, factor), _signed(factor.amount)])
	lines.append("Ziel %d, die Moral folgt um höchstens %d je Runde" % [Morale.target(state, city), rules.drift_per_round])
	var missing: int = Morale.missing_troops(state, city)
	if missing > 0:
		lines.append("Unruhe: %s, %s je Runde" % [
			"1 Truppe fehlt" if missing == 1 else "%d Truppen fehlen" % missing,
			_signed(-missing * rules.unrest_penalty_per_missing_troop),
		])
	if Morale.tax_percent(state, city) < 100:
		lines.append("Moral unter %d: nur %d %% Steuer" % [rules.low_morale_below, Morale.tax_percent(state, city)])
	return lines


static func factor_name(state: GameState, factor: Morale.Factor) -> String:
	match factor.id:
		Morale.BASE:
			return "Grundwert"
		Morale.CONQUERED:
			return "Erobert"
		Morale.CAPITAL:
			return "Hauptstadt"
		Morale.HUNGER:
			return "Hunger, keine Nahrung im Vorrat"
		Morale.ENEMY_IN_TERRITORY:
			return "Feindliche Armee im Gebiet"
		Morale.DISTANCE:
			return "Entfernung zur Hauptstadt"
		Morale.IMPROVEMENT:
			var improvement: CityImprovement = state.rules.city.find_improvement(factor.improvement_id)
			return improvement.display_name if improvement != null else String(factor.improvement_id)
	return String(factor.id)


## "+15", "−20" with a real minus sign.
static func _signed(amount: int) -> String:
	return "+%d" % amount if amount >= 0 else "−%d" % -amount
