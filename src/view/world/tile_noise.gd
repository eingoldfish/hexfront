class_name TileNoise
extends RefCounted
## Fixed "random" numbers for a tile, for looks only: how a tile is tinted, how its trees
## are turned, where its decoration lies. Derived from the hex coordinate, so the same map
## always looks the same. Never from GameRng and never part of the game.


## A number from 0 (inclusive) to 1 (exclusive) for this tile; another `salt` gives another,
## unrelated number for the same tile.
static func value(hex: Vector2i, salt: int = 0) -> float:
	var h: int = (hex.x * 374761393 + hex.y * 668265263 + salt * 1442695041) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return float(h % 100003) / 100003.0


## A number between `low` and `high` for this tile.
static func between(hex: Vector2i, salt: int, low: float, high: float) -> float:
	return lerpf(low, high, value(hex, salt))
