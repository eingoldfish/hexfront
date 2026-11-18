class_name BattleSiteProfile
extends RefCounted
## What a world map tile tells its battle site (ADR 0014): the guidelines the generator
## works from. The site is the tile seen up close, in the same orientation, so each of its
## six sides belongs to one edge of the tile and the neighbour behind it.
##
## Sides are numbered like HexMath.DIRECTIONS.

const SIDES: int = HexMath.DIRECTION_COUNT

var hex: Vector2i = Vector2i.ZERO
## For the view: ground colour and kind of trees.
var climate_id: StringName = &""
var has_forest: bool = false
## A city stands on the tile: the site gets houses.
var has_town: bool = false
## The city has a wall: it surrounds the town.
var has_wall: bool = false
## Height steps above the ground: 0 on flat land, 1 on hills (ADR 0014, D2).
var height_steps: int = 0
## A river runs along this side of the tile.
var river_sides: Array[bool] = []
## The neighbour on this side is water: a shore.
var shore_sides: Array[bool] = []
## The neighbour on this side is wooded: its forest reaches in.
var forest_sides: Array[bool] = []


func _init() -> void:
	for _side: int in SIDES:
		river_sides.append(false)
		shore_sides.append(false)
		forest_sides.append(false)


static func from_tile(map: HexMap, tile: Vector2i) -> BattleSiteProfile:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.hex = tile
	profile.climate_id = map.get_climate(tile).id
	profile.has_forest = map.has_forest(tile)
	profile.height_steps = map.get_relief(tile).battle_height_steps
	for side: int in SIDES:
		var neighbour: Vector2i = HexMath.neighbor(tile, side)
		if not map.contains(neighbour):
			continue
		profile.river_sides[side] = map.has_river(tile, neighbour)
		profile.shore_sides[side] = map.get_climate(neighbour).is_water
		profile.forest_sides[side] = map.has_forest(neighbour)
	return profile
