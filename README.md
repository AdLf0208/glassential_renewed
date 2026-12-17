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
a living entity slow falling; and the Glassential Brush paints a colour onto a colour-able
block's block entity, which the two full cubes draw as their tint.

## Known gaps

The painter's settings GUI and its eyedropper are not implemented (the brush reads its
colour from `minecraft:custom_data`, so only a configured brush paints); the ten colour-able
shapes store the colour but still draw their untinted model; dynamic light emission and
pass-through collision from the stored settings are API gaps; and the smart panel's
1024-block cap is only a bound, not the full panel. The `getEntityInsideCollisionShape` hook is still
absent from the pin; the per-entity collision above uses the content schema's declaration
instead. Gravity glass's fall-distance cut is a reset where upstream keeps a fifth
(the inside-write vocabulary has no fall-distance setter). Everything is listed in
`notes.md` under "Gaps and deviations".

## Building

```sh
cargo test                       # the pure rule modules (69 tests)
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
