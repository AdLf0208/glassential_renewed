# Glassential Renewed for Horizon

Glass blocks for Minecraft Java 26.3 on
[Horizon](https://github.com/horizon-rust/horizon), ported from
[Glassential Renewed 3.4.7](https://github.com/bigenergy/glassential-renewed)
(branch `1.21.1-neoforge`, MIT).

This is **one flat SDK package** (mod API `0.2`): `glassential.hmod` carries the content
(blockstates, models, textures, item definitions, loot, recipes, tags, creative tabs and
lang) **and** the small server half the mod's own behaviour needs.

## What it adds

| Family | Blocks |
|---|---|
| Ethereal / ghostly | `glass_dark_ethereal`, `glass_dark_ethereal_reverse`, `glass_ethereal`, `glass_ethereal_reverse`, `glass_ghostly` |
| Colour-able | `colorable_glass`, `colorable_stained_glass` and their pane/slab/stairs/door/trapdoor forms, painted with `glass_painter` |
| Light | `glass_light`, `glass_light_tinted`, `glass_lava_lamp`, `glass_lava_lamp_tinted`, `glass_glowstone_lamp`, `glass_glowstone_lamp_tinted` |
| Redstone | `glass_redstone`, `glass_redstone_tinted` |
| Smart | `smart_glass` |
| Solid-looking | `obsidian_glass`, `stone_glass`, `sandstone_glass`, `ice_glass`, `iron_glass` |
| Special | `gravity_glass`, `clear_fluid_glass`, `clear_fluid_fake_glass` |
| Shapes | panes, slabs, stairs, doors and trapdoors of the families above, 12 wood-glass doors/trapdoors and 16 dyed door/trapdoor sets |
| One-way | `one_way_glass`, `tinted_one_way_glass` |

Every block drops itself only with silk touch (upstream's `dropWhenSilkTouch`), sits in
`#c:glass_blocks` (`#c:glass_blocks/tinted` for the tinted ones) and in
`#minecraft:impermeable`, and appears in one of the mod's two creative tabs.

**Implemented in code:** the redstone glasses are signal sources giving 15 on every
face; a smart-glass panel (the six-neighbour connected run) is frosted while a signal
touches any cell; clear-fluid glass derives its six face connections from its neighbours
and hides the water face beside it (upstream's fluid-face occlusion);
the lava lamps burn anything standing on them and turn water above into a bubble column;
the lamps and glasses show their hover lines; one-way glass disguises one face with a
mimicked block and draws it per side; the ethereal family carries upstream's
per-entity collision as `collision_context_shapes` (players pass the ethereal glasses,
non-players pass the reverse twins, everything passes ghostly and gravity glass); and
gravity glass clamps a falling entity's downward speed, cuts its fall distance and gives
a living entity slow falling; and the Glassential Brush paints a colour and light mode onto a
colour-able block's block entity, which every colour-able block draws as its tint (the two full
cubes as a tinted cube, the ten shapes as the models their blockstates select) and whose
`light` mode the block emits through the `light_emission` part (all twelve declare
`dynamic_light`, and all twelve carry upstream's `lit` state mirror, so a light paint re-asks
the light engine). Right-clicking the brush opens its settings screen (an HSV
colour field with a hue slider, the light mode, the redstone strength, the pass mode,
invisible and whole-panel toggles); the picker follows a held drag (the field
and the hue slider keep updating until the button is released, as upstream's
`mouseDragged` does); Apply
stores them on the brush through the `/glassential painter` command, and the brush paints them
onto the block entity. Shift-right-clicking a colour-able block with the brush is the eyedropper:
it copies that block's whole settings set into the brush (the brush's own area flag stays).
A colour-able block also answers comparators with the redstone strength stored on its block
entity (`src/analog.rs`), as upstream's `hasAnalogOutputSignal`/`getAnalogOutputSignal` do, and a
paint tells the comparators beside it to re-read. With the brush's whole-panel flag set, one
paint covers the face-connected panel of the same colour-able block (up to 1024 cells, plus the
other half of a painted door), exactly as upstream's `ColorableGlass.paint` walks it; without
the flag only the clicked cell is painted. Every carried glass model keeps the author's Fusion
CTM sheet (a full-layout sheet is cut to the template's 8x6 grid: the author's
two padding rows are outside the template and the pin's tile cutter refuses
them), and the connected look is proved in game: a 2x2 run of ethereal glass joins at its
seam with no frame line while a lone block keeps its frame on every side, the same run and a
lone block of stone glass repeat it on the full template (the corners join only where both sides
do), and ice glass repeats it on the pieced template (one tile per quarter of the face)
(`src/fusion.rs`).

## Known gaps

The painter's eyedropper copies settings from colour-able glass only: for any other block
upstream reads a `BlockColors` tint or a `MapColor`, and the pin exposes the tint on the client
alone (no client-to-server component write) and a `MapColor` id without its RGB; the brush reads
its settings from `minecraft:custom_data`, so only a configured brush paints;
pass-through collision from the stored settings is an API gap; the stored `dark` light
mode is kept on the block entity but emits nothing (per-position light blocking is not
expressible), and the smart
panel's 1024-block cap is only a bound, not the full panel. The `getEntityInsideCollisionShape` hook is still
absent from the pin; the per-entity collision above uses the content schema's declaration
instead. Gravity glass's fall-distance cut is the exact fifth for every entity: the
host's setter for mobs, players and guests, a data merge on the saved field for the rest.
Everything is listed in `notes.md` under "Gaps and deviations".

## Building

```sh
cargo test                       # the pure rule modules (128 tests)
cargo clippy --all-targets -- -D warnings
rm -f Cargo.lock                 # a packed lock changes the artifact
cargo horizon-mod build          # -> target/horizon-mod/glassential.hmod
cargo horizon-mod check glassential.hmod
```

The game half needs a game the launcher built with this package
(`horizon-launcher native-build ports/glassential --instance <i> --trust-native-code`);
`tools/e2e.sh` drives the scenario.

## Licence

MIT. The upstream licence and copyright notice travel in `LICENSE` and
`LICENSE-NOTICE.md`, both inside the package. The port is local-only until the maintainer
approves publishing (campaign rule, `ARCHITECTURE.md` §8).
