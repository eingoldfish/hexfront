class_name BattleTerrainType
extends Resource
## A kind of ground in a battle (ADR 0014): open, forest, river, water … Values live in
## data/battle/terrain/*.tres. A new kind of ground needs no new code.

@export var id: StringName = &""
## False for ground nobody can enter, such as deep water.
@export var passable: bool = true
## Speed of figures on this ground in percent of their own speed.
@export_range(1, 200) var speed_percent: int = 100
## Speed for figures with a tag, where it differs, e.g. mounted: 50 in a forest. Rules ask
## for tags, never for a troop's name (ADR 0016). With several matching tags the slowest counts.
@export var speed_percent_by_tag: Dictionary[StringName, int] = {}
## How much harder a figure standing here is to hit, in percent.
@export_range(0, 95) var cover_percent: int = 0
## Direct fire cannot pass through this ground (ADR 0011, question g).
@export var blocks_sight: bool = false
## What the view draws. The simulation ignores it.
@export var visual_key: StringName = &""


func speed_percent_for(tags: Array[StringName]) -> int:
	var result: int = speed_percent
	for tag: StringName in tags:
		if speed_percent_by_tag.has(tag):
			result = mini(result, speed_percent_by_tag[tag])
	return result
