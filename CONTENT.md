# Content inventory

The package `glassential.hmod` is one flat SDK package (mod API `0.2`): the content below
plus the small server half in `src/`.

| Half | Entries |
|---|---|
| blocks | **122** declarations under `data/glassential/horizon/block/` |
| items | **123** item definitions under `assets/glassential/items/` (122 block items + the `glass_painter` brush) |
| recipes | **151** under `data/glassential/recipe/` |
| loot | **122** block tables under `data/glassential/loot_table/blocks/` (silk-touch only, upstream's `dropWhenSilkTouch`) |
| creative tabs | **2** (`glassential:glassential_tab` Functional, `glassential:glassential_tab_misc` Blocks) |
| tags | `minecraft:impermeable`, `minecraft:mineable/pickaxe`, `c:glass_blocks`, `c:glass_blocks/tinted`, the wood/dye families, `glassential:clear_fluid_glass_fluids` |
| models | **686** under `assets/glassential/models/` |
| textures | **239** under `assets/glassential/textures/` |
| lang | **1** (`en_us`) |

Block families (122 = 24 full cubes + 96 shapes + 2 one-way):

- **24 full-cube glasses** — ethereal/reverse/dark-ethereal/ghostly, luminous + tinted,
  redstone + tinted, smart, colour-able + stained, stone/sandstone/ice/iron/obsidian/gravity,
  two clear-fluid glasses, four lamps.
- **96 shape blocks** — panes, slabs, stairs, functional doors and trapdoors, 12 wood-glass
  doors/trapdoors and 16 dyed door/trapdoor sets.
- **2 one-way glasses** — `one_way_glass`, `tinted_one_way_glass`.

**22** of the declarations carry `collision_context_shapes` (the ethereal family's
per-entity collision; the rule is `src/collide.rs`, the writer `tools/gen_collision.py`).

The code half in `src/` also carries the behaviour the content cannot declare: redstone
signal answers, the smart-glass panel, clear-fluid face connections and fluid-face
occlusion, the lava lamps, the tooltips, the one-way renderer, gravity glass's fall rule
(`src/gravity.rs`: downward clamp, fall cut, slow falling), and (0.2.12) the colour-able
painter (`src/paint.rs`: the brush's colour, the block entity's stored `Color` and the
tinted block-entity renderer of every colour-able block (the two cubes as a cube, the ten
shapes as the models their blockstates select, `src/shape_draw.rs` over the generated
`src/shape_models.rs`); the brush item is declared under `horizon/item/`), and (0.2.16) its
light half (`src/light.rs`: the stored `Light` mode and the emission the `light_emission`
part answers; all twelve colour-able declarations declare `dynamic_light`), and (0.2.17) the
`lit` state mirror on the ten shapes (upstream's `ColorableGlass.addProperties` property, so
a light paint is a real block-state edit the light engine re-asks on), and (0.2.18) the
brush's settings screen (`src/painter.rs`: the layout, the click rules and the command line;
`support::PainterUi` draws it on the pin's mod screen, and the registered
`/glassential painter` command writes the settings back onto the held brush; (0.2.22) the
continuous HSV picker with its hue slider, upstream's `GlassPainterScreen` model, replacing the
fixed sixteen-swatch palette), and (0.2.19)
the brush's eyedropper: `support::eyedrop` copies a colour-able block entity's whole settings
set into the held brush on a sneak click (`src/painter.rs::eyedropped` keeps the brush's
area flag); the tint/map-colour fallback for other blocks is a recorded gap. (0.2.20) the
comparator mirror (`src/analog.rs`: the stored `Redstone` strength a colour-able block answers
through the `has_analog_output`/`analog_output` parts; `support::ColorableRefs` keeps the block
entity handle the hook's `LevelHost` cannot resolve, and a paint asks for an output-signal
neighbour update). (0.2.21) the brush's whole-panel paint (`src/paint.rs::panel`: with the
brush's `Area` flag the face-connected panel of the same colour-able block is painted, up to
1024 cells, plus the other half of a painted door; one block entity write per cell).
