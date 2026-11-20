class_name ShoreMap
extends RefCounted
## What the water shader needs to know about the coast, one texel per tile: how near the
## coast a tile is (red) and which of its six neighbours are land (green, a bit mask). Built
## once per map from the HexMap. Looks only.

## Red value by distance from land over water, in tiles: on land, next to it, and so on.
const NEARNESS: PackedInt32Array = [255, 190, 90, 25]


## The texel of a tile: the map is laid into a square by its axial coordinates.
static func texel(hex: Vector2i, map_radius: int) -> Vector2i:
	return Vector2i(hex.x + map_radius, hex.y + map_radius)


## Which neighbours of `hex` are land, bit i for direction i.
static func land_mask(map: HexMap, hex: Vector2i) -> int:
	var mask: int = 0
	for direction: int in HexMath.DIRECTION_COUNT:
		var other: Vector2i = HexMath.neighbor(hex, direction)
		if map.contains(other) and not map.get_climate(other).is_water:
			mask |= 1 << direction
	return mask


## How many tiles of water lie between `hex` and the nearest land (0 on land), capped at the
## last entry of NEARNESS.
static func distances_from_land(map: HexMap) -> Dictionary[Vector2i, int]:
	var distances: Dictionary[Vector2i, int] = {}
	var open: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		if not map.get_climate(hex).is_water:
			distances[hex] = 0
			open.append(hex)
	var next: int = 0
	while next < open.size():
		var hex: Vector2i = open[next]
		next += 1
		if distances[hex] >= NEARNESS.size() - 1:
			continue
		for other: Vector2i in HexMath.neighbors(hex):
			if map.contains(other) and not distances.has(other):
				distances[other] = distances[hex] + 1
				open.append(other)
	return distances


static func build(map: HexMap) -> Image:
	var side: int = map.radius * 2 + 1
	var image: Image = Image.create(side, side, false, Image.FORMAT_RG8)
	var distances: Dictionary[Vector2i, int] = distances_from_land(map)
	for hex: Vector2i in map.all_hexes():
		var nearness: int = NEARNESS[distances[hex]] if distances.has(hex) else 0
		var mask: int = land_mask(map, hex) if map.get_climate(hex).is_water else 0
		var at: Vector2i = texel(hex, map.radius)
		image.set_pixel(at.x, at.y, Color(nearness / 255.0, mask / 255.0, 0.0))
	return image
