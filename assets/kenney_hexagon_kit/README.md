# Kenney Hexagon Kit

Models and palette textures from the Hexagon Kit by Kenney (https://kenney.nl), licence
Creative Commons Zero (CC0). Previews and the kit's overview page lie in
`docs/assets/kenney_hexagon-kit/`.

- `*.glb`: the kit's models, unchanged.
- `Textures/colormap.png`, `variation-a.png`, `variation-b.png`: the kit's palettes, unchanged.
- `Textures/climate_*.png`, `Textures/forest.png`: copies of `colormap.png` with the cells for
  grass, sand and water repainted per climate. `Textures/taiga.png` is `variation-b.png` with
  its orange for ground and trees toned down. Written by
  `tests/tools/make_kenney_climate_textures.gd` from the colours in
  `assets/visual_sets/terrain_procedural.tres`; they can also be edited by hand.

Used by `assets/visual_sets/terrain_kenney.tres` (`KenneyTerrainVisualSet`). To go back to the
procedural ground, point `terrain_visuals` in `src/main/main.tscn` at
`assets/visual_sets/terrain_procedural.tres` again.
