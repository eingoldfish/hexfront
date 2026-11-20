extends SceneTree
## Writes one copy of the Kenney palette texture per climate, with the cells for grass, sand
## and water repainted in the colours of the procedural terrain set, plus one for the forest.
## Run again after changing a climate colour:
##   godot --headless --path . -s tests/tools/make_kenney_climate_textures.gd
## then `godot --headless --import`. The PNGs can also be edited by hand.

const DIR: String = "res://assets/kenney_hexagon_kit/Textures/"
const PALETTE: String = "res://assets/visual_sets/terrain_procedural.tres"
## The palette is a grid of 8 x 4 cells; each cell is one colour with a soft gradient.
const COLUMNS: int = 8
const ROWS: int = 4
const CELL_GRASS: Vector2i = Vector2i(2, 3)
const CELL_SAND: Vector2i = Vector2i(1, 2)
const CELL_WATER: Vector2i = Vector2i(1, 3)
const CELL_TRUNK: Vector2i = Vector2i(0, 2)


func _init() -> void:
	var palette: ProceduralTerrainVisualSet = load(PALETTE)
	for climate_id: StringName in palette.climate_colors:
		var color: Color = palette.climate_colors[climate_id]
		var image: Image = _source()
		for cell: Vector2i in [CELL_GRASS, CELL_SAND]:
			_repaint(image, cell, color)
		# Water is one flat colour, so the tiles at the map's edge match the open sea beyond.
		_fill(image, CELL_WATER, color)
		_save(image, "climate_%s.png" % climate_id)
	var forest: Image = _source()
	_repaint(forest, CELL_GRASS, palette.crown_color)
	_repaint(forest, CELL_TRUNK, palette.trunk_color)
	_save(forest, "forest.png")
	quit()


func _source() -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(DIR + "colormap.png"))


## Keeps the cell's gradient: every pixel keeps its brightness relative to the cell's top.
func _repaint(image: Image, cell: Vector2i, color: Color) -> void:
	var width: int = image.get_width() / COLUMNS
	var height: int = image.get_height() / ROWS
	var origin: Vector2i = Vector2i(cell.x * width, cell.y * height)
	for x: int in width:
		var top: Color = image.get_pixel(origin.x + x, origin.y)
		for y: int in height:
			var pixel: Color = image.get_pixel(origin.x + x, origin.y + y)
			var shade: float = pixel.get_luminance() / maxf(top.get_luminance(), 0.001)
			image.set_pixel(origin.x + x, origin.y + y, Color(color.r * shade, color.g * shade, color.b * shade, 1.0))


func _fill(image: Image, cell: Vector2i, color: Color) -> void:
	var width: int = image.get_width() / COLUMNS
	var height: int = image.get_height() / ROWS
	image.fill_rect(Rect2i(cell.x * width, cell.y * height, width, height), color)


func _save(image: Image, file_name: String) -> void:
	image.save_png(ProjectSettings.globalize_path(DIR + file_name))
	print("wrote ", file_name)
