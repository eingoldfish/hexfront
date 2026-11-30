@abstract
class_name CityVisualSet
extends Resource
## What the world map draws for cities and their borders (ADR 0006, ADR 0018).
##
## Like the other visual sets, the map only talks to this interface. The procedural set draws
## placeholder houses; a set with real models implements the same methods.

## Player index of a neutral city: it has no owner among GameState.players.
const NEUTRAL: int = -1


## The model of a city on its tile, for the player at `player_index` (order of
## GameState.players) or NEUTRAL. It leaves the middle of the tile free for an army.
@abstract func city_mesh(is_capital: bool, player_index: int) -> Mesh


## Material for the model of a city of that player.
@abstract func city_material(player_index: int) -> Material


## What stands for a building on its tile, by the building's visual_key. Never null: an
## unknown key gets a neutral placeholder.
@abstract func building_mesh(building_key: StringName, level: int = 1) -> Mesh


## The highest level that still looks different from the one below it. Higher levels are
## drawn like this one.
@abstract func max_drawn_building_level() -> int


## The warning sign over an own city in unrest (ADR 0027, H), in local space with the
## city's tile centre at the origin.
@abstract func unrest_mark_mesh() -> Mesh


## One piece of border, lying along local X on a tile edge; tinted per instance.
@abstract func border_mesh() -> Mesh


@abstract func border_color(player_index: int) -> Color


## How far a border lies inside its own tile, in world units, so the borders of two
## neighbouring cities and a river on the same edge stay apart.
@abstract func border_inset() -> float
