class_name BattleSiteGenerator
extends RefCounted
## Builds the battle site of a world map tile (ADR 0014).
##
## The tile sets the guidelines (BattleSiteProfile); within them every site is its own
## place. The method is the one terrain generators like Minecraft's use: smooth random
## fields (BattleNoise) laid over the site, and each feature is "wherever its field is above
## a threshold". The guidelines move the thresholds: a forest tile is mostly above it, a tile
## next to a forest only near that side, open land hardly anywhere.
##
## Features are added in separate steps, one function each; a new kind of feature is a new
## step. The same tile always gives the same site (ADR 0014, question F), because the random
## numbers are derived from the match seed and the tile's coordinates.

## Twelve directions around the centre, times 1000, for placing ramps.
const _RAMP_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1000, 0), Vector2i(866, 500), Vector2i(500, 866), Vector2i(0, 1000),
	Vector2i(-500, 866), Vector2i(-866, 500), Vector2i(-1000, 0), Vector2i(-866, -500),
	Vector2i(-500, -866), Vector2i(0, -1000), Vector2i(500, -866), Vector2i(866, -500),
]


## The site of the tile `hex` in this match.
static func for_tile(state: GameState, hex: Vector2i) -> BattleSite:
	var profile: BattleSiteProfile = BattleSiteProfile.from_tile(state.map, hex)
	var city: City = state.city_at(hex)
	profile.has_town = city != null
	profile.has_wall = city != null and state.rules.city.has_wall(city)
	return generate(profile, state.rules.battle_site, state.rng.derive("site:%d:%d" % [hex.x, hex.y]))


static func generate(profile: BattleSiteProfile, rules: BattleSiteRules, rng: GameRng) -> BattleSite:
	var site: BattleSite = BattleSite.create(rules, profile)
	# One field per feature, each with its own seed, drawn in a fixed order.
	var forest_field: BattleNoise = BattleNoise.new(rng.next_u32())
	var plateau_field: BattleNoise = BattleNoise.new(rng.next_u32())
	var water_field: BattleNoise = BattleNoise.new(rng.next_u32())
	_raise_plateau(site, plateau_field)
	_grow_forest(site, forest_field)
	_run_rivers(site, water_field)
	_flood_shores(site, water_field)
	_build_ramps(site, rng)
	_build_town(site, rng)
	_build_wall(site, rng)
	_scatter_obstacles(site, rng)
	return site


## A plateau in the middle of a tile with height: a rough circle whose rim moves in and out
## with the field. The defender starts on it (ADR 0014, question G).
static func _raise_plateau(site: BattleSite, field: BattleNoise) -> void:
	if site.profile.height_steps <= 0:
		return
	var rules: BattleSiteRules = site.rules
	for cell: Vector2i in _inside_cells(site):
		var point: Vector2i = site.cell_center(cell)
		var rim: int = rules.plateau_radius_cm + _swing(field.at(point.x, point.y, rules.plateau_radius_cm), rules.plateau_wobble_cm)
		if point.x * point.x + point.y * point.y < rim * rim:
			site.set_level(cell, 1)


## Forest wherever the forest field is high enough. How high is "enough" follows from the
## share of the site that should be wooded: the field's values are ranked, and a cell is
## forest if its value is among the top so-many percent. So the share is right whatever the
## field looks like, and only where the forest lies differs from site to site.
static func _grow_forest(site: BattleSite, field: BattleNoise) -> void:
	var rules: BattleSiteRules = site.rules
	var forest: int = rules.terrain_index(rules.forest_terrain_id)
	var base_percent: int = rules.forest_tile_percent if site.profile.has_forest else rules.open_tile_forest_percent
	var apothem: int = rules.apothem_cm()
	var cells: Array[Vector2i] = _inside_cells(site)
	var values: Array[int] = []
	for cell: Vector2i in cells:
		var point: Vector2i = site.cell_center(cell)
		values.append(field.layered(point.x, point.y, rules.forest_patch_cm))
	var ranked: Array[int] = values.duplicate()
	ranked.sort()
	for i: int in cells.size():
		var point: Vector2i = site.cell_center(cells[i])
		var percent: int = base_percent
		# A wooded neighbour: dense at that side, thinning out towards the middle.
		for side: int in BattleSiteProfile.SIDES:
			if not site.profile.forest_sides[side]:
				continue
			var into_strip: int = BattleSite.side_distance(point, BattleSite.SIDE_NORMALS[side]) - (apothem - rules.edge_forest_depth_cm)
			if into_strip > 0:
				percent = maxi(percent, rules.edge_forest_percent * into_strip / rules.edge_forest_depth_cm)
		# Share of the site with a lower field value than this cell, in percent.
		var below: int = ranked.bsearch(values[i]) * 100 / ranked.size()
		if below >= 100 - percent:
			site.set_terrain(cells[i], forest)


