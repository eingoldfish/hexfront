@abstract
class_name BattleVisualSet
extends Resource
## What the battle view draws (ADR 0006): ground, trees, rocks, figures, effects. The view
## only talks to this interface and looks things up by the keys the data gives it (a
## terrain's or ability's visual_key, a unit type's id). The procedural set builds
## placeholders in code; a set with real models implements the same methods.
##
## Lookups never fail: an unknown key gets a neutral placeholder, so a new troop or ability
## shows up as something even before it has its own look (ADR 0016).

## Player index of somebody who is no player: the militia of a neutral city.
const NEUTRAL: int = -1

## Material for the ground mesh, which carries its colours per vertex.
@abstract func ground_material() -> Material

## Colour of a ground cell. `climate_id` is the world map tile's climate.
@abstract func ground_color(terrain_key: StringName, climate_id: StringName, is_raised: bool, is_ramp: bool) -> Color

## How far below its height step a kind of ground lies, in metres (water, river beds).
@abstract func ground_drop(terrain_key: StringName) -> float

@abstract func wall_color() -> Color

## Height of one height step in metres.
@abstract func step_height() -> float

## What stands on every cell of a kind of ground (trees of a forest), or null for nothing.
@abstract func ground_cover_mesh(terrain_key: StringName) -> Mesh

@abstract func obstacle_mesh(obstacle_key: StringName) -> Mesh

## The figure of a troop, standing on the origin and facing -Z.
@abstract func figure_mesh(unit_type_id: StringName) -> Mesh

## Tint for the figures of the player at `player_index` (order of GameState.players), or
## NEUTRAL.
@abstract func player_color(player_index: int) -> Color

## A flat marker under a selected figure, and its colour.
@abstract func selection_mesh() -> Mesh
@abstract func selection_color() -> Color

## A flat ring of radius 1 m on the ground where called guns will land (ADR 0028, H), and
## its colour. The view scales it to the area the shells may hit.
@abstract func support_target_mesh() -> Mesh
@abstract func support_target_color() -> Color

## A puff shown where an ability is used or lands.
@abstract func effect_mesh() -> Mesh
@abstract func effect_color(ability_key: StringName) -> Color
