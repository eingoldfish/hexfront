class_name TerrainZone
extends Resource
## Climate zone of a land tile (ADR 0025), e.g. rainforest, steppe or taiga. A zone only
## changes how the tile looks: in the rules every zone is one of the climates (`climate_id`),
## and a forest in the rainforest is the same forest as one in the taiga.
## Values live in data/terrain/zones/*.tres, not in code (CLAUDE.md rule 6).

## Stable id used in save files. Renaming it breaks saves (ADR 0003).
@export var id: StringName = &""
@export var display_name: String = ""
## The climate whose rules the tile follows: movement, buildings, battle ground.
@export var climate_id: StringName = &""
## Chance in percent that the map generator puts forest on a tile of this zone.
@export var forest_percent: int = 0
## Players may start here. The cold zones are left out.
@export var allows_start: bool = true
