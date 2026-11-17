class_name BattleNoise
extends RefCounted
## Smooth random field over the battle site, in integers: the same idea terrain generators
## like Minecraft's use. Every point gets a value from 0 to 255 that changes gently from
## place to place, so thresholds on it give patches (a wood, a clearing) instead of confetti.
##
## Values at the corners of a coarse lattice come from a hash of the corner and the seed;
## in between they are blended. Integer arithmetic only: floating-point noise can differ in
## the last bit between devices, which would break determinism (CLAUDE.md rule 4).

const MAX_VALUE: int = 255
const _MASK32: int = 0xFFFFFFFF
## Shifts coordinates so they are never negative; integer division then always rounds down.
const _OFFSET: int = 1 << 24

var _seed: int = 0


func _init(seed_value: int = 0) -> void:
	_seed = seed_value & _MASK32


## Value 0..255 at a point. `period` is the lattice spacing in the same unit as x and y:
## features of the field are about that large.
func at(x: int, y: int, period: int) -> int:
	var px: int = x + _OFFSET
	var py: int = y + _OFFSET
	var gx: int = px / period
	var gy: int = py / period
	var tx: int = _smooth((px - gx * period) * 256 / period)
	var ty: int = _smooth((py - gy * period) * 256 / period)
	var top: int = _corner(gx, gy) * (256 - tx) + _corner(gx + 1, gy) * tx
	var bottom: int = _corner(gx, gy + 1) * (256 - tx) + _corner(gx + 1, gy + 1) * tx
	return (top * (256 - ty) + bottom * ty) >> 16


## Two layers, a coarse one for the big shapes and a finer one for ragged edges.
func layered(x: int, y: int, period: int) -> int:
	return (at(x, y, period) * 2 + at(x + 7919, y + 104729, maxi(period / 2, 1))) / 3


## Eases 0..256 so the field has no creases along the lattice lines.
static func _smooth(t: int) -> int:
	return t * t * (768 - 2 * t) >> 16


func _corner(gx: int, gy: int) -> int:
	var h: int = (gx * 374761393 + gy * 668265263 + _seed * 2246822519) & _MASK32
	h = ((h ^ (h >> 13)) * 1274126177) & _MASK32
	return (h ^ (h >> 16)) & MAX_VALUE
