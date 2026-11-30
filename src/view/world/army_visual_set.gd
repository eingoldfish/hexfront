@abstract
class_name ArmyVisualSet
extends Resource
## What the world map draws for armies and for move highlights (ADR 0006).
##
## Like TerrainVisualSet, the map only talks to this interface. The procedural set draws
## placeholder figures; a set with Kenney, Synty or own models implements the same methods.


## The figure standing for one army on its tile.
@abstract func army_mesh() -> Mesh


## What stands for an army while it is on water: its ship.
@abstract func ship_mesh() -> Mesh


## Material for an army of the player at `player_index` (order of GameState.players).
@abstract func army_material(player_index: int) -> Material


## A flat hex lying on top of a tile, tinted per instance, used for highlights.
@abstract func highlight_mesh() -> Mesh


@abstract func reachable_color() -> Color


@abstract func selected_color() -> Color


## Tint of a tile with a foreign army the selected army can attack.
@abstract func attack_color() -> Color


## Tint of a tile with an own army the selected troops can join.
@abstract func join_color() -> Color


## Tint of the tiles the selected army's guns can fire at (ADR 0028).
@abstract func strike_color() -> Color


## A small mark over an army whose guns have fired this round, e.g. a puff of smoke.
@abstract func fired_mark_mesh() -> Mesh


## One puff of an impact where a strike lands.
@abstract func impact_mesh() -> Mesh
