class_name Difficulty
extends RefCounted
## How strong the bots of a match play (ADR 0023, question F). The ids are part of the save
## format. What a level changes is the business of the bot (ADR 0024).

const EASY: StringName = &"easy"
const NORMAL: StringName = &"normal"
const HARD: StringName = &"hard"


static func all() -> Array[StringName]:
	return [EASY, NORMAL, HARD]


static func is_known(level: StringName) -> bool:
	return all().has(level)
