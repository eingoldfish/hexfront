class_name BattleEffect
extends RefCounted
## Something that happened in one simulation step and is worth showing: a shot, an impact.
## BattleSim lists the effects of its last step; the view draws them. They change nothing.

const SHOT: StringName = &"shot"
const IMPACT: StringName = &"impact"

var kind: StringName = &""
## The ability's visual_key; the view looks up what to draw.
var visual_key: StringName = &""
var from: Vector2i = Vector2i.ZERO
var to: Vector2i = Vector2i.ZERO
## Steps until a SHOT arrives, for drawing a flying shell. 0 hits at once.
var flight_steps: int = 0
## Radius of an IMPACT, 0 for a single hit.
var radius: int = 0


static func create(effect_kind: StringName, key: StringName, start: Vector2i, end: Vector2i) -> BattleEffect:
	var effect: BattleEffect = BattleEffect.new()
	effect.kind = effect_kind
	effect.visual_key = key
	effect.from = start
	effect.to = end
	return effect
