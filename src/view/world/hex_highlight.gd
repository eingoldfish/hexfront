class_name HexHighlight
extends MultiMeshInstance3D
## Translucent markers on top of tiles, e.g. where the selected army can move. One MultiMesh,
## so any number of highlighted tiles costs a single draw call.

## Just above the tile tops, so markers do not flicker against them.
const LIFT: float = 0.02

var _layout: HexLayout
var _shown: Dictionary[Vector2i, Color] = {}


func setup(layout: HexLayout, mesh: Mesh) -> void:
	_layout = layout
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	# Markings are no things in the world: they cast no shadow.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Shows exactly these hexes with these colours; everything else is cleared.
func show_hexes(colored: Dictionary[Vector2i, Color]) -> void:
	_shown = colored.duplicate()
	multimesh.instance_count = _shown.size()
	var i: int = 0
	for hex: Vector2i in _shown:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _layout.to_world(hex) + Vector3(0, LIFT, 0)))
		multimesh.set_instance_color(i, _shown[hex])
		i += 1


func clear() -> void:
	show_hexes({} as Dictionary[Vector2i, Color])


## The highlighted hexes and their colours (what is drawn; readable without a renderer).
func shown() -> Dictionary[Vector2i, Color]:
	return _shown.duplicate()
