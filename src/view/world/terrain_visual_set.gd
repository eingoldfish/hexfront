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


## The tile itself; its top face lies at y = 0.
@abstract func tile_mesh() -> Mesh


## Tint for a tile of this climate and climate zone (ADR 0025); the zone decides when it has
## a colour of its own. Water has no zone.
@abstract func tile_color(climate_id: StringName, zone_id: StringName = &"") -> Color


## Vertical offset of a tile, e.g. water lies a little lower than land.
@abstract func tile_offset(climate: TerrainClimate) -> float


## Decoration on top of a tile with this relief, or null (flat land has none).
@abstract func relief_mesh(relief_id: StringName) -> Mesh


## Tint for a relief decoration; hills take the colour of the ground they stand on.
@abstract func relief_color(relief_id: StringName, climate_id: StringName, zone_id: StringName = &"") -> Color


@abstract func forest_mesh() -> Mesh


## Tint for the forest of a climate zone: the same trees, coloured like rainforest or taiga.
@abstract func forest_tint(zone_id: StringName) -> Color


## One river segment, lying along local X and as long as a tile edge.
@abstract func river_mesh() -> Mesh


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
