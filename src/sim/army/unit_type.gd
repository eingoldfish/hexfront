class_name UnitType
extends Resource
## A kind of troop, e.g. infantry. Values live in data/units/*.tres (CLAUDE.md rule 6).
## The world map uses the values here; everything about battles is in `battle` (ADR 0016).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Movement points per turn; terrain costs are paid from these (ADR 0005).
@export var movement_points: int = 0
## Tiles within this distance are in sight (ADR 0007).
@export var sight_radius: int = 0
## Mountains may only be entered by armies whose every unit has this (ADR 0005).
@export var can_enter_mountains: bool = false
@export_group("Training")
## Cities can train this troop (ADR 0020). False for troops that only exist by other rules,
## like the militia.
@export var is_trainable: bool = false
## Resource id -> amount, paid when the order is given.
@export var cost: Dictionary[StringName, int] = {}
## Turns from the order until the troop stands in the city, at least 1.
@export var training_turns: int = 1

@export_group("Battle")
## The battle part, put together from building blocks. Every unit type in the game has one.
@export var battle: UnitBattleProfile

@export_group("Ranged strike")
## How many tiles away this troop fires on the world map (ADR 0028); 0: it has no ranged
## weapon. How well it hits comes from its attack in battle (CLAUDE.md rule 5).
@export var ranged_strike_range: int = 0
## Figures one hit kills, by tag of the target troop; a target with none of these tags loses
## one figure.
@export var ranged_strike_kills: Dictionary[StringName, int] = {}


## Figures a full troop of this type has; 1 for a type without battle part.
func full_figures() -> int:
	return battle.figures if battle != null else 1


func has_ranged_strike() -> bool:
	return ranged_strike_range > 0 and ranged_strike_accuracy() > 0


## Accuracy in percent of the attack this troop reaches farthest with in battle.
func ranged_strike_accuracy() -> int:
	var best: AttackAbility = ranged_strike_attack()
	return best.accuracy_percent if best != null else 0


## The attack this troop reaches farthest with in battle. Its guns fire the same shells
## from beyond the battle site (ADR 0028, H). Null if it has none.
func ranged_strike_attack() -> AttackAbility:
	var best: AttackAbility = null
	if battle != null:
		for ability: BattleAbility in battle.abilities:
			var attack: AttackAbility = ability as AttackAbility
			if attack != null and (best == null or attack.max_reach() > best.max_reach()):
				best = attack
	return best


## Figures one hit kills on a troop with these tags: the most any of them allows, at least 1.
func ranged_strike_kills_against(target_tags: Array[StringName]) -> int:
	var kills: int = 1
	for tag: StringName in target_tags:
		kills = maxi(kills, ranged_strike_kills.get(tag, 1))
	return kills
