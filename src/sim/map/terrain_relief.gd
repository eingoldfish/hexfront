class_name TerrainRelief
extends Resource
## Relief layer of a tile (ADR 0005): flat, hills, mountains or high mountains.
## Values live in data/terrain/reliefs/*.tres, not in code (CLAUDE.md rule 6).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## Added to the climate's move_cost.
@export var extra_move_cost: int = 0
## Only units with the mountain ability may enter (mountains).
@export var requires_mountain_ability: bool = false
## Nobody may enter (high mountains).
@export var impassable: bool = false
## Height step: flat 0, hills 1, mountains 2, high mountains 3. Neighbouring land tiles differ
## by at most one step, so high mountains never touch flat land directly (ADR 0005).
@export var elevation_level: int = 0
@export var allows_forest: bool = false
## A player may build a road here from a city, without an army on the tile.
@export var allows_territory_road: bool = false
## An army standing on such a tile sees this many tiles farther: from a height one sees more
## of the land.
@export var sight_bonus: int = 0
## Protection in percent for an army defending on such a tile in a computed battle
## (ADR 0015, question A3).
@export var defense_bonus_percent: int = 0
## Height steps a battle site on such a tile has: plateaus with walls and ramps (ADR 0014,
## question D). 0 for flat ground.
@export var battle_height_steps: int = 0
