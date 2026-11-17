class_name UnitBattleProfile
extends Resource
## The battle part of a unit type, put together from building blocks (ADR 0016): base
## values, tags, a list of abilities and a behaviour that says how a figure decides on its
## own (ADR 0017).
##
## Distances are centimetres, times are simulation steps (ADR 0015: integers only).

## Figures a full troop has. A figure is one element that acts on its own: a soldier, a
## rider with horse, a gun with its crew (ADR 0015, question C).
@export var figures: int = 0
@export var hit_points_per_figure: int = 0
## Centimetres a figure moves per simulation step on open ground.
@export var speed: int = 0
## Space a figure takes up, as the radius of a circle.
@export var radius: int = 0
## Free marks such as foot, mounted, gun. Wherever a rule depends on the kind of troop it
## asks for a tag, never for the troop's id, so a new troop with a known tag just works.
@export var tags: Array[StringName] = []
@export var abilities: Array[BattleAbility] = []
## How a figure of this troop decides on its own (ADR 0017). Without one it only stands.
@export var behavior: FigureBehavior
## Corrects the strength the computed battle derives from the values above, for what the
## derivation cannot see, such as speed or range (ADR 0015, question A2). 100 changes nothing.
@export var auto_resolve_percent: int = 100


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


## Damage in hundredths of a hit point one figure is expected to deal in `steps` steps to
## targets with these tags, using its best ability against them.
func expected_damage_x100(target_tags: Array[StringName], steps: int) -> int:
	var best: int = 0
	for ability: BattleAbility in abilities:
		best = maxi(best, ability.expected_damage_x100(target_tags, steps))
	return best


## What is wrong with the values, one line per problem; empty if the troop can fight.
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if figures < 1:
		found.append("figures must be at least 1")
	if hit_points_per_figure < 1:
		found.append("hit_points_per_figure must be at least 1")
	if speed < 0:
		found.append("speed must not be negative")
	if radius < 1:
		found.append("radius must be at least 1")
	if auto_resolve_percent < 1:
		found.append("auto_resolve_percent must be at least 1")
	if tags.is_empty():
		found.append("needs at least one tag")
	if behavior != null:
		for problem: String in behavior.problems():
			found.append("behaviour: %s" % problem)
	for i: int in abilities.size():
		if abilities[i] == null:
			found.append("ability %d is empty" % i)
			continue
		for problem: String in abilities[i].problems():
			found.append("ability %d (%s): %s" % [i, abilities[i].id, problem])
	return found
