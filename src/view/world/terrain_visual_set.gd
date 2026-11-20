@abstract
class_name TerrainVisualSet
extends Resource
## What the world map draws for each kind of terrain (ADR 0006).
##
## The world map only talks to this interface. The procedural set builds its meshes in code;
## a later set with imported models (.glb) implements the same methods. Switching sets means
## pointing the main scene at another .tres file; game logic and map code stay unchanged.
##
## All meshes share one material that uses vertex colours, and the map tints instances via
## MultiMesh colours, so a whole layer is drawn in a single draw call.


## One kind of small decoration and where its pieces lie.
class DecorLayer:
	extends RefCounted
	var name: StringName
	var mesh: Mesh
	var transforms: Array[Transform3D] = []
	## The tile each piece lies on.
	var hexes: Array[Vector2i] = []


## The effects of this set that can be switched on and off while the game runs, by key (for
## comparing on the device). A set without any returns an empty list.
@abstract func effect_keys() -> Array[StringName]


@abstract func is_effect_on(key: StringName) -> bool


## Switches an effect; back to how the set was saved with reset_effects(). Takes effect
## for what is built afterwards: draw the map again after changing it.
@abstract func set_effect(key: StringName, on: bool) -> void


@abstract func reset_effects() -> void


## Which mesh draws the ground of this tile. Tiles with the same key share one mesh and one
## draw call. A set with a single tile shape for everything returns an empty key.
@abstract func tile_key(climate: TerrainClimate, relief: TerrainRelief, hex: Vector2i) -> StringName


## The tile mesh for a key from tile_key(); its ground lies at y = 0.
@abstract func tile_mesh(key: StringName) -> Mesh


## Whether this tile mesh stands up from the ground (a hill or mountain modelled into the
## tile). Such tiles are not drawn under the clouds; the cloud hides the gap.
@abstract func tile_is_tall(key: StringName) -> bool


## Whether tiles are drawn a little smaller than their hex, so a thin gap outlines the grid.
## Takes effect for meshes handed out afterwards: draw the map again after changing it.
@abstract func set_tile_gaps(shown: bool) -> void


## Called once before a map is drawn, after its tile heights are in `layout`: the set
## builds what it needs to know about this map (where the coast lies, for the water).
@abstract func prepare_map(map: HexMap, layout: HexLayout) -> void


## How high each tile of `map` is drawn, in world units; empty for a flat map.
@abstract func tile_heights(map: HexMap) -> Dictionary[Vector2i, float]


## A slight tint of its own for the tile at `hex`, multiplied onto tile_color(), so a wide
## plain is not one flat colour. White for no tint.
@abstract func tile_tint(climate: TerrainClimate, hex: Vector2i) -> Color


## How the trees of the forest at `hex` are turned and sized beyond the usual, so forests
## do not look stamped. The identity for no change.
@abstract func forest_variation(hex: Vector2i) -> Basis


## Small decoration scattered over the tiles of `map` (stones, tufts of grass, flowers): one
## entry per kind, each drawn in one go. Empty for none.
@abstract func decor_layers(map: HexMap, layout: HexLayout) -> Array[DecorLayer]


## Tint for a tile of this climate.
@abstract func tile_color(climate_id: StringName) -> Color


## Vertical offset of a tile, e.g. water lies a little lower than land.
@abstract func tile_offset(climate: TerrainClimate) -> float


## Decoration on top of a tile with this relief, or null (flat land has none).
@abstract func relief_mesh(relief_id: StringName) -> Mesh


## Tint for a relief decoration; hills take the colour of the ground they stand on.
@abstract func relief_color(relief_id: StringName, climate_id: StringName) -> Color


## Which forest mesh stands on a tile of this climate; empty for the usual one. A set can
## give cold or dry climates trees of their own.
@abstract func forest_key(climate_id: StringName) -> StringName


## How many trees stand on a forest tile; 0 if the set has no single trees to count.
@abstract func forest_tree_count() -> int


## Debug aid: draws forests with another number of trees and with trees of another size
## (in percent of the set's own). Takes effect for meshes handed out afterwards: draw the
## forests again after changing it. The set's own count and 100 percent undo it.
@abstract func set_forest_look(tree_count: int, size_percent: int) -> void


## The trees of one forest tile, for a key from forest_key().
@abstract func forest_mesh(key: StringName = &"") -> Mesh


## One river segment, lying along local X and as long as a tile edge. Where rivers lie
## beside their edge (river_lies_on_lower_tile), an end can flare like a coast piece's.
@abstract func river_mesh(left_flares: bool = false, right_flares: bool = false) -> Mesh


## Whether a river lies beside its edge, all of it on the lower of the two tiles (the mesh
## then reaches from the edge, z = 0, into the tile towards +z), instead of on the edge.
@abstract func river_lies_on_lower_tile() -> bool


## A strip of beach along one edge of a water tile to land, or null for no beaches. Like a
## river beside its edge it reaches from the edge (z = 0) into the water tile towards +z.
## An end flares where the coast goes on along the neighbouring water tile, and is cut
## short where it turns along this tile's next edge.
@abstract func coast_mesh(left_flares: bool, right_flares: bool) -> Mesh


## The shared material for every mesh of this set.
@abstract func material() -> Material


## A flat hexagon under the whole map; it fills the gaps between tiles and the world's edge.
@abstract func base_mesh(world_radius: float) -> Mesh


## The open sea around the map, from `inner_radius` (measured to the corners of a hexagon
## turned like the map) out to where no camera looks: one smooth surface in the colour of
## tiles of `climate_id` that are out of sight. Its top lies at y = 0.
@abstract func open_sea_mesh(inner_radius: float, climate_id: StringName) -> Mesh


## The cloud covering an unexplored tile (ADR 0007). It hides the tile itself; what stands
## up from a tile is not drawn until the tile is explored.
@abstract func cloud_mesh() -> Mesh


## Height at which a cloud mesh is placed; its top face lies at y = 0 in the mesh.
@abstract func cloud_height() -> float


## How much explored tiles out of sight are darkened (0 = not at all, 1 = black).
@abstract func out_of_sight_dimming() -> float


## A road piece from one tile centre to a neighbour's, lying along local X (one hex width long).
@abstract func road_mesh() -> Mesh


## The small square on every road tile, so a single road tile is visible too.
@abstract func road_hub_mesh() -> Mesh
