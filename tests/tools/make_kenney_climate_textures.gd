extends SceneTree
## Writes one copy of the Kenney palette texture per climate (the cold climates are drawn
## with the kit's own snow palette, variation-a.png, instead of theirs), with the cells for grass, sand
## and water repainted in the colours of the procedural terrain set, plus the palettes of
## the forest trees.
## Run again after changing a climate colour:
##   godot --headless --path . -s tests/tools/make_kenney_climate_textures.gd
## then `godot --headless --import`. The PNGs can also be edited by hand.

const DIR: String = "res://assets/kenney_hexagon_kit/Textures/"
const FOREST_DIR: String = "res://assets/kenney_mini_forest_kit/Textures/"
const PALETTE: String = "res://assets/visual_sets/terrain_procedural.tres"
## The palette is a grid of 8 x 4 cells; each cell is one colour with a soft gradient.
const COLUMNS: int = 8
const ROWS: int = 4
const CELL_GRASS: Vector2i = Vector2i(2, 3)
const CELL_SAND: Vector2i = Vector2i(1, 2)
const CELL_WATER: Vector2i = Vector2i(1, 3)
## The leaves of the Mini Forest kit's trees.
const CELL_LEAVES: Vector2i = Vector2i(1, 3)
const CELL_TAIGA_PLANTS: Vector2i = Vector2i(0, 3)
const TAIGA_COLOR: Color = Color(0.72, 0.6, 0.42)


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
	# Decorated desert tiles: sand in the desert's colour, but the kit's green left for the
	# cactus (the desert's own texture paints that cell sand for its hills).
	var desert_detail: Image = _source()
	_repaint(desert_detail, CELL_SAND, palette.climate_colors[&"desert"])
	_repaint(desert_detail, CELL_GRASS, palette.crown_color)
	_save(desert_detail, "climate_desert_detail.png")
	# The taiga: the kit's autumn palette, with its loud orange for ground and trees toned
	# down to a dry, muted ochre.
	var taiga: Image = Image.load_from_file(ProjectSettings.globalize_path(DIR + "variation-b.png"))
	_repaint(taiga, CELL_GRASS, TAIGA_COLOR)
	# The trees on the taiga's hills take their green from this cell (plant_cells in
	# terrain_kenney.tres), the same green as the forests.
	_repaint(taiga, CELL_TAIGA_PLANTS, palette.crown_color)
	_save(taiga, "taiga.png")
	# The trees come from the Mini Forest kit, which has a palette of its own with other
	# cells: leaves in the forests' green for the usual trees and white for those in the snow.
	var forest: Image = Image.load_from_file(ProjectSettings.globalize_path(FOREST_DIR + "colormap.png"))
	_repaint(forest, CELL_LEAVES, palette.crown_color)
	forest.save_png(ProjectSettings.globalize_path(FOREST_DIR + "forest.png"))
	var snow_forest: Image = Image.load_from_file(ProjectSettings.globalize_path(FOREST_DIR + "colormap.png"))
	_repaint(snow_forest, CELL_LEAVES, palette.snow_color)
	snow_forest.save_png(ProjectSettings.globalize_path(FOREST_DIR + "forest_snow.png"))
	print("wrote forest.png and forest_snow.png")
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
