class_name DecorRule
extends Resource
## One kind of small decoration scattered over the tiles of the world map (a stone, a tuft of
## grass, a flower): which model, on which tiles and how many. Looks only.

@export var model: PackedScene
## Climate ids of the tiles it lies on.
@export var climates: Array[StringName] = []
## Share of those tiles that get it at all.
@export_range(0, 100) var percent: int = 20
## How many pieces such a tile gets, between these two numbers.
@export var count_min: int = 1
@export var count_max: int = 1
## Size of a piece: world units per unit of the model, between these two numbers.
@export var scale_min: float = 1.0
@export var scale_max: float = 1.0
## Whether it also lies on forest tiles, between the trees.
@export var in_forest: bool = false
