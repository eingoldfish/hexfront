class_name BattleSiteRules
extends Resource
## Size and make-up of battle sites (ADR 0014). Loaded from data/battle/site_rules.tres.
## All distances are centimetres. These are start values to be tuned on the phone.

const DEFAULT_PATH: String = "res://data/battle/site_rules.tres"

@export_group("Size")
## Centre to corner of the hexagon. 8000 gives about 140 x 160 metres.
@export var radius_cm: int = 8000
## Edge of one grid cell. The simulation asks the grid about speed, cover, sight and height.
@export var cell_cm: int = 200

@export_group("Ground")
@export var terrains: Array[BattleTerrainType] = []
## Which of `terrains` the generator uses for what.
@export var open_terrain_id: StringName = &""
@export var forest_terrain_id: StringName = &""
@export var river_terrain_id: StringName = &""
@export var water_terrain_id: StringName = &""

@export_group("Forest")
## Size of forest patches and clearings.
@export var forest_patch_cm: int = 2400
## Roughly this share of a forest tile is wooded.
@export_range(0, 100) var forest_tile_percent: int = 45
## Even a tile without forest has the odd small grove.
@export_range(0, 100) var open_tile_forest_percent: int = 6
## A neighbouring forest tile reaches this far in, thinning out towards the middle.
@export var edge_forest_depth_cm: int = 3500
@export_range(0, 100) var edge_forest_percent: int = 75

@export_group("River and shore")
@export var river_width_cm: int = 700
## Distance of the river's middle from the edge it belongs to. An attacker coming over that
## edge starts between edge and river and has to cross it.
@export var river_inset_cm: int = 3200
## How far the river swings to either side, and over what length.
@export var river_meander_cm: int = 400
@export var river_bend_cm: int = 3000
## Water of a neighbouring lake or sea reaches this far in, give or take the wobble.
@export var shore_depth_cm: int = 1400
@export var shore_wobble_cm: int = 400

@export_group("Height")
## Size of the plateau in the middle of a tile with height steps, give or take the wobble.
@export var plateau_radius_cm: int = 3000
@export var plateau_wobble_cm: int = 700
## Ways up. At least two, so a plateau is no unstormable bottleneck (ADR 0014, D4).
@export var ramp_count: int = 2
@export var ramp_width_cm: int = 900
## How far a ramp reaches to either side of the wall.
@export var ramp_length_cm: int = 800

@export_group("Obstacles")
@export var obstacles: Array[BattleObstacleType] = []
## One obstacle may stand in each square of this size on open ground …
@export var obstacle_spacing_cm: int = 700
## … with this chance.
@export_range(0, 100) var obstacle_percent: int = 30

@export_group("Town")
## A site on a city tile gets houses of this obstacle kind around the defender's start
## (ADR 0018, question J) …
@export var town_house_id: StringName = &""
## … up to this far from it …
@export var town_radius_cm: int = 0
## … at most one per square of this size, with this chance.
@export var town_house_spacing_cm: int = 0
@export_range(0, 100) var town_house_percent: int = 0

@export_group("Town wall")
## A walled city gets a ring of this obstacle kind around the town (ADR 0018) …
@export var wall_obstacle_id: StringName = &""
## … this far from the defender's start, one piece every `wall_piece_spacing_cm` …
@export var wall_radius_cm: int = 0
@export var wall_piece_spacing_cm: int = 0
## … with this many gates of this width, spread evenly around the ring.
@export var wall_gate_count: int = 0
@export var wall_gate_width_cm: int = 0

@export_group("Deployment")
## The attacker starts this far in from the edge they came over.
@export var attacker_inset_cm: int = 1100
## Kept free of obstacles around every place troops may start.
@export var deploy_clear_radius_cm: int = 1200


static func load_default() -> BattleSiteRules:
	return load(DEFAULT_PATH) as BattleSiteRules


## Index of the terrain with this id, or -1.
func terrain_index(terrain_id: StringName) -> int:
	for i: int in terrains.size():
		if terrains[i].id == terrain_id:
			return i
	return -1


## Centre to the middle of an edge.
func apothem_cm() -> int:
	return radius_cm * 866 / 1000


## Index of an obstacle kind in `obstacles`, or -1.
func obstacle_index(obstacle_id: StringName) -> int:
	for i: int in obstacles.size():
		if obstacles[i].id == obstacle_id:
			return i
	return -1


## What is wrong with the values, one line per problem; empty if sites can be generated.
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if radius_cm < 1000 or cell_cm < 10 or cell_cm > radius_cm / 10:
		found.append("radius_cm and cell_cm do not give a usable grid")
	for terrain_id: StringName in [open_terrain_id, forest_terrain_id, river_terrain_id, water_terrain_id]:
		if terrain_index(terrain_id) < 0:
			found.append("no terrain with id '%s'" % terrain_id)
	if terrains.size() > 255:
		found.append("more than 255 terrain kinds")
	if ramp_count < 1 or ramp_count > 12:
		found.append("ramp_count must be 1..12")
	if plateau_radius_cm - plateau_wobble_cm <= deploy_clear_radius_cm:
		found.append("the plateau must always hold the defender's start")
	if obstacle_spacing_cm < cell_cm:
		found.append("obstacle_spacing_cm must be at least one cell")
	for obstacle: BattleObstacleType in obstacles:
		# Weight 0 is fine: such a kind is only placed on purpose, never scattered.
		if obstacle == null or obstacle.radius_cm < 1 or obstacle.weight < 0:
			found.append("an obstacle kind has no radius or a negative weight")
	if town_house_id != &"":
		if obstacle_index(town_house_id) < 0:
			found.append("no obstacle with id '%s' for town houses" % town_house_id)
		if town_house_spacing_cm < cell_cm or town_radius_cm < 1:
			found.append("town_house_spacing_cm and town_radius_cm must be set for town houses")
	if wall_obstacle_id != &"":
		if obstacle_index(wall_obstacle_id) < 0:
			found.append("no obstacle with id '%s' for the town wall" % wall_obstacle_id)
		if wall_gate_count < 1 or wall_gate_width_cm < 2 * cell_cm or wall_piece_spacing_cm < 1:
			found.append("a town wall needs gates at least two cells wide and a piece spacing")
		if wall_radius_cm <= deploy_clear_radius_cm:
			found.append("the town wall must lie outside the defender's start")
	return found
