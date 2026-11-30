class_name ClimateBand
extends Resource
## One belt of latitude on the map and the zones it holds (ADR 0025). Bands follow each
## other from the equator to the poles; each reaches up to `to_latitude_percent`.

## The band covers latitudes below this, in percent (see MapGenerator.latitude_percent).
## The last band uses more than 100.
@export var to_latitude_percent: int = 0
## Zone of tiles up to `wet_max_coast_distance` tiles from water …
@export var wet_zone_id: StringName = &""
## … and of tiles further inland.
@export var dry_zone_id: StringName = &""
@export var wet_max_coast_distance: int = 0
## Cold bands are left out on small maps (MapGenSettings.polar_min_land_radius).
@export var is_polar: bool = false
