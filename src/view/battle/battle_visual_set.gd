@abstract
class_name BattleVisualSet
extends Resource
## What the battle view draws (ADR 0006): like the world map, the view only talks to this
## interface, so placeholder shapes can later be swapped for real models without touching it.
## Sizes are metres; the battle rules count in centimetres.


@abstract func ground_material() -> Material


## The ground of a clump of trees filling a circle of this radius.
@abstract func forest_mesh(radius: float) -> Mesh


## One tree; the view scatters several over a clump.
@abstract func tree_mesh() -> Mesh


## A rise in the ground filling a circle of this radius.
@abstract func hill_mesh(radius: float) -> Mesh


@abstract func river_material() -> Material


## One figure of a squad.
@abstract func figure_mesh() -> Mesh


## The heavy weapon standing with a squad of this troop type, or null if it has none.
@abstract func weapon_mesh(type_id: StringName) -> Mesh


## Material for figures and weapons of the player at `player_index`.
@abstract func figure_material(player_index: int) -> Material


## Ring under a selected squad.
@abstract func selection_mesh() -> Mesh


## Material for the lines of fire and the flash of a shell.
@abstract func fire_material() -> Material


## Places of the figures around the middle of their squad, at least `count` of them.
@abstract func formation(count: int) -> Array[Vector3]