## A river along every side of the tile that has one: a band a little inside the site that
## swings from side to side. Whoever attacks over that side has to cross it.
static func _run_rivers(site: BattleSite, field: BattleNoise) -> void:
	var rules: BattleSiteRules = site.rules
	var river: int = rules.terrain_index(rules.river_terrain_id)
	var middle: int = rules.apothem_cm() - rules.river_inset_cm
	for side: int in BattleSiteProfile.SIDES:
		if not site.profile.river_sides[side]:
			continue
		var normal: Vector2i = BattleSite.SIDE_NORMALS[side]
		var along: Vector2i = Vector2i(-normal.y, normal.x)
		for cell: Vector2i in _inside_cells(site):
			var point: Vector2i = site.cell_center(cell)
			var bend: int = _swing(field.at(BattleSite.side_distance(point, along), side * 100003, rules.river_bend_cm), rules.river_meander_cm)
			if absi(BattleSite.side_distance(point, normal) - middle - bend) * 2 <= rules.river_width_cm:
				site.set_terrain(cell, river)
				site.set_level(cell, 0)


## Water at every side whose neighbour is a lake or the sea. Nobody can enter it.
static func _flood_shores(site: BattleSite, field: BattleNoise) -> void:
	var rules: BattleSiteRules = site.rules
	var water: int = rules.terrain_index(rules.water_terrain_id)
	var apothem: int = rules.apothem_cm()
	for side: int in BattleSiteProfile.SIDES:
		if not site.profile.shore_sides[side]:
			continue
		var normal: Vector2i = BattleSite.SIDE_NORMALS[side]
		var along: Vector2i = Vector2i(-normal.y, normal.x)
		for cell: Vector2i in _inside_cells(site):
			var point: Vector2i = site.cell_center(cell)
			var wobble: int = _swing(field.at(BattleSite.side_distance(point, along), 7 + side * 100003, rules.shore_depth_cm), rules.shore_wobble_cm)
			if BattleSite.side_distance(point, normal) > apothem - rules.shore_depth_cm + wobble:
				site.set_terrain(cell, water)
				site.set_level(cell, 0)


## Ways up the plateau, spread evenly around it, the first in a random direction. A ramp is a
## strip of open ground across the wall.
static func _build_ramps(site: BattleSite, rng: GameRng) -> void:
	# Drawn even without a plateau, so the numbers that follow do not depend on it.
	var first: int = rng.range_int(0, _RAMP_DIRECTIONS.size() - 1)
	if site.profile.height_steps <= 0:
		return
	var rules: BattleSiteRules = site.rules
	var open: int = rules.terrain_index(rules.open_terrain_id)
	for i: int in rules.ramp_count:
		var direction: Vector2i = _RAMP_DIRECTIONS[(first + i * _RAMP_DIRECTIONS.size() / rules.ramp_count) % _RAMP_DIRECTIONS.size()]
		var wall: int = _wall_distance(site, direction)
		var across: Vector2i = Vector2i(-direction.y, direction.x)
		for cell: Vector2i in _inside_cells(site):
			var point: Vector2i = site.cell_center(cell)
			var out: int = BattleSite.side_distance(point, direction)
			var off_line: int = BattleSite.side_distance(point, across)
			if absi(out - wall) <= rules.ramp_length_cm and absi(off_line) * 2 <= rules.ramp_width_cm:
				if site.terrain_at(cell).passable:
					site.set_terrain(cell, open)
				site.add_flag(cell, BattleSite.FLAG_RAMP)


## How far from the centre the plateau ends in a direction.
static func _wall_distance(site: BattleSite, direction: Vector2i) -> int:
	var step: int = site.rules.cell_cm / 2
	var distance: int = 0
	while distance < site.rules.radius_cm:
		var point: Vector2i = Vector2i(direction.x * distance / 1000, direction.y * distance / 1000)
		var cell: Vector2i = site.cell_at(point)
		if not site.is_inside(cell) or site.level_at(cell) == 0:
			return distance
		distance += step
	return distance


