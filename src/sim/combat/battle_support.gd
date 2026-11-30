class_name BattleSupport
extends RefCounted
## An army's guns that stand beyond the battle site and can fire into it once (ADR 0028, H).
## The player calls them with a button and a point; a bot's guns fire at the start of the
## battle. Every gun sends one shell, a few steps apart, scattered around the point.
##
## Plain state, held by BattleSim.

## The army on the world map whose guns these are.
var army_id: int = 0
## The side they support: BattleFigure.ATTACKER or DEFENDER.
var side: int = 0
## One entry per gun: the attack it fires.
var shells: Array[AttackAbility] = []
## Where the shells come from: the edge of the site that faces the guns on the map.
var from_point: Vector2i = Vector2i.ZERO
## Fires on its own at the start instead of waiting for the player's call.
var fires_by_itself: bool = false
var is_used: bool = false
## Where they were called to, and the step the last shell lands.
var target_point: Vector2i = Vector2i.ZERO
var last_landing_step: int = 0


## The guns of `army` that can fire into a battle; null if it has none.
static func of_army(army: Army, units: UnitCatalog, support_side: int) -> BattleSupport:
	var support: BattleSupport = BattleSupport.new()
	support.army_id = army.id
	support.side = support_side
	for unit: Unit in army.units:
		var type: UnitType = units.find(unit.type_id)
		if not type.has_ranged_strike():
			continue
		for _gun: int in unit.figures:
			support.shells.append(type.ranged_strike_attack())
	return support if not support.shells.is_empty() else null


## How wide one shell hits: the largest blast of its guns.
func blast_radius() -> int:
	var radius: int = 0
	for shell: AttackAbility in shells:
		radius = maxi(radius, shell.blast_radius)
	return radius
