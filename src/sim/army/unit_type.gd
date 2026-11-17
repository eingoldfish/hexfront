class_name UnitType
extends Resource
## A kind of troop, e.g. infantry. Values live in data/units/*.tres (CLAUDE.md rule 6).
##
## In a battle a troop is a squad of several figures that acts as one body (ADR 0009). Close
## combat (bayonets, sabres) is a weapon with a very short range, not a rule of its own. The
## battle values below follow ADR 0010. Distances are centimetres and times are battle steps
## (10 per second), all whole numbers, so a battle runs the same on every device.

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""

@export_group("World map")
## Movement points per turn; terrain costs are paid from these (ADR 0005).
@export var movement_points: int = 0
## Tiles within this distance are in sight (ADR 0007).
@export var sight_radius: int = 0
## Mountains may only be entered by armies whose every unit has this (ADR 0005).
@export var can_enter_mountains: bool = false

@export_group("Battle")
## What others shoot at when they shoot at this troop; see `effectiveness`.
@export var target_class: StringName = &""
## Figures in a full squad. Each living figure fires, so losses weaken the squad.
@export var figures: int = 0
@export var hit_points_per_figure: int = 0
## Centimetres per battle step.
@export var battle_speed: int = 0
## Closest and farthest distance it can fire at, in centimetres.
@export var range_min: int = 0
@export var range_max: int = 0
## Battle steps between two salvos.
@export var fire_interval: int = 0
## Chance in percent that one figure hits a target in the open.
@export var accuracy_percent: int = 0
## Damage of one hit before `effectiveness`.
@export var damage: int = 0
## Battle steps the squad must stand still after moving before it can fire.
@export var setup_time: int = 0
## Radius in centimetres around the point of impact that is hit; 0 for aimed fire.
@export var blast_radius: int = 0
## True if it fires in an arc over whatever stands in between (howitzers, mortars). Cannons
## fire directly and need a free line of sight like muskets do (ADR 0011).
@export var indirect_fire: bool = false
## Damage in percent against each target class. A class that is not listed takes 100.
@export var effectiveness: Dictionary[StringName, int] = {}


## Hit points of a full squad.
func max_hit_points() -> int:
	return figures * hit_points_per_figure


## Damage in percent against troops of this target class.
func effectiveness_against(other_class: StringName) -> int:
	return effectiveness.get(other_class, 100)


## Living figures of a squad with this many hit points: a figure falls out each time the
## squad has lost one figure's worth.
func figures_alive(hit_points: int) -> int:
	if hit_points <= 0 or hit_points_per_figure <= 0:
		return 0
	@warning_ignore("integer_division")
	return mini(figures, (hit_points + hit_points_per_figure - 1) / hit_points_per_figure)