## Houses of a city around the defender's start, at most one per square of a coarse grid and
## shifted a little inside it, so streets stay open between them. They stand on open ground
## only and leave the places where troops start and the ways up free. A site without a town
## draws nothing here, so it stays exactly as it was.
static func _build_town(site: BattleSite, rng: GameRng) -> void:
	var rules: BattleSiteRules = site.rules
	var kind_index: int = rules.obstacle_index(rules.town_house_id)
	if not site.profile.has_town or kind_index < 0 or rules.town_house_spacing_cm <= 0:
		return
	var open: int = rules.terrain_index(rules.open_terrain_id)
	var spacing: int = rules.town_house_spacing_cm
	var reach: int = rules.town_radius_cm
	var shift: int = maxi(spacing / 4, 1)
	var y: int = -reach
	while y <= reach:
		var x: int = -reach
		while x <= reach:
			# The same draws for every square, used or not, keep the result stable.
			var wanted: bool = rng.chance(rules.town_house_percent, 100)
			var offset: Vector2i = Vector2i(x + rng.range_int(-shift, shift), y + rng.range_int(-shift, shift))
			x += spacing
			var point: Vector2i = site.defender_center + offset
			var cell: Vector2i = site.cell_at(point)
			if not wanted or offset.x * offset.x + offset.y * offset.y > reach * reach:
				continue
			if not site.is_inside(cell) or site.is_ramp(cell) or site.has_obstacle(cell):
				continue
			if rules.terrains[open] != site.terrain_at(cell):
				continue
			if _is_in_deploy_zone(site, point, rules.obstacles[kind_index].radius_cm):
				continue
			_place_obstacle(site, kind_index, point)
		y += spacing


## The wall of a fortified city: a ring of wall pieces around the town with a few gates,
## spread evenly and turned by a random angle. Pieces stand on dry ground only, so a river
## or a shore breaks the wall, and they leave ramps and starting places free. A site without
## a wall draws nothing here, so it stays exactly as it was.
static func _build_wall(site: BattleSite, rng: GameRng) -> void:
	var rules: BattleSiteRules = site.rules
	var kind_index: int = rules.obstacle_index(rules.wall_obstacle_id)
	if not site.profile.has_wall or kind_index < 0 or rules.wall_gate_count < 1 or rules.wall_piece_spacing_cm < 1:
		return
	var radius: int = rules.wall_radius_cm
	# The ring is walked in steps of arc length; integer sines keep it the same everywhere.
	var circumference: int = radius * 6283 / 1000
	var pieces: int = maxi(circumference / rules.wall_piece_spacing_cm, 1)
	var turn: int = rng.range_int(0, pieces - 1)
	var gate_pieces: int = rules.wall_gate_width_cm * pieces / circumference + 1
	var dry: Array[int] = [rules.terrain_index(rules.open_terrain_id), rules.terrain_index(rules.forest_terrain_id)]
	for i: int in pieces:
		# Gates sit at the start of each of `wall_gate_count` equal stretches of the ring.
		if ((i + turn) % pieces) % (pieces / rules.wall_gate_count) < gate_pieces:
			continue
		var point: Vector2i = site.defender_center + _on_circle(radius, i, pieces)
		var cell: Vector2i = site.cell_at(point)
		if not site.is_inside(cell) or site.is_ramp(cell):
			continue
		if not dry.has(rules.terrains.find(site.terrain_at(cell))):
			continue
		if _is_in_deploy_zone(site, point, rules.obstacles[kind_index].radius_cm):
			continue
		_place_obstacle(site, kind_index, point)


## Point `index` of `count` on a circle around the origin, in centimetres. Integer maths
## (a rational approximation of sine and cosine), so every platform gets the same wall.
static func _on_circle(radius: int, index: int, count: int) -> Vector2i:
	# Angle in thousandths of a full turn.
	var angle: int = index * 1000 / count
	return Vector2i(radius * _cos_permille(angle) / 1000, radius * _cos_permille(angle + 750) / 1000)


