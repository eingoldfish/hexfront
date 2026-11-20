# Kenney Mini Forest

Models and palette texture from the Mini Forest kit by Kenney (https://kenney.nl), licence
Creative Commons Zero (CC0). Previews, the licence text and the kit's overview page lie in
`docs/assets/kenney_mini-forest_kit/`.

- `*.glb`: the kit's models, unchanged. The world map uses `tree.glb` and `tree-high.glb`
  for its forests so far.
- `Textures/colormap.png`: the kit's palette, unchanged.
- `Textures/forest.png`, `Textures/forest_snow.png`: copies of `colormap.png` with the cell
  of the leaves repainted in the forests' green and in white. Written by
  `tests/tools/make_kenney_climate_textures.gd`; they can also be edited by hand.

Used by `assets/visual_sets/terrain_kenney.tres` (`tree_models`, `tree_texture`,
`forest_textures`).
