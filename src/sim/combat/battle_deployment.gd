class_name BattleDeployment
extends RefCounted
## Places the figures of an army around its starting point (ADR 0014, question G): one
## troop after the other, each on the free places nearest to the point, so troops stand
## together but the army has no fixed formation.


## Free places around `center`, nearest first, `count` of them (fewer if the site is full).
## A place is free if a figure can stand there and it is on the same height as the centre,
## so nobody starts on the wrong side of a wall.
static func places(site: BattleSite, center: Vector2i, spacing: int, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var center_cell: Vector2i = site.cell_at(center)
	if not site.is_inside(center_cell):
		return result
	var level: int = site.level_at(center_cell)
	# Rings of a square grid around the centre: ring 0 is the centre itself.
	var ring: int = 0
	var max_ring: int = site.rules.radius_cm / spacing + 1
	while result.size() < count and ring <= max_ring:
		for offset: Vector2i in _ring_offsets(ring):
			var point: Vector2i = center + offset * spacing
			var cell: Vector2i = site.cell_at(point)
			if site.is_walkable(cell) and site.level_at(cell) == level and not site.is_ramp(cell):
				result.append(point)
				if result.size() == count:
					break
		ring += 1
	return result


## The grid points whose larger coordinate is exactly `ring`, in a fixed order.
static func _ring_offsets(ring: int) -> Array[Vector2i]:
	if ring == 0:
		return [Vector2i.ZERO] as Array[Vector2i]
	var offsets: Array[Vector2i] = []
	for x: int in range(-ring, ring + 1):
		offsets.append(Vector2i(x, -ring))
		offsets.append(Vector2i(x, ring))
	for y: int in range(-ring + 1, ring):
		offsets.append(Vector2i(-ring, y))
		offsets.append(Vector2i(ring, y))
	return offsets