## Cosine of an angle given in thousandths of a full turn, times 1000 (Bhaskara's formula,
## exact to about 0.2 %).
static func _cos_permille(angle: int) -> int:
	var a: int = posmod(angle, 1000)
	# Fold into the half turn around zero where the formula holds, mirroring the sign.
	var sign_factor: int = 1
	if a > 250 and a < 750:
		a = a - 500
		sign_factor = -1
	elif a >= 750:
		a = a - 1000
	# cos(x) ~ (pi^2 - 4x^2) / (pi^2 + x^2) with x in half turns of 500: pi -> 500.
	var x2: int = a * a
	return sign_factor * 1000 * (250000 - 4 * x2) / (250000 + x2)


## Single trees and rocks on open ground, at most one per square of a coarse grid and
## shifted inside it, so they are spread without lining up. Places where troops start and
## ramps stay free.
static func _scatter_obstacles(site: BattleSite, rng: GameRng) -> void:
	var rules: BattleSiteRules = site.rules
	var total_weight: int = 0
	for kind: BattleObstacleType in rules.obstacles:
		total_weight += kind.weight
	if total_weight <= 0:
		return
	var open: int = rules.terrain_index(rules.open_terrain_id)
	var spacing: int = rules.obstacle_spacing_cm
	var half_width: int = site.columns * rules.cell_cm / 2
	var half_height: int = site.rows * rules.cell_cm / 2
	var y: int = -half_height
	while y < half_height:
		var x: int = -half_width
		while x < half_width:
			# The same draws for every square, used or not, keep the result stable.
			var wanted: bool = rng.chance(rules.obstacle_percent, 100)
			var point: Vector2i = Vector2i(x + rng.range_int(0, spacing - 1), y + rng.range_int(0, spacing - 1))
			var kind_index: int = _pick_kind(rules.obstacles, rng.range_int(0, total_weight - 1))
			x += spacing
			var cell: Vector2i = site.cell_at(point)
			if not wanted or not site.is_inside(cell) or site.is_ramp(cell) or site.has_obstacle(cell):
				continue
			if rules.terrains[open] != site.terrain_at(cell):
				continue
			if _is_in_deploy_zone(site, point, rules.obstacles[kind_index].radius_cm):
				continue
			_place_obstacle(site, kind_index, point)
		y += spacing


static func _pick_kind(kinds: Array[BattleObstacleType], roll: int) -> int:
	for i: int in kinds.size():
		roll -= kinds[i].weight
		if roll < 0:
			return i
	return kinds.size() - 1


## True if an obstacle of this radius at `point` would reach into a place where troops start.
static func _is_in_deploy_zone(site: BattleSite, point: Vector2i, obstacle_radius: int) -> bool:
	# An obstacle also closes the cell it stands in, whose centre can be most of a cell away.
	var clear: int = site.rules.deploy_clear_radius_cm + obstacle_radius + site.rules.cell_cm
	var centers: Array[Vector2i] = site.attacker_centers.duplicate()
	centers.append(site.defender_center)
	for center: Vector2i in centers:
		var offset: Vector2i = point - center
		if offset.x * offset.x + offset.y * offset.y <= clear * clear:
			return true
	return false


## Records the obstacle and closes the cells it covers: its own, and every cell whose centre
## lies within its radius.
static func _place_obstacle(site: BattleSite, kind_index: int, point: Vector2i) -> void:
	site.obstacle_kinds.append(kind_index)
	site.obstacle_x.append(point.x)
	site.obstacle_y.append(point.y)
	var kind: BattleObstacleType = site.rules.obstacles[kind_index]
	var radius: int = kind.radius_cm
	var own: Vector2i = site.cell_at(point)
	var reach: int = radius / site.rules.cell_cm + 1
	for row: int in range(own.y - reach, own.y + reach + 1):
		for column: int in range(own.x - reach, own.x + reach + 1):
			var cell: Vector2i = Vector2i(column, row)
			if not site.is_inside(cell) or site.is_ramp(cell):
				continue
			var offset: Vector2i = site.cell_center(cell) - point
			if cell == own or offset.x * offset.x + offset.y * offset.y <= radius * radius:
				site.add_flag(cell, BattleSite.FLAG_OBSTACLE)
				if kind.blocks_sight:
					site.add_flag(cell, BattleSite.FLAG_BLOCKS_SIGHT)


## Turns a field value 0..255 into a shift between -amount and +amount.
static func _swing(value: int, amount: int) -> int:
	return (value - 128) * amount / 128


static func _inside_cells(site: BattleSite) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row: int in site.rows:
		for column: int in site.columns:
			var cell: Vector2i = Vector2i(column, row)
			if site.is_inside(cell):
				cells.append(cell)
	return cells
