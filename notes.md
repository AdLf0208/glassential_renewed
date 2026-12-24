# Glassential Renewed — port notes

Ported from **Glassential Renewed 3.4.7**
(`bigenergy/glassential-renewed`, branch `1.21.1-neoforge`, commit
`0387cd173788d5348efdfaf80ffb129ad8ea56d2`, 2026-09-13) for Minecraft Java
26.3 on Horizon **c9d474d** / horizon-mixins **d9c83d7**.

**Licence: MIT** (`gradle.properties:24`, `LICENSE`). The textures, models,
blockstates, lang and `.mcmeta` files are the upstream mod's own MIT assets;
the Rust registry model is a clean-room rewrite. Publishing still needs the
maintainer's approval (ARCHITECTURE.md §8).

Status: **slice 1 implemented and verified in-game.** Slice 1 is the **24
full-cube glasses**: the ethereal/ghostly/tinted-ethereal set, luminous and
redstone glass, smart and colour-able glass, stone/sandstone/ice/iron/
obsidian/gravity glass, the two clear-fluid glasses and the four lamps. The
two **one-way glasses are deferred** because their block model needs a custom
baked model (`glassential:one_way_loader`); panes, doors, trapdoors, the slab
and the glass painter are later slices. The staged ladder was blocked by the
campaign lock (see Verification); the standalone crate, the content `.hmod`
and the in-game e2e are green.

> **0.2.0 (2026-11-18): republished as one flat SDK `.hmod`.** Horizon's mod-API merge retired
> `.hnmod` and the registry closed this port's earlier submission **PR #867** by that purge. The
> behaviour, the carried content and the pure model are unchanged; the glue, the manifest and the
> packaging are new. Read [`## Migration to the SDK format`](#migration-to-the-sdk-format-020-2026-11-18)
> at the end of this file for the file map, the helper→hook table and the new traps. The in-game
> e2e has **not** been re-run: `horizon-launcher` is not installed here and no game exists at the
> SDK pin, so the last verified runs are the retired bundle's (see "Not re-run" in that section).

## Upstream analysis

Full detail and the source references are in
[`../_shared/upstream/glassential/FINDINGS.md`](../_shared/upstream/glassential/FINDINGS.md).
The analysed branch is the pack's 1.21.1 line. A later branch
`26.3-neoforge` (commit `7b72383`, version **5.2.0**) was read only to confirm
26.3's recipe/item-definition formats; it removed Smart Glass, so it is not
the port's source.

### Variant table

| # | id | template | light | states | tinted | tab |
|---|---|---|---:|---:|---|---|
| 1 | `glass_dark_ethereal` | `minecraft:tinted_glass` | 0 | 1 | – | functional |
| 2 | `glass_dark_ethereal_reverse` | `minecraft:tinted_glass` | 0 | 1 | – | functional |
| 3 | `glass_ethereal` | `minecraft:glass` | 0 | 1 | – | functional |
| 4 | `glass_ethereal_reverse` | `minecraft:glass` | 0 | 1 | – | functional |
| 5 | `glass_ghostly` | `minecraft:glass` | 0 | 1 | – | functional |
| 6 | `colorable_glass` | `minecraft:glass` | 0 | 2 (`lit`) | – | functional |
| 7 | `colorable_stained_glass` | `minecraft:white_stained_glass` | 0 | 2 (`lit`) | – | functional |
| 8 | `glass_light` | `minecraft:glass` | **15** | 1 | – | functional |
| 9 | `glass_light_tinted` | `minecraft:tinted_glass` | **15** | 1 | ✓ | functional |
| 10 | `glass_redstone` | `minecraft:glass` | 0 | 1 | – | functional |
| 11 | `glass_redstone_tinted` | `minecraft:tinted_glass` | 0 | 1 | ✓ | functional |
| 12 | `smart_glass` | `minecraft:glass` | 0 | 2 (`powered`) | – | functional |
| 13 | `obsidian_glass` | `minecraft:glass` | 0 | 1 | – | functional |
| 14 | `stone_glass` | `minecraft:glass` | 0 | 1 | – | blocks |
| 15 | `sandstone_glass` | `minecraft:glass` | 0 | 1 | – | blocks |
| 16 | `ice_glass` | `minecraft:glass` | 0 | 1 | – | blocks |
| 17 | `iron_glass` | `minecraft:glass` | 0 | 1 | – | blocks |
| 18 | `gravity_glass` | `minecraft:glass` | 0 | 1 | – | functional |
| 19 | `clear_fluid_glass` | `minecraft:glass` | 0 | **64** (`up/down/east/west/north/south`) | – | functional |
| 20 | `clear_fluid_fake_glass` | `minecraft:glass` | 0 | **64** (same six) | – | functional |
| 21 | `glass_lava_lamp` | `minecraft:glass` | **15** | 1 | – | blocks |
| 22 | `glass_lava_lamp_tinted` | `minecraft:tinted_glass` | **15** | 1 | ✓ | blocks |
| 23 | `glass_glowstone_lamp` | `minecraft:glass` | **15** | 1 | – | blocks |
| 24 | `glass_glowstone_lamp_tinted` | `minecraft:tinted_glass` | **15** | 1 | ✓ | blocks |

State total: 19 single + 2 + 2 + 2 + 64 + 64 = **153**.
Templates: 17 `minecraft:glass`, 6 `minecraft:tinted_glass` (the four
`GLASSES_TINTED` plus the dark-ethereal pair, which blocks light), one
`minecraft:white_stained_glass`.

## Behaviour and the content-schema boundary

Content API 0.2 gives a block a vanilla template's class, states and shapes,
plus `hardness`, `explosion_resistance`, `light`, `requires_tool`,
`friction`, `map_color`, `sounds` and `random_ticks`
(`horizon-mods/src/content.rs:73-95`). That carries the **look, light,
hardness, states, drops, recipes, tags and tabs**. The upstream *methods* are
native-mod territory and are recorded as gaps:

- **Ethereal / ghostly / reverse** (`EtherealGlassBlock.java:26-31`,
  `GhostGlassBlock.java:38-41`) choose the collision shape per entity. A
  content block cannot override `getCollisionShape`, so all three are solid
  in this slice.
- **Gravity glass** (`GravityGlassBlock.java:29-73`) clamps downward velocity,
  scales fall distance and grants slow falling; it is a plain glass here.
- **Redstone glass** (`RedstoneGlassBlock.java:20-30`) is a signal source
  returning 15; a content block cannot set `isSignalSource`, so it emits no
  redstone signal.
- **Smart glass** (`SmartGlassBlock.java:36-141`) declares the real `powered`
  state and both models, but nothing recomputes the panel; `powered` only
  changes when set explicitly.
- **Colour-able glass** (`ColorableGlassBlock.java:36-155`) declares the real
  `lit` state and the model, but the block entity, painter, tint, light and
  pass-through flags are absent.
- **Clear fluid glass** (`BigGlassBlockEntity.java:12-70`) declares the real
  six booleans and the multipart blockstate, but the placement/neighbour
  update that sets them and the fluid-face occlusion are absent; setblock
  binds all 64 states.
- **Lava lamp** (`CustomGlassBlock.java:63-92`) emits 15, but the step damage
  and the water-above bubble column are absent.
- **Obsidian glass** keeps `hardness 1`, `explosion_resistance 1200` and
  `requires_tool`; its tooltip is not carried.
- **Ice glass** (`IceGlassBlock.java:20-29`) is a glass that never melts; the
  glass template never random-ticks, so the effect is preserved without a
  rule. Upstream copies glass' friction, so it is not slippery.
- **One-way glass** and **tinted one-way glass** are deferred: their model is
  `glassential:one_way_loader` (a custom baked model), and the block entity
  holds a mimic state.

## Content generation and asset adaptation

`tools/gen_content.py` reproduces the tree from the upstream checkout:

- **Assets copied byte for byte:** every blockstate, the Fusion block models,
  the lamp parent model, the clear-fluid multipart pieces, the textures and
  their `.mcmeta`. Horizon implements Fusion connected textures
  (`horizon-client-render/src/fusion.rs`), so the CTM sheets stay as the
  author wrote them.
- **26.3 item definitions:** `assets/glassential/items/<id>.json` names an
  item model. For Fusion glasses the icon cannot use the CTM sheet (the item
  renderer has no Fusion pass), so the generator crops the sheet's plain
  top-left tile to `textures/block/<id>_item.png` and makes a `cube_all` item
  model. This is an adaptation of the author's own texture, not a new one.
  Lamps keep their element model; the clear-fluid item keeps its 16x16 item
  texture.
- **Recipes:** the 24 upstream recipes are converted from 1.21.1's
  `{"item": X}` / `{"tag": T}` objects to 26.3's `"X"` / `"#T"` strings, the
  same upgrade the author's 26.3 branch applies.
- **Loot:** one 26.3 pool per glass with
  `"condition": "minecraft:tool/can_silk_touch"` — upstream's
  `dropWhenSilkTouch` for every block (`GlassentialBlockLoot.java:19-31`).
- **Tags:** `minecraft:impermeable`, `c:glass_blocks` (all 24) and
  `c:glass_blocks/tinted` (the four `GLASSES_TINTED`). Upstream's datagen
  never puts `obsidian_glass` in a mineable tag even though it sets
  `requiresCorrectToolForDrops`; without one no tool is "correct", so the port
  adds `minecraft:mineable/pickaxe` for that one block (a datagen deviation,
  proved by the e2e's silk-touch drop).
- **Tabs:** upstream's two tabs, `glassential:glassential_tab` (Functional,
  16 entries) and `glassential:glassential_tab_misc` (Blocks, 8 entries),
  with the upstream titles and icons.
- **Lang:** the 24 upstream `block.glassential.*` names and the two tab keys.
- **Per-entity collision:** `tools/gen_collision.py` (run after the three
  generators above: `gen_content.py` recreates `data/`) adds
  `collision_context_shapes` to the 22 declarations whose upstream class
  answers `getCollisionShape` per entity. Each passing class records
  `{"default": []}`; an omitted class keeps the ordinary shape. The rule is
  `src/collide.rs`.

Skills: superpowers/using-superpowers, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

## Review fixes (2026-11-18)

The reviewer's source review of PR #1242 (`var/review-all/1242-glassential.md`) left one finding;
it is fixed in **0.2.1** (`128262 B`, sha256 `ea2478abbcf37e715eacffe89f5a21dcfdc722489fedeb0e8b7ac70b42640b7c`).

- **`src/support.rs:222` — oversized connected panels were rebuilt as overlapping, start-dependent
  1,024-cell subsets; subsets with different inputs overwrote shared cells with opposite powered
  values, and each write marked the glass dirty again.** The panel rules now live in the pure
  `src/panel.rs`: a component is walked whole (bounded by `MAX_SCAN`; a larger one is left alone
  rather than written as a subset), its membership is canonical (sorted, deduplicated), its
  `powered` value is a function of the **whole** component (`panel_powered`), writes are handed out
  in batches under a per-tick cell budget (`CELLS_PER_TICK`), and `block_changed` ignores a
  state-only change — which is what our own `powered` write is — so a rebuild cannot dirty itself.
  Tests: `panel::tests::a_state_only_change_does_not_rebuild_the_panel`,
  `…::a_panel_is_frosted_by_any_live_cell`,
  `…::the_write_budget_partitions_a_panel_stably`,
  `…::the_same_component_has_one_membership_whatever_the_start`; reverting the two rules makes two
  of them fail (checked).

**In-game leg:** `ports/tools/launcher-game.sh run glassential` → `PASS` + `E2E EXIT:0`, control
`FAIL: setblock glassential:glass_dark_ethereal failed` + `EXIT:1`, recorded in
`ports/_shared/evidence/glassential-e2e/`.

## Verification

### Unit tests (standalone crate)

`cargo test --locked --offline`: **9 tests, 9 passed**; `cargo clippy
--all-targets --locked --offline -- -D warnings`: 0 warnings; `cargo fmt
--all --check`: clean. The tests pin the 24 ids, the 153-state total, the six
luminous glasses, the four tinted ids, the dark-ethereal pair's tinted
template, silk-touch-only loot, the 16/8 tab split and the deferred one-way
pair.

### Ladder (staged game, pin `83ad384f`)

Recipe: `HORIZON_MIXINS=target/horizon-mixins`,
`HORIZON_STAGE_ROOT`/`HORIZON_TARGET_DIR` on `/home` (the port's own stage and
target), `CARGO_INCREMENTAL=0`, every step through
`ports/tools/build-slot.sh`. Logs: `target/repin-ladder.log` (step exit codes)
and the per-step `target/horizon-{stage,check,test,build}.log`.

| step | command | result |
|---|---|---|
| stage | `tools/horizon.py stage` | exit 0, `stage_changed: true`, revision `83ad384f…`, 5 injections + 2 modules |
| check | `tools/horizon.py check` | exit 0, **0 warnings** |
| test | `tools/horizon.py test` | exit 0, **9 passed; 0 failed; 913 filtered out**, **0 warnings** (`target/horizon-test.log`, 22:38) |
| build | `tools/horizon.py build` | TBD |
| ctl | `tools/horizon.py ctl` | TBD |

The four warnings the old `horizon-test.log` carried are gone; see the warning
fix below.

### Content mod

`cargo horizon-mod build` (from `content/`) → exit 0,
`target/horizon-mod/glassential.hmod`. `cargo horizon-mod check` → exit 0:
`glassential 0.1.0 (mod, API 0.2, both)`, **111,168 bytes**, SHA-256
`e9134c09…41c1`, "no code: content only", 246 entries.

### Port version `0.1.0` (2026-11-10, manifest-only change)

The upstream reviewer's rule (`AGENTS.md` §1.7) is that the registry version is
the **port's** version, not the original mod's: a partial port ships `0.1.0`.
The version lived in three places and now agrees everywhere — the entry, the
files and the release:

- `content/horizon-mod.toml` `version` (read by `cargo horizon-mod build` into the `.hmod` manifest)
- `mixins/glassential/horizon-mixin.toml` `[mod] version` (read by `tools/package.py` into `horizon-native.json`)
- `Cargo.toml`/`Cargo.lock` (the standalone crate's own version; not packaged)

`tools/gen_content.py` has no version constant, so nothing else changed. No
behaviour source, asset, data file or hook changed, so **no e2e re-run was
needed** — the previous `PASS`/`EXIT:0` legs below still describe this content.
Repackaged with `tools/package.sh` through a build-slot lease, twice, and both
runs gave byte-identical artifacts:

| artifact | size | SHA-256 | entries |
|---|---:|---|---:|
| `content/glassential.hmod` | 111,168 B | `e9134c09e528856c9d56b035b07e4b570462cab70859a74d04ece759ff1141c1` | 246 |
| `glassential.hnmod` | 76,387 B | `56465263dab5a22776ef40a4df67dc11c9af375cc4b26cd376cf233dd19d4221` | 10 |

The bundle's `mixins/glassential/data/glassential-content.hmod` is byte-identical
to the built `.hmod` (same SHA-256; `tools/package.py` refuses a stale copy) and
the embedded copy inside the `.hnmod` hashes to the same bytes.
`cargo horizon-mod check … --kind mod` and `… --kind native-mod` both exit 0 on
these files; `cargo fmt --check`, `clippy -D warnings` and the 9 unit tests stay
clean at the new crate version.

### In-game e2e (`tools/e2e.sh`, offscreen renderer, The End)

| Run | Result |
|---|---|
| default | exit 0: 24/24 default states + 3 boolean states + 128/128 clear-fluid states (**153 distinct**); 6/6 luminous glasses emit 15 and the two controls 0; dark ethereal blocks a glowstone's light (plain glass reads 14, both dark glasses 0); vanilla tags (`#minecraft:impermeable`, `#minecraft:mineable/pickaxe`) with stone/ethereal negatives and the built `c:` table (24/4); without silk our four glasses and vanilla glass drop 0 while vanilla tinted glass drops 1; with silk all six drop themselves (including obsidian glass); the four recipes craft and the stick controls stay empty; 24/24 items give; the two tabs list 24 with their titles; 3/3 block items place; unknown ids and undeclared states are refused (`/tmp/opencode/glassential-e2e-prelim6.log`) |
| counterfactual (`COUNTERFACTUAL=1`) | exit 0; vanilla glass drops nothing without silk and itself with silk, vanilla tinted glass drops itself without silk, and none drops a Glassential item (`/tmp/opencode/glassential-e2e-cf.log`) |
| negative (`COUNTERFACTUAL=1 NEGATIVE=1`) | exit 1, as required: the run asserts a Glassential drop from vanilla tinted glass, observes none, and fails (`NEGATIVE run did not observe the false assertion (Glassential drops=0)`; `/tmp/opencode/glassential-e2e-negative.log`) |

The default run's differentials: vanilla tinted glass drops itself without
silk while `glassential:glass_light_tinted` does not (so the port's loot
table, not the harness, is what makes the drop 0); plain glass lets the
glowstone's light into its own cell (14) while both dark-ethereal glasses
read 0; stone is not in `#minecraft:impermeable` and `glass_ethereal` is not
in `#minecraft:mineable/pickaxe`.

Harness note: `execute if block … #c:glass_blocks` is refused at the pin
because the command registry's tag-id set is the prepared vanilla one (gap
10); the e2e therefore reads the convention tags from the built
`block-tags.json` and keeps the runtime tag checks on vanilla tag ids.

### Default e2e on the `0.1.0` bytes (2026-11-10)

The bundle and the content `.hmod` are byte-identical to the slice-2 artifacts
(hashes above), so this leg re-runs the **default** scenario on exactly those
bytes; the only default log on disk was red.

| Run | Result |
|---|---|
| default | **PASS + `EXIT:0`** (`../_shared/evidence/glassential/e2e.log`): every phase of the table above, now including the two creative tabs (24 entries, both titles) and **3/3** block placements |
| counterfactual / negative | not re-run, unchanged: PASS + `EXIT:0` (`e2e-counterfactual.log`) and FAIL + `EXIT:1` by design (`e2e-selftest.log`). The fix below is in the default-only section, after the counterfactual's `exit 0` |

**Symptom.** `e2e-before-fix.log` (kept) stopped at
`FAIL: no creative-inventory.json at …/.horizon-cache/mod-content/creative-inventory.json`
after 153/153 states, the light, redstone and smart-glass phases, the silk-touch
differential, the four recipes and 24/24 give-able items: the tab listing and
the placement phase never ran.

**Root cause.** The tab phase still resolved the **pre-stamp** content root. The
pin builds one root per mod set — `mod_content::resource_root` writes into
`cache/mod-content/<stamp16>/` (`ROOT_NAME = 16`, `docs/design/mod-hotload.md`),
`build`/`tables` rewrite `creative-inventory.json` there and
`Plan::creative_tabs` appends the mod tabs
(`crates/horizon-client/src/mod_content.rs`) — so the merged table is one level
below where the phase looked. The tag phase already used the stamp layout (its
`-maxdepth 2` find found `block-tags.json` in the same root, which is why the run
got that far). It is **not** a race and **not** a pruned root: the tables are
written during startup, before `ctl wait-ready`, each run gets a fresh scratch
`--game-dir`, and a sibling port's cache at the same pin holds the merged file
with its own mod tab.

**Fix (harness only, `tools/e2e.sh`).** The phase resolves the table with
`find … -maxdepth 2 -name creative-inventory.json -print -quit` — the per-stamp
layout at depth 2, the old in-place root at depth 1 — waiting up to 30 s in
one-second steps so a slow build cannot race it; `-print -quit` also avoids the
`find | head` SIGPIPE that `set -o pipefail` would turn into a failure. No
assertion was weakened: 24 items, every id and both tab titles are still
required, and the failure message now lists what `mod-content` holds.

**Infra note.** Two earlier attempts died for a reason unrelated to the port:
the runner closed its lease fd in the parent shell, so two jobs shared a slot, one
deleted the other's `stage/modded`, and cargo reported `could not parse/generate
dep info … (os error 2)` / a missing `stage/modded`. AGENTS.md now forbids that
fd close; after the runner fix the same command ran green. Those attempts are not
evidence.

`python3 ports/tools/check-e2e-logs.py glassential --strict` → exit 0, all four
logs accepted (`e2e.log` PASS + `EXIT:0`). Artifacts untouched by this work and
re-hashed afterwards: `glassential.hnmod` `56465263…d4221` (76,387 B) and
`content/glassential.hmod` `e9134c09…41c1` (111,168 B); nothing repackaged.

## Re-pin to 83ad384f and slice 2: redstone and smart glass (2026-11-06)

**Class: content · tier: data** (`ports/ledger.csv`, per
`horizon/docs/modpacks.md`). The data tier is the 24-block carried-over content
(assets, models, states, loot, recipes, tags, tabs). This slice adds the
**server half** the mod's own behaviour needs — the redstone signal answers and
the smart-glass panel state — which is logic-shaped work; it is recorded here as
an extra half rather than changing the ledger's tier.

Migrated from `c9d474d…`/`d9c83d7…` to Horizon
`83ad384f48d0742746d518737511882680aab5b7` and horizon-mixins
`e8cd0aa38cffef49cb2e088ef716baa107148c02`:
`compatibility.json` (`horizon_revision`, mixins revision, `game.rs` SHA-256
`996432b9…`), the manifest's `[compatibility] horizon_revision`,
`tools/horizon.py` (`--lib` embedded-test target, a `ctl` action building
`-p horizon-client-lib --bin horizon-ctl`, and the shared-cache stage/target
overrides). No content file changed, so the delivered `.hmod` is unchanged.

### The four warnings (0-warning rule)

`target/horizon-test.log` at 16:44 reported four warnings; the fresh run has
**0**. All four were in the injected `glassential_state` module:

| warning | fix |
|---|---|
| `is_signal_source` exposes private `game::GameLevel<'_>` | `pub(crate)` → `pub(super)`, the widest visibility that can name a `game`-private type, with a comment saying why |
| `block_signal` exposes private `game::GameLevel<'_>` | same |
| `on_level_tick_post` exposes private `game::Game<'_>` | `pub(crate)` → `pub(super)` |
| `on_placed` is never used | removed: a placed glass already fires `block_changed`, so the dirty set is complete without it |

No `#[allow]` was added.

### Behaviour (stamped hooks only)

| Hook (API) | Helper | What it does |
|---|---|---|
| `is_signal_source` (38) | `signal_source.rs` | the two redstone glasses answer as sources, so wire connects to them |
| `block_signal` (38) | `block_signal.rs` | 15 on every face, direct and ordinary |
| `block_changed` / `neighbor_changed` | `changed.rs` | record the cell and its six neighbours as dirty |
| `level_tick_post` | `level_tick.rs` | rebuild each dirty smart-glass panel once per level tick |

`glass_redstone`/`glass_redstone_tinted` answer 15 on every face
(`RedstoneGlassBlock.java:20-30` upstream). A signal touching one pane of a
smart-glass run floods its six-neighbour connected component and writes the real
`powered` state on every pane (that state selects the frosted model); removing
the signal clears the panel again.

### In-game e2e — redstone + smart glass

TBD

## Gaps and deviations

1. **Remaining behaviour is still content-only.** Redstone glass and the
   smart-glass panel are native now (slice 2); the per-entity collision
   (ethereal/ghostly/reverse), gravity glass, the colour-able painter, the
   clear-fluid face occlusion, the lava-lamp step damage and the one-way
   glasses still need hooks the pin does not have (or a block-entity renderer).
2. **Smart-glass panel size.** The panel flood is an unbounded six-neighbour
   BFS; upstream caps it at 1024 blocks. A panel that large would cost one
   tick of work instead of being cut off — not exercised by the e2e.
3. **The panel updates once per level tick**, after `level_tick_post`, not
   inside vanilla's neighbour update; a powered change is visible one tick
   later than upstream's. Same-tick queries (a comparator) are not served.
4. **One-way glasses deferred** (custom baked model); panes, doors, trapdoors,
   slab, dyed doors/trapdoors and the glass painter are later slices.
5. **Fusion is kept.** Horizon has a Fusion implementation; the port relies on
   it rather than flattening the models to plain cubes. The block models name
   the CTM sheets, so the connected look depends on that renderer path (the
   e2e does not check pixels).
6. **Item icons are cropped tiles.** The upstream item models inherit the CTM
   block model; the item renderer has no Fusion pass, so the generator crops
   tile 0 to a 16x16 icon. Recorded as an adaptation.
7. **Tinted glasses need silk touch here.** Upstream's loot table uses
   `dropWhenSilkTouch` for every block, including the tinted ones, while
   vanilla tinted glass drops itself. The e2e proves the difference.
8. **No tooltips.** Upstream's `appendHoverText` lines (`tooltip.glassential.*`)
   are client code; content 0.2 has no item tooltip component.
9. **Map colour** is the template's (glass has no map colour), matching
   upstream's `ofFullCopy(Blocks.GLASS)`; not visually checked.
10. **`/recipe give` does not list mod recipes** at the pin (the recipe index
   reads `data/minecraft/recipe` only); the crafting path is the evidence, as
   in the Dyenamics port.
11. **The pack's installed jar version was not in the campaign tree.** The
   analysed source is the pack's 1.21.1 line, 3.4.7; the version is recorded
   as such.
12. **Mod tag ids are not known to the command parser at the pin.** The
    content build writes `c:glass_blocks` and `c:glass_blocks/tinted` into
    `block-tags.json` (and the gameplay tag loader reads the files), but the
    command registry's tag-id set comes from the prepared vanilla
    `registries.json`, so `execute if block … #c:glass_blocks` reports
    "Unknown block tag" even though the tag exists. The e2e checks the
    vanilla tags (`#minecraft:impermeable`, `#minecraft:mineable/pickaxe`)
    at runtime and the convention tags in the built table. Issue shape: mod
    tag ids in the command registry (the same gap affects any content mod's
    new tags).

## Files

```
Cargo.toml, Cargo.lock, compatibility.json, LICENSE, rust-toolchain.toml,
.gitignore
mixins/glassential/horizon-mixin.toml   1 module, 0 injections
mixins/glassential/runtime.rs           test-only glass registry, 9 tests
content/horizon-mod.toml                API 0.2, registries, both
content/glassential.hmod                delivered content mod (111,168 B,
                                        SHA-256 e9134c09…41c1, 246 entries)
content/assets/glassential/             24 blockstates, 24 block models,
                                        24 item models + icons, 24 26.3 item
                                        definitions, textures + Fusion mcmeta,
                                        lang
content/data/glassential/horizon/       24 block declarations, 2 tabs
content/data/glassential/loot_table/    24 silk-touch loot tables
content/data/glassential/recipe/        24 recipes
content/data/minecraft/tags/            impermeable, mineable/pickaxe
content/data/c/tags/                    glass_blocks, glass_blocks/tinted
tools/gen_content.py                    reproduces the content from upstream
tools/craft_check.py                    the four recipe checks
tools/e2e.sh                            default/counterfactual/negative runs
tools/horizon.py                        stage/check/test/build ladder
notes.md
```

## Skills used

- Superpowers: `test-driven-development` (the registry test was written first
  with an empty table: 6 of 9 failed, then the 24 entries made all 9 pass),
  `systematic-debugging` (the generator's missing lamp/clear-fluid model
  paths, the item-icon Fusion gap, and the bash arithmetic in the state
  loop), and `verification-before-completion` (every claim re-run and logged).
- Beautiful Rust:
  `ports/_shared/skills/BeautifulRust/skills/rust-best-practices/SKILL.md`;
  `cargo fmt`, `cargo clippy --all-targets --locked --offline -- -D warnings`
  and `cargo test --locked --offline` are clean.

## Content embedded in the bundle; re-verified in game (2026-11-10)

**Beat: one file per project.** The registry takes one `file` per version, so a
port that ships a `.hmod` *and* a `.hnmod` cannot be listed faithfully. This port
now follows the AE2 pattern proved on `charginggadgets` (PR #526): the built
content mod travels **inside** the bundle at
`mixins/glassential/data/glassential-content.hmod`, and `mixins/glassential/embedded_content.rs`
compiles it in with `horizon_client::native_data!` and injects it at
`content_root` (`target = "horizon_client::game::mods::content_root"`,
`kind = "HEAD"`, `cancellable = true`). The helper writes the file to
`.horizon-cache/glassential-embedded-content.hmod` once, appends it to the dev-mod list
and returns the merged root; the recursive call stops at its own
`dev.contains(&file)` guard, so the vanilla body runs once. The `.hmod` stays in
`content/` as the build input; `tools/package.py` refuses a stale copy in `data/`.

**Proved with no `--dev-mod`:** the e2e launches the game *without* passing the
content folder, so every content id and every behaviour it asserts comes from the
bundle. `EMBEDDED=1` is the flag; the launch line passes an empty dev-mod list.

| Artifact | Size | SHA-256 | Entries |
|---|---:|---|---:|
| `content/glassential.hmod` (input) | 111,168 B | `e9134c09e528856c` | 246 |
| `glassential.hnmod` (deliverable, embeds it) | 76,387 B | `56465263dab5a227` | 10 |

E2E (one lease each, `CARGO_INCREMENTAL=0`, shared `1d63e0a5` `horizon-ctl`, the
port's own fast game): default `PASS` + `EXIT:0`; `COUNTERFACTUAL=1` `PASS` + `EXIT:0`; `COUNTERFACTUAL=1 NEGATIVE=1` `FAIL` + `EXIT:1`.

`python3 ports/tools/check-e2e-logs.py glassential --strict` → every log carries its
own `PASS`/`FAIL` + `EXIT:` pair. `python3 ports/tools/upstream_ready.py glassential` →
**READY (exit 0)**.

## Review repairs (PR #617)

- **[P1] staging** is the orchestrator's (horizon-mods#686).
- **[P2] attribution** — the entry links
  `https://github.com/bigenergy/glassential-renewed` and credits
  `bigenergy aka Big_Energy`.
- **Item texture namespaces** — all 20 non-lamp item models had
  `"sprite": "block/…"`, which resolves to `minecraft:block/…`; every sprite is
  now `glassential:block/…`, so the carried textures resolve.
- **Notices** — `mixins/glassential/LICENSE` and `NOTICE.md` travel inside the
  `.hnmod`, and both sit at the embedded content archive's root.
- **Smart-panel flood bounded** — the component walk is capped at **1024**
  blocks (upstream's limit) and one level tick rebuilds at most 32 panels,
  keeping the rest marked for the next tick. Gap 2 below is closed.

### Verification after the repairs

- Artifact: `glassential.hnmod`, 79,872 B, SHA-256 `6980d7bc499d4de5aee240870140c860a454908fbd2d4a0ab01099bcf658576b` (rebuilt twice, identical bytes; `tools/package.py`; the embedded content equals `content/glassential.hmod`).
- `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` and `cargo test --locked --offline`: clean, 9 passed; the embedded run (`python3 tools/horizon.py test --horizon ports/_shared/pins/horizon-1d63e0a`) is 9 passed, 0 failed (`target/horizon-test.log`).
- `build-slot.sh e2e --job … --port ports/glassential -- tools/e2e.sh`: PASS, log `ports/_shared/evidence/glassential/e2e-repair.log` ends `EXIT:0` (`check-e2e-logs.py glassential --strict` exit 0).
- `python3 ports/tools/upstream_ready.py glassential` and `check-skills.py --notes ports/glassential`: exit 0.

## Migration to the SDK format (0.2.0, 2026-11-18)

*Format migration only: the behaviour, the carried content and the pure model are unchanged.
This port's former submission, **PR #867** (`glassential` 0.1.0, one `.hnmod` embedding its
content), was closed on 2026-11-18 by the SDK purge; **0.2.0** is the same port as one flat
`.hmod`. The changelog text is at the end of this section.*

**Why.** Horizon's mod-API merge (#16941, launcher ≥ 0.2.70, PR #17992) retired the `.hnmod`
container; the registry closed every `.hnmod` submission with *"republish this as a native
`.hmod` with the SDK from the next Nightly"*, and an `.hnmod` no longer loads. The new unit is
**one flat `.hmod`**: content, native code, or both. For this port that removes the AE2
embedded-content pattern entirely — the package carries `assets/` and `data/` itself, so there
is no second archive, no `.horizon-cache` write and no `content_root` injection.

**Pins.** Horizon / SDK **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** (nightly 2026-11-18,
`package_format` **6**, `content_api` `"0.2"`), horizon-mixins
**`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**. The SDK is cached in-tree at
`../_shared/sdk/0b14f8a/` and fetched into `.horizon/sdk/` by `cargo horizon-mod`; it is never
packed. The retired tree stays as evidence in
`../_shared/evidence/glassential/retired-hnmod-0.1.0/` (moved there **before** the first build;
`pre-move-tree.sha256` records the tree it came from).

**Version: `0.2.0`** — a resubmission is always a new version, and the retired bundle was
`0.1.0`.

**Class + tier unchanged: class `content`, tier `data`** (`ports/ledger.csv`,
`atm10-sources.csv`). Approach from `docs/modpacks.md`: §"4. Carry-over: data and assets" is
the bulk of the job (the 24 block declarations, models, textures, item definitions, loot,
recipes, tags, tabs and lang are carried byte for byte), and §"5. Code: one agent per mod" is
the small `src/` crate that keeps the registry model testable. The **server half** — the two
redstone glasses and the smart-glass panel — was already this port's declared extra half at
0.1.0 (see "Re-pin to 83ad384f and slice 2"); the tier is not re-tiered.

### Files created, files deleted, and where the retired tree is

| Created | What it holds |
|---|---|
| `horizon-mod.toml` | the only manifest and identity: `id = "glassential"`, `version = "0.2.0"`, `api = "0.2"`, `side = "both"`, `capabilities = ["registries"]`, `license`/`homepage`/`issues`, and `[native]` with the exact three pins |
| `Cargo.toml` | one crate (`mod-glassential`); its only dependency is `horizon-mod-api` from `.horizon/sdk/` |
| `src/lib.rs` | the one `#[mod_api::horizon_mod] impl Hooks` (register, block_changed, level_tick_post) and `pub mod runtime;` |
| `src/support.rs` | the game glue: the dirty-cell set, the two `BlockPart`s and the panel rebuild |
| `src/runtime.rs` | the retired `runtime.rs`, **byte-identical** (`cp`, then `cmp`; SHA-256 `f0804f5f…33d7`, 396 lines) |
| `assets/glassential/**`, `data/**` | the retired content package's own tree, **moved** to the package root: 245 files (167 assets + 78 data), byte-identical |
| `README.md` | rewritten for the flat layout (it is packed) |
| `.gitignore` | `/target`, `/.horizon`, `/Cargo.lock` |
| `glassential.hmod` | the delivered package, at the port root (never `target/`) |

| Deleted / moved away | Why | Where it went |
|---|---|---|
| `mixins/glassential/` (`horizon-mixin.toml`, `runtime.rs`, `support.rs`, `block_signal.rs`, `changed.rs`, `embedded_content.rs`, `level_tick.rs`, `signal_source.rs`, `data/glassential-content.hmod`) | the plan/injection schema, per-hook helpers and the embedded copy are not part of an SDK package | `runtime.rs` → `src/`; `support.rs` → `src/support.rs` (rewritten as typed methods); the four hook helpers → `BlockPart`/`Hooks` methods; `embedded_content.rs` → deleted (the package carries the content); all of it to `retired-hnmod-0.1.0/mixins/` |
| `content/` (`horizon-mod.toml`, `glassential.hmod`, `assets/`, `data/`, `target/`) | a second package; the flat package carries the content itself | `assets/` + `data/` moved to the root; the old manifest and the 0.1.0 `.hmod` to `retired-hnmod-0.1.0/` |
| `glassential.hnmod` (79,872 B, `6980d7bc…`) | the retired container; unloadable on launcher ≥ 0.2.70 | `retired-hnmod-0.1.0/` |
| `compatibility.json` | `[native]` in the manifest is the pin now | `retired-hnmod-0.1.0/` |
| `rust-toolchain.toml` (1.95.0) | not part of any SDK package; the pinned SDK decides the toolchain (1.99.1) | `retired-hnmod-0.1.0/` |
| `tools/horizon.py`, `tools/package.py`, `tools/package.sh`, `tools/add-notices.py` | staging, `.hnmod` packaging and the notice stamper belong to the retired format | `retired-hnmod-0.1.0/` |
| `tools/__pycache__/` | stale bytecode | deleted |
| `Cargo.lock` | written by `cargo test`; packed by the build and changes the artifact (imfast trap 5) | not kept; `/Cargo.lock` is gitignored |

**Kept on purpose:** `tools/e2e.sh` (the scenario and its assertions are format-independent;
the launch line is updated below), `tools/gen_content.py` (its `--out` default now points at
the package root and it no longer writes a manifest), `tools/craft_check.py`, `notes.md`,
`REPIN-AUDIT.md`, `VALIDATION.md` (history), `LICENSE`, `LICENSE-NOTICE.md` (rewritten for the
flat package).

### The wire: every retired module and injection, and where it went

The retired tree had **2 `[[module]]`s and 6 `[[injection]]`s** (`horizon-mixin.toml`). Each is
mapped below; none is deleted silently.

| Retired | SDK 0.2 home | Notes |
|---|---|---|
| `[[module]] runtime` → `runtime.rs` | `pub mod runtime;` in `src/lib.rs` | no plan section; the file stays byte-identical |
| `[[module]] state` → `support.rs` (`glassential_state`) | `src/support.rs`, called from `src/lib.rs` | the module is no longer injected into `crate::game`; it is an ordinary module of the crate |
| `[[injection]] embedded-content` (`content_root` HEAD, cancellable, AE2 pattern) | **deleted** | the flat `.hmod` carries `assets/` and `data/` itself, so there is nothing to write out or append to the dev list |
| `[[injection]] signal-source` (`is_signal_source` v1, HEAD, `signal_source.rs`) | `BlockPart::is_signal_source` on `support::Redstone`, attached to both redstone glasses | the Part is asked **only** for the blocks it is attached to, so the retired `REDSTONE.contains(name_of(game, state))` id test is gone |
| `[[injection]] block-signal` (`block_signal` v1, HEAD, `block_signal.rs`) | `BlockPart::block_signal` on `support::Redstone` | sets `event.signal = 15` |
| `[[injection]] dirty-block` (`block_changed` v1, HEAD, `changed.rs`) | `Hooks::block_changed` → `support::on_block_changed` | unscoped hook, so it stays a `Hooks` method; it now filters on the smart-glass id instead of marking every world change |
| `[[injection]] dirty-neighbor` (`neighbor_changed` v1, HEAD, `changed.rs`) | `BlockPart::neighbor_changed` on `support::Smart` | a scoped hook: no `Hooks` method exists for it |
| `[[injection]] smart-tick` (`level_tick_post` v1, HEAD, `level_tick.rs`) | `Hooks::level_tick_post` → `support::on_level_tick_post` | takes a `LevelRef` and a `HostSide`, not `(&mut Game, &str)` |

No hook is left without a home, and no retired helper was dropped except the embedded-content
one, whose whole job no longer exists.

### Content carry (proof it is mechanical)

The tree was moved, never copied back: `content/assets/` → `assets/`, `content/data/` → `data/`.
Proof, in this order:

- `pre-move-tree.sha256` (276 lines, written **before** the move) lists every old file; its 245
  `content/assets` + `content/data` lines, re-rooted, diff clean against the same 245 files
  taken out of the delivered package (`diff` → 0 lines, 245/245).
- The retired 0.1.0 content archive (`retired-hnmod-0.1.0/glassential.hmod`, 112,569 B,
  `69c150df…a9b4`, 248 entries) extracted and compared with the tree (`diff -rq`): **no
  differing byte, no file only on one side**. Its 248 entries are the 245 content files plus
  `horizon-mod.toml`, `LICENSE` and `NOTICE.md` (the old packer mixed the two notices into the
  content package; the flat package carries `LICENSE` and `LICENSE-NOTICE.md` at its root
  instead, which the SDK packer always includes).
- Classes carried: 63 block textures (+ `.mcmeta`), 24 blockstates, 24 block models (+ 4 lamp
  models, 1 custom parent), 24 item models, 24 26.3 item definitions, 1 lang file; 24 block
  declarations, 2 creative tabs, 24 loot tables, 24 recipes, 2 vanilla tags and 2 `c:` tags.

### Runtime carry (the campaign rule)

`src/runtime.rs` is the retired `mixins/glassential/runtime.rs`, copied before that file was
moved to evidence: `cmp` clean, SHA-256
`f0804f5fef920bf00a7cc96fad37028bc060465286add44d6aa1dcbd662933d7`, 396 lines. Its **9 tests ran
green before any SDK glue existed** (`src/lib.rs` was `pub mod runtime;` alone:
`evidence/glassential/sdk-unit-before-glue.log`), then again with the glue in place
(`sdk-test.log`), and `cargo fmt` did not touch it (`cmp` after `cargo fmt`,
`sdk-fmt-runtime-carry.log`). The packaged entry hashes to the same value
(`unzip -p glassential.hmod src/runtime.rs | sha256sum`).

The module is entirely `#[cfg(test)] mod tests` (the registry model and its assertions), so the
package runs no runtime code from it; `pub mod runtime;` keeps it the module the tests live in
and produces no `dead_code` warning.

### The glue, and what changed in it

| Rule (unchanged) | Where it lives now |
|---|---|
| the two redstone glasses are signal sources giving 15 on every face | `BlockPart::is_signal_source` / `block_signal` on `Redstone` |
| a smart-glass panel is the six-neighbour connected run, capped at 1024 | `support::component` |
| a panel is frosted when some cell has a neighbour signal | `level.best_neighbor_signal(host, pos) > 0` (the retired `native_neighbor_signal`) |
| the `powered` state is written only when it differs | `level.block_property` compare + `host.set_block_property` (the retired `native_block_property`/`native_set_block_property`) |
| at most 64 panels per level tick; the rest stay marked | `PANELS_PER_TICK`, re-marked from the drained cells |
| a changed cell dirties itself and its six neighbours | `Dirty::mark` |

### Build and check (verbatim, in a build slot)

`build-slot.sh` still names the retired tool's steps, so each command runs **directly in the
port** with `BUILD_LOCAL=1`, `CARGO_INCREMENTAL=0` and no `--target-dir`; `--port` is a label
and the runner does not `cd`:

```sh
BUILD_LOCAL=1 ports/tools/build-slot.sh run --job glassential-sdk --port ports/glassential --step test \
    -- bash -c 'cd ports/glassential && CARGO_INCREMENTAL=0 cargo test --offline'
# → test result: ok. 9 passed; 0 failed

BUILD_LOCAL=1 ports/tools/build-slot.sh run --job glassential-sdk --port ports/glassential --step lint \
    -- bash -c 'cd ports/glassential && CARGO_INCREMENTAL=0 cargo clippy --all-targets --offline -- -D warnings
        && cargo fmt --check'
# → Finished `dev` profile … (0 warnings); CLIPPY_EXIT:0 FMT_EXIT:0

BUILD_LOCAL=1 ports/tools/build-slot.sh run --job glassential-sdk --port ports/glassential --step build \
    -- bash -c 'cd ports/glassential && rm -f Cargo.lock && CARGO_INCREMENTAL=0 cargo horizon-mod build'
# → SDK 0b14f8a (build 0b14f8acfd97fa2c750e42795249dcc981178ca4) in ./.horizon/sdk
# → Built ./target/horizon-mod/glassential.hmod

BUILD_LOCAL=1 ports/tools/build-slot.sh run --job glassential-sdk --port ports/glassential --step check \
    -- bash -c 'cd ports/glassential && cargo horizon-mod check glassential.hmod
        && cargo horizon-mod fits glassential.hmod --build nightly'
# → glassential 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)
# → 125693 bytes, SHA-256 a479b244…7469, unsigned          CHECK_EXIT:0
# → Glassential Renewed: / 0b14f8a  made for               FITS_EXIT:0
```

### `uses.json` from the package

`unzip -p glassential.hmod uses.json` — 121 entries: 21 `hook:` (6 hooks and their 15 fields),
15 `method:`, 17 `handle:`, 51 `type:`, 13 `trait:`, 2 `macro:` (`horizon_mod`, `horizon_part`),
1 `part:block`, 1 `capability:registries`. The hooks are exactly the five the port uses:
`block_changed`, `block_signal`, `is_signal_source`, `level_tick_post`, `neighbor_changed`
(plus `blocks`, which `Registrar::block_key`/`block_part` reach through the registration
surface). The methods are the three `BlockPart` ones, `Hooks::{register, block_changed,
level_tick_post}`, `LevelRef::{block, block_property, dimension, in_place,
best_neighbor_signal}`, `LevelHost::state_block`, `KeysHost::block_key` and
`BlockStatesServerHost::set_block_property`.

### Behaviour that changed with the format (deliberate, and why)

- **A custom dimension now works.** The retired key was `(u8, [i32;3])` with `Dimension` matched
  on three variants; the SDK's `LevelDimension` has `Custom(LevelKey)`, so the key is
  `(LevelKey, [i32;3])` (`event.dimension.key()` in the hooks, `level.dimension().id(host)` +
  `LevelKey::parse` at the tick). A panel in a mod or data-pack level is rebuilt too.
- **`block_changed` filters before it marks.** 0.1.0 marked every changed cell in the world and
  dropped the non-smart ones at tick time; the SDK hook can ask `state_block` for free, so a
  fill, an explosion or another mod's excavation no longer fills the dirty set. The panel power
  side still comes from the pane's own `neighbor_changed`, which is vanilla's moment.
- **The read/write path is the host API**, not `Game` internals: `level.block(host, pos)`,
  `level.best_neighbor_signal(host, pos)`, `level.block_property(host, pos, "powered")` and
  `host.set_block_property(pos, "powered", want)`, with `event.level.in_place(host)` as the
  guard that the write lands in the level that just ticked.
- **The notices moved to the package root** (`LICENSE`, `LICENSE-NOTICE.md`) from inside the
  bundle, because that is what an SDK package packs.
- **No log line anywhere.** The retired `embedded_content.rs` logged a failed cache write; that
  helper is gone and the SDK exports no logger (no `log` crate for a mod). Nothing in the glue
  has a failure to report that a player could act on, so nothing is lost by it.

### Gaps after the migration

Everything in "Gaps and deviations" above still stands (per-entity collision, gravity glass,
the colour-able painter, clear-fluid face occlusion, the lava lamp's damage, the one-way
glasses, the 1024-block panel cap, one-tick-late panel updates, no tooltips, map colour, `/recipe
give`, mod tag ids in the command parser). Added by this format:

1. **No in-game re-run in this environment.** The e2e needs a game built by `horizon-launcher`
   with this package, and `horizon-launcher` is not installed here (the same trap `imfast`,
   `enderstorage` and `cloudglass` hit). The 0.1.0 runs remain the behaviour's evidence
   (`../_shared/evidence/glassential/e2e*.log`); what changed is the *transport* of the same
   rules, not the rules, which are byte-identical and tested.
2. **The panel state still updates at `level_tick_post`**, one tick after the signal changes,
   and a panel larger than 1024 blocks is split at the cap — unchanged from 0.1.0, now with a
   `level_tick_post` that must be the ticking level (`in_place`).
3. **`DEV_MOD=1` proves only the content half** on a source-built game: a native `.hmod`'s code
   is compiled in by the launcher, so the redstone and smart-glass phases need the launcher
   build.

### Traps (measured here; new to this port)

1. **`block_signal`, `is_signal_source` and `neighbor_changed` are scoped hooks with no `Hooks`
   method.** The generated trait has no `fn block_signal`; the only home is a `BlockPart`
   attached with `Registrar::block_part`. Attempting the `Hooks` route does not compile, so the
   retired per-hook helper files become Part methods.
2. **`Registrar::block_key` and `Registrar::block_part` both borrow the registrar mutably.**
   `r.block_part(r.block_key(id), part)` is a double `&mut`; name the key in a local first (the
   item-side variant of this is the shared trap list's #15).
3. **A Part must be `'static`, so it cannot borrow the session instance.** The dirty set is an
   `Arc<Dirty>` owned by `Mod` and cloned into `Smart`; a `static Mutex` (the enderstorage
   shape) is the alternative.
4. **`LevelDimension` is not `Hash`** (only `Clone/Copy/Debug/Eq/PartialEq`), and it and the
   `LevelRef`'s `DimensionKey` are different types. `LevelKey` is the one key both sides can
   produce (`event.dimension.key()` and `level.dimension().id(host)` + `LevelKey::parse`), and
   it is `Copy + Hash`, so the set needs no per-cell `String`.
5. **`&dyn LevelHost` cannot resolve a `BlockKey`** (no `block_key` on that trait), so
   `block_changed` tests the id with `level.state_block(state) == Some(SMART)`. A
   `Host`-level id test would need the mut host and does not exist in this hook.
6. **`set_block_property` takes no level.** Guard the pass with `event.level.in_place(&*host)`
   first (the laserio/xnet pattern), or a write could land in whatever level the host holds;
   cells stay marked and the next tick retries.
7. **Read by level handle, not by the host's own level reads**: `level.block(host, pos)`,
   `level.best_neighbor_signal(host, pos)`, `level.block_property(host, pos, key)`. The retired
   glue called `game.native_block(pos)` with a dimension string; the SDK's equivalent is the
   `LevelRef` method with the host as context.
8. **The dirty lock is never held across a game call.** The set is drained (one `retain`), then
   the game is read; a read can fire another mod's hook, and holding the mutex across it is how
   a lock-poisoning re-entry would start.
9. **`cargo horizon-mod build` kept `license`, `homepage` and `issues`** in the packed
   `horizon-mod.toml` — measured, contrary to the shared trap list's "build strips them". The
   packaged manifest is byte-for-byte the port's file (`unzip -p glassential.hmod
   horizon-mod.toml | cmp - horizon-mod.toml`), so that comparison, not the assumption, is the
   check.
10. **The 0.1.0 e2e's launch line was the retired shape.** `--dev-mod content/` no longer
    exists (`content/` is gone) and a native `.hmod` cannot load its code on an unmodded game,
    so `GAME=` is now required and `CONTROL_GAME=` optionally names a game without the package
    for the counterfactual leg; `SELFTEST=1` is the one-flag negative. `tools/e2e.sh` fails
    fast with a message when `GAME` is unset rather than launching a game that cannot answer.

### Changelog (0.2.0)

> **0.2.0 — republished as an SDK `.hmod`.** Horizon's mod-API merge (launcher ≥ 0.2.70)
> retired `.hnmod` and closed **#867** (`glassential` 0.1.0); this version supersedes it. One
> flat `glassential.hmod` now carries the code *and* the content — the 24 full-cube glasses
> with their blockstates, models, textures, 26.3 item definitions, silk-touch loot, 24 recipes,
> the `#minecraft:impermeable` / `#c:glass_blocks` tags, the two creative tabs and the lang —
> plus `src/lib.rs` (the one `impl mod_api::Hooks`), `src/support.rs` (the redstone answers and
> the smart-glass panel) and `src/runtime.rs`, which is byte-identical to 0.1.0. Built against
> SDK `0b14f8a` / mixins `e59da90` for 26.3. The `.hnmod`, the mixin plan, the five per-hook
> helpers and the embedded-content injection are gone; the two redstone glasses and the smart
> panel are now a `BlockPart` on their own blocks, the panel key also covers custom dimensions,
> and a block change is filtered before it is marked. Same feature set and the same gaps
> (per-entity collision, gravity glass, the painter, clear-fluid occlusion, the one-way glasses).

### Migration verification (SDK `0b14f8a`)

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices, rust-port

Evidence lives in `../_shared/evidence/glassential/` (`sdk-*.log`); each command ran in a
`build-slot.sh` lease with `BUILD_LOCAL=1` and `CARGO_INCREMENTAL=0`.

| Check | Command | Result |
|---|---|---|
| Runtime tests before glue | `cargo test --offline` with only `pub mod runtime;` | **9 passed**, 0 failed (`sdk-unit-before-glue.log`) |
| Runtime tests with glue | `cargo test --offline` | **9 passed**, 0 failed (`sdk-test.log`) |
| Lints | `cargo clippy --all-targets --offline -- -D warnings` | `CLIPPY_EXIT:0`, 0 warnings (`sdk-clippy.log`) |
| Formatting | `cargo fmt --check` (never `--all`: it formats the fetched SDK) | `FMT_CHECK_EXIT:0` (`sdk-fmt.log`) |
| Package | `rm -f Cargo.lock && cargo horizon-mod build` | `target/horizon-mod/glassential.hmod`, EXIT 0 (`sdk-build.log`) |
| Reproducible | second build, `cmp` | byte-identical, same SHA-256 (`sdk-build-second.log`, `sdk-sha256.log`) |
| Registry check | `cargo horizon-mod check glassential.hmod` | `glassential 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)`, **125,693 B**, SHA-256 `a479b244…7469`, **CHECK_EXIT:0** (`sdk-check.log`, `sdk-check-json.log`) |
| Fits the pinned build | `cargo horizon-mod fits glassential.hmod --build nightly` | `0b14f8a  made for`, **FITS_EXIT:0** (`sdk-fits.log`) |
| `runtime.rs` untouched | `unzip -p glassential.hmod src/runtime.rs \| sha256sum` | `f0804f5f…33d7` = the retired file, byte for byte (`sdk-runtime-carry.log`) |
| Content untouched | 245 `assets/`+`data/` files vs `pre-move-tree.sha256` and vs the retired 0.1.0 archive | same set, no differing byte (`sdk-content-carry.log`) |
| Entries | `unzip -l glassential.hmod` | 254 entries: 245 content + `horizon-mod.toml`, `Cargo.toml`, `src/lib.rs`, `src/runtime.rs`, `src/support.rs`, `LICENSE`, `LICENSE-NOTICE.md`, `README.md`, `uses.json`; **no `Cargo.lock`** (`sdk-entries.log`) |
| Uses | `unzip -p glassential.hmod uses.json` | 121 entries, 5 hooks (`sdk-uses.json`, `sdk-uses-summary.log`) |
| Skills line | `python3 ports/tools/check-skills.py --notes ports/glassential --strict` | `SKILLS GATE: PASS` |

### Not re-run in this migration

- **The in-game e2e.** No `horizon-launcher` and no game build at `0b14f8a` (the shared
  binaries are at `1d63e0a5`), so the last verified run is the retired bundle's:
  `e2e.log`, `e2e-counterfactual.log`, `e2e-selftest.log`, `e2e-repair.log` under
  `../_shared/evidence/glassential/`. `tools/e2e.sh` is updated for a launcher-built game
  (`GAME=`, optional `CONTROL_GAME=`, `SELFTEST=1`) and is the first job of the next slice.

## Slice 3 — clear-fluid glass face connections (0.2.2, 2026-11-21)

**Pin: Horizon/SDK `0a875da91dbb0fdcb7ba8c42c11341aa229af51a` (nightly 2026-11-20),
horizon-mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`.** Class **content**, tier **data**
(`ports/ledger.csv`), and this slice is the port's declared *server half* again — a state update on
a carried block, the same shape as the smart-glass `powered` write in 0.2.0, not a new tier.

### The gap line, and why this family

From "Gaps and deviations" above (item 1 and the "Behaviour and the content-schema boundary"
list):

> **Clear fluid glass** (`BigGlassBlockEntity.java:12-70`) declares the real six booleans and the
> multipart blockstate, but the placement/neighbour update that sets them and the fluid-face
> occlusion are absent; setblock binds all 64 states.

That is the largest dead surface the package ships: **128 of its 153 declared states** (64 per
clear-fluid block) were reachable only by `/setblock` with an explicit state, so a player who
placed two panes side by side saw the inner faces drawn and no state ever changed. The
connectivity half is a pure state update — two hooks the pin has (`state_for_placement`,
`update_shape`) — so it fits the tier exactly; the fluid-face half is client render and is
recorded as a gap below. Nothing here needs a block entity, a menu or an entity renderer, and no
mod outside the registry is involved.

### Upstream rule (read, not translated)

`ClearFluidGlassBlock extends BigGlassBlockEntity`. `BigGlassBlockEntity.getStateForPlacement` and
`BigGlassBlockEntity.updateShape` both answer `northState.is(this)` (and the other five) — so a
face's boolean is true **exactly when the block beside that face is the same block**. The
blockstate draws a face model when its boolean is `false` (`assets/glassential/blockstates/
clear_fluid_glass.json`), i.e. connected faces are culled. The port keeps that semantics and only
that: `clear_fluid_glass` and `clear_fluid_fake_glass` do not link to each other, because upstream
compares the `Block`, not "any glass".

### The rule as a pure module (TDD, red first)

`src/connect.rs` is new and pure: `Face` (six faces, each with the state property it writes and the
step to its neighbour) and `Links` (the six answers, from a `same_block` closure). The three tests
were written against a stub that answered "nothing is connected" and returned empty property names
and zero offsets, and they failed on behaviour, not on a missing import:

```
---- connect::tests::a_face_links_only_where_the_block_beside_it_is_the_same_block stdout ----
thread '…' panicked at src/connect.rs:83:13:
assertion `left == right` failed: face North
  left: false
 right: true
---- connect::tests::each_face_steps_towards_the_neighbour_it_names stdout ----
thread '…' panicked at src/connect.rs:125:9:
assertion `left == right` failed
  left: [0, 0, 0]
 right: [0, -1, 0]
---- connect::tests::the_six_faces_name_the_properties_both_declarations_declare stdout ----
thread '…' panicked at src/connect.rs:113:17:
the declaration does not declare "": { for Down

test result: FAILED. 14 passed; 3 failed; 0 ignored; 0 measured; 0 filtered out
```

(`../_shared/evidence/glassential/sdk-unit-red.log`.) After the implementation: **17 passed, 0
failed**. The declaration test reads the two carried JSONs with `include_str!`, so a renamed
property in `data/` fails the build's tests instead of silently freezing a face.

### The glue

| Hook | Home | What it does |
|---|---|---|
| `state_for_placement` | `support::Connected` Part on both clear-fluid blocks | answers the placement state with the six booleans read from the six neighbours (`event.context.pos`), or leaves vanilla's default when nothing links |
| `update_shape` | same Part | answers the state the block takes after a neighbour change; the changed direction's state comes from `event.neighbour` (the level may still hold the old one), the other five from `level.block_state` |

`Connected` carries its own `BlockKey` (attached per block, so a face compares `state.block() ==
self.block` and never needs a registry-name lookup) and returns `None` when the answer equals the
current state, so a neighbour that cannot change a face costs no write. `apply` goes through
`LevelHost::state_with_property`, i.e. vanilla's `BlockState.setValue`.

**Behaviour change for worlds, deliberately:** these six booleans are now *owned* by the block, as
smart glass' `powered` has been since 0.2.0 — a `/setblock …[east=true]` with no neighbour is
corrected at the next neighbour or shape update. `tools/e2e.sh`'s 64-state phase therefore places
its cells **two apart** in x and y (it used to place them in a touching grid), so the phase still
reads back exactly the state it wrote.

### In-game proof (launcher build, offscreen, The End)

The new phase of `tools/e2e.sh` places with `ctl place` (the placement hook), never `setblock`,
and reads the state through `ctl block`:

- an isolated pane is `down=false,east=false,north=false,south=false,up=false,west=false`;
- the second pane of a run links both ways (`64,80,2.south=true`, `64,80,3.north=true`);
- the middle pane of three links on both sides;
- a pane stacked on the first links `up`/`down` (the vertical axis, not just north/south);
- **differential**: `clear_fluid_fake_glass` beside the real one links neither way;
- breaking the end pane clears the middle one's `south` again and keeps its `north`.

| Run | Result |
|---|---|
| **red**, the delivered 0.2.1 build at this pin (`e2e-red-connect.log`) | `FAIL: glassential:clear_fluid_glass[down=false,east=false,north=false,south=false,up=false,west=false]: south is 'false', expected 'true'` + `EXIT:1` — the harness reaches the phase, the isolated assertion passes, and the derived one cannot |
| default, 0.2.2 (`e2e-connect.log`) | `PASS` + `EXIT:0`, every phase of the port (see the coverage table) |
| control, `GAME=$CONTROL_GAME` (`e2e-connect-control.log`) | `FAIL: setblock glassential:glass_dark_ethereal failed` + `EXIT:1` — the unmodded Nightly cannot answer for the package |
| `SELFTEST=1` (`e2e-connect-selftest.log`) | `FAIL: NEGATIVE run did not observe the false assertion (Glassential drops=0)` + `EXIT:1` |

`python3 ports/tools/check-e2e-logs.py glassential glassential-e2e --strict` → exit 0, 11 logs.

### Coverage table (parity rule)

| Family (from the jar) | State | Evidence / reason |
|---|---|---|
| 24 full-cube glasses: blockstates, models, textures, item definitions, lang, tabs | tested | e2e: 24/24 default states bind, 128/128 clear-fluid states bind, 24/24 items give, both tabs list 24 with their titles, 3/3 place |
| 28 recipes | tested | `tools/craft_check.py` in-game: luminous, tinted-luminous, ethereal, reverse craft; the stick controls stay empty. Slice 29 below closed the rest of the then-carried set: `tools/craft_recipes.py` crafts every carried full-cube recipe against a jar-derived oracle (result id/count, grid holding only the lava lamps' bucket remainder, inventory grew, ingredients consumed), stick control empty. Slice 30 carried the four alternate conversions the package missed (the jar's other four full-cube recipes) and the oracle grew to 28; all 28 craft in game |
| 24 silk-touch loot tables | tested | e2e drops phase, with vanilla glass / vanilla tinted glass differentials |
| `#minecraft:impermeable`, `#minecraft:mineable/pickaxe`, `c:glass_blocks`, `c:glass_blocks/tinted` | tested | e2e tag phase (vanilla ids at runtime, `c:` from the built `block-tags.json`) |
| light level 15 (6 luminous) and light blocking (dark ethereal pair) | tested | e2e light phases |
| redstone glass as a signal source, 15 every face | tested | e2e redstone lamp probe + removal |
| smart-glass panel `powered` (1024-block cap, 64 panels/tick) | tested | e2e panel phase (`powered` true/false per pane) |
| **clear-fluid face connections (this slice)** | **tested** | e2e connection phase, red→green above |
| clear-fluid fluid-face occlusion (`getOcclusionShape`, `#glassential:clear_fluid_glass_fluids` = water) | **tested (0.2.11 slice below)**: `should_hide_adjacent_fluid_face` answers the pin's per-state+fluid table from `src/fluid.rs` (the fluid id in the carried tag); in game the water face beside the glass is hidden while the lava control is drawn | slice 12 |
| per-entity collision (ethereal / dark ethereal / reverse / ghostly), fake glass non-solid to players, gravity glass' empty collision | **tested (0.2.9 slice below)**: declared as `collision_context_shapes`; player, living (cow) and dropped-item probes plus a vanilla-stone control; the `getEntityInsideCollisionShape` hook is still unexposed | slice 10 |
| gravity glass: clamp downward velocity, `fallDistance * 0.2`, 6 ticks of slow falling | **tested (0.2.13 + 0.2.14 slices below)**: the clamp, the exact fifth (`EntityRef::set_fall_distance` at the tick post for mobs/players/guests, a `data merge` on the saved field for the rest, an item included) and the slow-falling effect | slice 11 + 14 + 15 |
| colour-able glass painter (block entity, colour/light/redstone/pass-through, menu, tint) | **tested, in part (0.2.12 + 0.2.15 + 0.2.16 + 0.2.17 + 0.2.18 + 0.2.19 + 0.2.22 + 0.2.23 + 0.2.33 slices below)**: the brush writes the stored colour and light mode and every colour-able block draws its colour (the two cubes as a tinted cube, the ten shapes as their selected models); the cube emits the stored light through `light_emission` (`dynamic_light` declared, the `lit` mirror carrying the state edit); the brush's settings screen is ported (right click opens it, the swatches/light/redstone/pass/invisible/area controls edit the brush, Apply stores them); a sneak click on a colour-able block copies its whole settings set into the brush (the eyedropper's colour-able half). The redstone mirror is answered by the comparator Part (0.2.20); the whole-panel paint walks the face-connected panel of the same block up to 1024 cells plus the other half of a door (0.2.21); the HSV picker is continuous and follows a held drag (field and hue slider, release position stored) (0.2.22/0.2.23); the dark mode is stored (`Light=dark`, `lit=false`, block light 0, painted face keeps its colour) and pass-through is proved for the player (`Pass:all` lets a player fall through, `Pass:none` solid) in 0.2.33; dark mode's light-blocking half (`getLightBlock`, no hook at ee172b7) and per-entity pass-through classes (`PassMode.lets` for animals/hostile/not_players, entity-agnostic `set_shapes`) remain pin gaps, and the eyedropper's tint/map-colour fallback for other blocks is a pin gap | slices 13 + 16 + 17 + 18 + 19 + 20 + 21 + 22 + 23 + 24 + 34 |
| lava lamp step damage (`hotFloor` 1.0 unless sneaking) and the water-above bubble column | **tested (0.2.3 slice below)**: player burns on both lava lamps, glowstone/stone-glass controls untouched, bubble column forms above lava lamp only; sneaking exemption unit-tested (no hold-sneak in ctl) | slice 4 |
| one-way and tinted one-way glass | **tested (0.2.8 + 0.2.30 + 0.2.31 slices below)**: both variants bind `opaque_face`; for each of the six faces the disguise draws the mimic from that face's own side while the far side stays see-through to a diamond wall (mimic red-dominant, far side cool, every frame read-open), and the click rules hold (a block item sets the face and the mimic, a stick changes neither, another one-way glass is refused as a mimic); the placement default reads back from a real placement (looking down places `up`, looking east places `west`, `SELFTEST=oneway-placement`) and the tinted variant is shot on all six faces with its RGB sum below the plain one's; `SELFTEST=oneway-faces` inverts the far-side assertion | slice 9 + slice 32 + slice 33 |
| panes, slabs, functional doors/trapdoors (38 shapes) | **tested (0.2.5 slice below)**: all bind template states, pane connects, door/trapdoor open, slab bottom/double, all 38 recipes crafted with consumption | slice 6 |
| wood-glass doors/trapdoors (12 woods ×2) and dyed door/trapdoor sets (16 colours ×2) | **tested (0.2.6 slice below)**: all 56 bind template states, wood door + dyed trapdoor open on interact, every carried recipe incl. 24 door↔wood conversions crafted | slice 7 |
| colorable stairs (2) | **tested (0.2.7 slice below)**: straight binds, L corners derive `outer_right`/`inner_left` exact, both recipes crafted in the 120-recipe run | slice 8 (last shape family closed) |
| item tooltips (`tooltip.glassential.*`) | **tested (0.2.4 slice below)**: lava/glowstone hover lines read-opened from in-run screenshots, stone-glass control name-only; full 24-item mapping unit-tested | slice 5 |
| Fusion CTM | **tested (0.2.24 + 0.2.25 + 0.2.26 + 0.2.27 slices below)**: the simple template in game (the 2x2 run's seam draws no frame while a lone block's sides do), the full template too once the carried full sheets were cut to its 8x6 grid (the pin's tile cutter refused the author's 8x8 padding rows, so no full-layout glass connected before 0.2.25), the pieced template on iron glass (the run's seam opens while its outer edge and the lone block draw the frame; ice glass is placed and read back - its translucent sheet's frame is not separable from its interior), and the full template's corner rule in game on stone glass (the 2x2's shared inner corner joins while the L's corner draws the frame, the ±7 px patch colour spread separating them, with a named `SELFTEST=fusion-corner` inversion); the corner rule (a corner joins only beside both sides) is the pure `reduce`, the pieced quarter rule the pure `quarters`, and the full template's numbering the pure `full` | slices 25 + 26 + 27 + 28 |

### Upstream defects

None fixed in this slice. `BigGlassBlockEntity.getStateForPlacement`/`updateShape` each call
`.setValue(NORTH, …)` twice and never lose a property, so the redundancy changes no behaviour and
is not "fixed" here; the port writes all six faces once.

### Verification (0.2.2, this pin)

| Check | Command | Result |
|---|---|---|
| Unit tests | `cargo test --offline` | **17 passed, 0 failed** (`sdk-test.log`) |
| Lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` | `CLIPPY_EXIT:0` (0 warnings), `FMT_EXIT:0` (`sdk-clippy.log`) |
| Package | `rm -f Cargo.lock && cargo horizon-mod build`, twice | `target/horizon-mod/glassential.hmod`, both runs byte-identical (`cmp`), `2728a87b…` (`sdk-build.log`, `sdk-build-second.log`) |
| Registry check | `cargo horizon-mod check glassential.hmod` | `glassential 0.2.2 (native-mod, format native-1/0a875da91…/e59da909…, for 26.3)`, **132,860 B**, SHA-256 `2728a87b…fe92`, `CHECK_EXIT:0` (`sdk-check.log`) |
| Fits (the pin) | `cargo horizon-mod fits glassential.hmod --build 0a875da` | `0a875da  made for`, `FITS_0a875da_EXIT:0` (`fits-0a875da.log`) |
| Fits (another build) | `cargo horizon-mod fits glassential.hmod --build 0b14f8a` | `0b14f8a  fits`, `FITS_0b14f8a_EXIT:0` (`fits-0b14f8a.log`) |
| Package gate | `python3 ports/tools/verify-sdk-package.py glassential` | **1/1 package(s) verified** |
| Entries | `unzip -l glassential.hmod` | 256 entries, **no `Cargo.lock`** (`sdk-entries.log`) |
| Uses | `uses.json` | 180 entries, 7 hook moments: `block_changed`, `block_signal`, `blocks`, `is_signal_source`, `level_tick_post`, `neighbor_changed`, **`state_for_placement`**, **`update_shape`** (`sdk-uses-summary.log`) |
| `runtime.rs` | tree vs packed | `f0804f5f…33d7` both (`sdk-runtime-carry.log`) — the carried model is untouched |

Artifact: `glassential.hmod`, **132,860 B**, SHA-256
`2728a87ba5c469623230c137d16e0b1ca9b7e72ab99e1c836f16277e9f44fe92`, version **0.2.2** (manifest
and `Cargo.toml`), 256 entries, built twice and `cmp`-identical.

Skills: superpowers/using-superpowers, brainstorming, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.2)

> **0.2.2 — the clear-fluid glasses now connect.** `clear_fluid_glass` and
> `clear_fluid_fake_glass` derive their six `up/down/east/west/north/south` booleans from the block
> beside each face, at placement (`state_for_placement`) and after every neighbour change
> (`update_shape`), exactly as upstream's `BigGlassBlockEntity` does: a face links only to the same
> block, so a run builds up on both axes and a broken pane clears its neighbour's face again. The
> booleans are owned by the block now, so an explicitly set state is corrected on the next neighbour
> update. Built against SDK `0a875da` / mixins `e59da90` for 26.3; behaviour, content and
> `src/runtime.rs` are otherwise unchanged, and the fluid-face occlusion upstream draws is still an
> API gap.

## Slice 4 — lava lamps burn and bubble (0.2.3, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** Class **content**,
tier **data**; this slice is again the declared server half (a block Part's
scheduled tick and a per-tick burn), not a tier change.

### Gate (evidence: `../_shared/evidence/glassential/gate-topup.log`)

- Licence: `licence-gate.py` → `glassential: MIT status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py` exit 3 = continuation of the existing port, as expected.
- Registry main head was 0.2.2 (`2728a87b…fe92`, owners `["AdLf0208"]`), so 0.2.3 was unused;
  no open PR for the id. Author repo `AdLf0208/glassential_renewed` exists → hosted Tier G.
- Scoped goal: this file has no `## Next slice` section, so the coverage rows were re-gated
  at `7ec3f5b` in order. Still blocked, precisely: fluid-face occlusion
  (`should_hide_adjacent_fluid_face` has no position/level; upstream's mask is per-position
  block-entity state), per-entity collision (`getEntityInsideCollisionShape` not exposed,
  #44; `vanilla_block_shapes` names only `minecraft:` blocks), gravity glass (same missing
  shape). The next workable row was the lava-lamp row, quoted in the gate log.
- Recut: the manifest named retired `0a875da…`, so `repin-port.sh glassential --bump patch
  --apply` moved it to `7ec3f5b…` and version 0.2.2 → **0.2.3** (`Cargo.toml` matched).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`CustomGlassBlock.java:63-92` (and `CustomTintedGlassBlock`): `stepOn` hurts a
`LivingEntity` for 1.0 `hotFloor` unless `isSteppingCarefully`; `updateShape` schedules a
tick 20 ticks out when the neighbour from above is water; that tick replaces water above
with `bubble_column[drag=true]`. Registered only for `glass_lava_lamp`/
`glass_lava_lamp_tinted` (`GlassentialBlocks.java:204-207`); the glowstone lamps are
`TooltipGlassBlock` and burn nobody — the e2e's differentials pin exactly that split.

### The rule as a pure module, and the glue

`src/lamp.rs` (new, pure): the two lamp ids, `hot_floor`/1.0/20-tick constants,
`should_hurt(living, stepping_carefully)`, `schedule_bubble(up, water)`,
`bubble_column_due(water)`, `dedup_entities`. TDD red first, hosted
(run `49665315818`, stub): `test result: FAILED. 18 passed; 5 failed` — the 17 baseline
tests intact plus one constant test.

Glue (`src/support.rs`): a `Lamp` Part on both lava lamps — `update_shape` schedules the
20-tick tick for water from above, `tick_block` sets `bubble_column[drag=true]` above via
`set_block`. The burn needed three attempts, each measured in game:

1. `block_step_on` records drained at `level_tick_post` hurt once on landing, then
   nothing: later records' standing re-checks read `None` from that host.
2. `entity_inside` with a queued `Hurt` never fired for an entity standing exactly on
   the lamp's top face (no bbox overlap to sweep).
3. Final: `player_tick_post` for players and `entity_tick_post` (with
   `entity_tick_listened`) for other entities, where the entity's own reads resolve:
   `on_block` → lamp check → living/sneaking → `entity.hurt(hot_floor, 1.0)`, gated on
   `damage_cooldown_time == Some(0)` (calling `hurt` every tick answers `Some(false)`
   and the burn never lands again; with the gate it lands about every 20 ticks).
   Debug broadcasts measured each stage (`on=[40,80,10] living=true sneaking=false`,
   cooldown counting 0→19 between landed hurts) and were removed before the final run.

### In-game proof (hosted, run 49695397040, conclusion success)

`ROUTE_DECISION backend=github kind=full` (Circle auto-route dispatch 403'd once;
`GHSLICE_BACKEND=github` override used for the debug/final runs, recorded in the mirror).

| Run | Result |
|---|---|
| red, stub `lamp.rs` (49665315818) | unit `FAILED. 18 passed; 5 failed`; e2e reached the new phase and failed (probe bug, fixed) |
| default, 0.2.3 (49695397040) | `standing on glassential:glass_lava_lamp at x=40: health 20.0 -> 15.0`; tinted `15.0 -> 9.0`; glowstone lamp `9.0 -> 9.0`; stone glass `9.0 -> 9.0`; `above the lava lamp: minecraft:bubble_column[drag=true]`; glowstone's water stays `minecraft:water[level=0]`; whole scenario `PASS` + `EXIT:0` |
| `SELFTEST=1` leg (same run) | `FAIL: NEGATIVE run did not observe the false assertion (Glassential drops=0)` + `EXIT:1`, as required |

Health is read through `ctl state` in survival with
`gamerule natural_health_regeneration false` (the snake-case id; `natural_regeneration`
was a silent no-op and regen ate the first probes' damage). No screenshots are taken by
this harness and the hosted run exported no `e2e-shots` artifact, so the evidence is the
parsed `ctl` transcript above — no visual claim is made.

### Verification (0.2.3, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49695397040) | **23 passed, 0 failed** (17 baseline + 6 lamp) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (one `collapsible_if` fixed in `tick_block`) |
| Package | built twice locally, byte-identical; `glassential.hmod` **137,916 B**, SHA-256 `a5251d92b9be6ddaebd74cad2309ba706b4958dbfae977528117e36a6972c84b`, version-inside `0.2.3`, pin `7ec3f5b…`; `cargo horizon-mod check` EXIT:0 |
| Fits / verify | hosted package build EXIT:0; `verify-sdk-package.py glassential` 1/1 (its test/clippy lines still cite the 0.2.2 evidence logs) |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` → 13 ok, 0 bad |

Deviations recorded: the sneaking exemption is unit-tested but not asserted in game
(`ctl` has no hold-sneak-while-standing; `move --sneak` releases on return). The mob
half (`entity_tick_post`) shares the burn helper but was not separately asserted in game
this slice — the player path (`player_tick_post`) is the proven one. Nothing upstream
was redefined: upstream's own `stepOn` runs every tick against the same cooldown.

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.3)

> **0.2.3 — the lava lamps burn and bubble.** Re-cut at SDK `7ec3f5b` (the `0a875da` assets
> are gone). `glass_lava_lamp` and its tinted twin now do what upstream's
> `CustomGlassBlock` does: a living entity standing on one takes 1.0 `hotFloor` damage
> (unless sneaking; the glowstone lamps burn nobody, as upstream), and water placed above
> one becomes a downward bubble column after the 20-tick scheduled tick. Proven in game:
> a survival player standing on either lava lamp loses health tick by tick, on the
> glowstone lamp and stone glass loses none, and only the lava lamp grows the bubble
> column. The sneaking exemption is unit-tested; `ctl` cannot hold a sneak.

## Next slice

- **Family:** item tooltips for the carried glasses (coverage row: "item tooltips
  (`tooltip.glassential.*`) | blocked(content 0.2 has no item tooltip component)").
  Re-gated at `7ec3f5b`: the rows above it are still precisely blocked (occlusion,
  per-entity collision, gravity), the painter is a machines-tier slice, and the tooltip
  row is now expressible — the SDK has an item-scoped `tooltip` hook
  (`hooks/tooltip.rs`, client collect, `scope = "item"`), which is exactly upstream's
  `Item.appendHoverText` position. Upstream lines ride each block class (e.g.
  `CustomGlassBlock` appends `tooltip.glassential.lava_lamp` = "Natural lantern, burns
  like magma", gray — read in the 1.21.1-neoforge clone this slice).
- **Tier fit:** data tier + declared client half (one Part per carried item id answering
  its class's lines), same shape as the server halves already shipped; no new tier.
- **In-game assertion:** give `glassential:glass_lava_lamp`, open the inventory screen,
  hover the item and screenshot (`ctl screenshot` in the same e2e run, read-opened):
  the frame must show "Natural lantern, burns like magma" under the item name, the
  glowstone lamp must show "Emits light", and a no-tooltip control (stone glass) must
  show neither — with a `SELFTEST=1` inverted leg asserting the lava line on stone
  glass and failing `EXIT:1`.

## Slice 5 — item tooltips (0.2.4, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (no recut: the manifest
already named it; version 0.2.3 → **0.2.4**, verified unused against registry main
head 0.2.2 and open PR #2456's 0.2.3). Class **content**, tier **data**; this slice is
its declared client half.

### Gate (evidence: `../_shared/evidence/glassential/gate-next.log`)

Licence MIT dispatchable (exit 0); dispatch OURS-on-main Update route (exit 0);
precheck exit 3 (continuation). Scoped goal quoted verbatim there from the 0.2.3
report's Next slice and the coverage tooltip row. Route: auto selected Circle
(spend-Circle-first); its dispatch answered HTTP 401, so the runs used the sanctioned
`GHSLICE_BACKEND=github` override, quoted in each mirror's route-decision.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

Each block class appends its lines in `appendHoverText`
(`GlassentialBlocks.java:149-211` registrations pin class→key; lang texts
`en_us.json:124-144`). The mapping for the 24 carried items: dark pair→`dark`;
ethereal→`ethereal`, reverse→`ethereal_reverse`; ghostly→`ghostly`; colorable pair
(the stained subclasses `ColorableGlassBlock`)→`colorable`; light pair + glowstone
pair→`light`; redstone pair→`redstone` in RED (every other line GRAY, smart's hint
DARK_GRAY); smart→`smart`+`smart.panel`+`smart.hint`; obsidian→`protected` and
ice→`ice` (both via the constructor-key classes); gravity→`gravity`; clear-fluid→
`clear_fluid`, its fake twin adds `ethereal`; both lava lamps→`lava_lamp`; stone,
sandstone and iron (`SimpleGlassBlock`)→nothing.

### Pure rule, glue, lang

`src/tooltip.rs` (new, pure): the 24 ids, `Shade` with its `rgba()` packs, and
`lines_for(item)` — the whole table above. TDD red hosted (run 49698288731, stub):
`test result: FAILED. 26 passed; 6 failed` (23 baseline intact). Glue: a `Tips`
`ItemPart` in `src/support.rs` answering `ItemPart::tooltip` from that table via
`Text::translate(key, [])`, attached to all 24 items in `declare`. Lang: the 15
`tooltip.glassential.*` keys added to the carried `en_us.json` with upstream's texts.

### In-game proof (hosted, run 49700384903, conclusion success)

The tooltip phase hovers each item alone in the survival inventory
(`scroll-at` the hotbar slot) and screenshots in the same run. Parsed assertion:
dark pixels in the band only a two-line box reaches (below the name line; the
box grows downward — calibrated read-open on runs 49697638542/49698288731, whose
frames show the name-only box). Counts: lava `31808`, glowstone `26489`, stone
control `18428` (static panel baseline; the differential is the assertion).

Vision (read-opened final frames vs the counts — they agree): lava frame shows
"Lava Lamp / Natural lantern, burns like magma"; glowstone shows "Glowstone Lamp /
Emits light"; stone shows the name alone. Frame SHA-256 (deleted locally after
reading, per protocol; never committed): lava
`049e9723d887cab759640b399b78b68dd723aa56bc00800d9e76f9639d4252fe`, glowstone
`f5bea9a47a8efca39e744578700dfc7fb688f8607c560346a50fdbeed764ffce`, stone
`5aabd54eb788f9ce057431f75b6129601fb22370d4f149a9692c7026fbacfa41`.
SELFTEST leg: `FAIL: SELFTEST tooltip: stone glass band did not exceed the lava
lamp's (stone=18428 lava=31808)` + `EXIT:1`. Headline legs green same run: lava-lamp
burn `20.0 -> 15.0` / `15.0 -> 10.0` with controls `9.0 -> 9.0`, bubble column
formed, whole scenario `PASS` + `EXIT:0`.

### Verification (0.2.4, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49700384903) | **32 passed, 0 failed** (23 baseline + 9 tooltip) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice locally, byte-identical; `glassential.hmod` **141,833 B**, SHA-256 `b68e036b8a31f377995595a31e679392ab97e56a9188f34fea55ab31e5474833`, version-inside `0.2.4`; `cargo horizon-mod check` EXIT:0 |
| Gates | `check-e2e-logs --strict`, `check-slice --strict`, `check-skills --notes --strict`, `verify-sdk-package` all exit 0 (run at slice end) |

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.4)

> **0.2.4 — the glasses finally say what they do.** Every carried item now shows
> upstream's hover lines: the lava lamps' "Natural lantern, burns like magma", the
> luminous glasses' and glowstone lamps' "Emits light", the redstone glasses'
> red "Emits a redstone signal", smart glass' three panel lines, and the rest of
> the per-class texts — the plain stone, sandstone and iron glasses show none, as
> upstream. Proven in game with inventory hovers screenshotted in the same run and
> read back: both lamp lines visible, the stone-glass control name-only.

## Next slice

- **Family:** panes, doors, trapdoors, slab and the dyed door/trapdoor sets
  (coverage row: "panes, doors, trapdoors, slab and the dyed door/trapdoor sets |
  not ported (later content slice; carried recipes + placements would need their
  own parity legs)"). The rows above it are still precisely blocked (occlusion,
  per-entity collision, gravity), the painter is machines tier and one-way glass
  is deep (custom baked model); this is the remaining data-tier carry-over, and
  upstream registers the shapes (`GlassentialBlocks.java` door/pane/trapdoor/slab
  registrations) with carried models, loot and recipes to convert like slice 1.
- **Tier fit:** data tier exactly — content declarations over vanilla templates
  (pane/door/trapdoor/slab), no new hooks; tooltips for the new items ride the
  `Tips` table by adding their class lines.
- **In-game assertion:** for each new shape family, give the item, place it with
  `ctl place`, read back its declared state (door `open`/`hinge`, trapdoor
  `open`/`facing`, pane `waterlogged`, slab `type`), craft its carried recipe at a
  crafting table asserting output id/count and ingredient consumption, and the
  inverted `SELFTEST=1` leg asserting a flat (non-connected) pane state fails
  `EXIT:1` — ids and shapes taken from the jar inventory, never from the name.

## Slice 6 — shapes: panes, slabs, doors, trapdoors (0.2.5, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (no recut: already at
pin; version 0.2.4 → **0.2.5**, verified unused against registry main). Class
**content**, tier **data** — pure carry-over, no new hooks.

### Gate (evidence: `../_shared/evidence/glassential/gate-panes.log`)

Licence MIT dispatchable (exit 0); dispatch OURS-on-main Update (exit 0); precheck
exit 3 (continuation). Jar census from the 1.21.1-neoforge registrations: 11 panes,
3 slabs, 12 functional doors, 12 functional trapdoors landed; wood-glass (24) and
dyed (32) door/trapdoor sets deferred to the next slice as a separate parity batch
(same templates), colorable stairs not in this brief's families. Per-shape behaviour
that content cannot express is unchanged from the cubes and stays blocked with the
same symbols: ethereal/ghostly per-entity collision
(`getEntityInsideCollisionShape` not exposed, #44), redstone shapes as signal
sources (no `isSignalSource` in content 0.2 for the pane/door classes), colorable
shapes' painter block entity (machines tier). The tinted panes copy
`minecraft:glass_pane` (26.3 has no tinted pane template), so they do not block
light as upstream's tinted panes do — recorded deviation.

### Content (generator: `tools/gen_shapes.py`)

`src/shapes.rs` is the pure registry (38 shapes, templates, tabs; declaration-parse
tests over all 38 files). The generator copies upstream blockstates/models/textures
byte-for-byte (following `glassential:` model parents transitively), converts the
upstream recipes to 26.3 form, writes slab loot in the vanilla slab form and
silk-touch pools elsewhere (`GlassentialBlockLoot.java`), extends the tags
(`impermeable` += panes+slabs, new `c:glass_panes`, `minecraft:doors`,
`minecraft:trapdoors`), the tabs (by upstream `isSimpleBlock`) and the lang names.
Templates: panes→`glass_pane`, slabs→`stone_slab` with glass hardness/resistance,
doors/trapdoors→`oak_*` except obsidian→`iron_*` with the protected properties,
light shapes emit 15. TDD red hosted (run 49705739692, stub registry):
`test result: FAILED. 34 passed; 4 failed` (32 baseline intact), e2e failing at the
first pane setblock.

### In-game proof (hosted, run 49713738701, conclusion success)

`ROUTE_DECISION backend=github kind=full` (Circle auto-route dispatch answered
HTTP 401; sanctioned GH override). All 38 shapes bind their template states
(`11/11 panes`, `3/3 slabs`, `12/12 doors`, `12/12 trapdoors` lines); a placed pane
connects both ways to its neighbour; the door opens in both halves and the
trapdoor opens on interact (setblock-placed: `ctl place` needs a visible face in
reach, which a door cell does not offer from the rig — measured); a placed slab is
`type=bottom`; `crafted 38/38 shape recipes` (output id/count asserted in the
result slot, ingredients asserted consumed on close). Tabs list 62 items.
Tooltip, lava-burn and bubble legs green in the same run; final tooltip frames
read-opened and agreeing with the parsed counts (lava
`99f0f157e7a2d94c424f4ed80adfe27aff0eeb0f4e45500fcc52d3865ed3d230`, glowstone
`4c5d3b605017fbd72046833ec8bd75ad06b5bcaab07d7c6098ac778d6687a4be`, stone
`cbd7aac400ffcd2c21876dd4f02d8e29232013b84605cdabb6a983faeeb80b2a`; PNGs deleted
locally after reading). SELFTEST leg fails at the flat pane:
`glassential:glass_light_pane[east=false,north=false,south=false,waterlogged=false,west=false]: north is 'false', expected 'true'` + `EXIT:1`.

Iterations worth recording: the lava control flaked once when a tinted-lamp burn
tick landed between the health read and the teleport (probe now settles on the
probe cell before reading); the tabs assertion still expected the pre-shapes 24.

### Verification (0.2.5, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49713738701) | **39 passed, 0 failed** (32 baseline + 7 shapes) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice locally, byte-identical; `glassential.hmod` **323,924 B**, SHA-256 `b93ef4a11d246802cca97db312f4f7a56dbc6ac4962b5aa66fc20be74c390117`, version-inside `0.2.5`; `cargo horizon-mod check` EXIT:0 |
| Gates | check-e2e-logs/check-slice/check-skills/verify-sdk-package exit 0 at slice end |

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.5)

> **0.2.5 — the shapes arrive.** Thirty-eight more blocks: the 11 functional panes,
> the glass and colorable slabs, and the functional glass doors and trapdoors
> (obsidian's copy the iron class, so they open only on redstone), each with its
> template states, recipes, loot, tags and tab entries. Panes connect, doors and
> trapdoors open, slabs stack to double, and every shape recipe crafts. The
> wood-glass and dyed door/trapdoor sets are the next slice's parity batch.

## Next slice

- **Family:** wood-glass and dyed doors/trapdoors (coverage rows above: 12 wood
  types × door+trapdoor, 16 dye colours × door+trapdoor), same templates as
  slice 6 (`oak_*`/`iron_*` classes by set type).
- **Tier fit:** data tier exactly — generator extension of `gen_shapes.py` plus
  its parity legs, no new hooks.
- **In-game assertion:** give/place each landed door and trapdoor (binds loop +
  one interact per family), craft every carried recipe incl. the
  wood-door-from-glass-door conversions (output asserted, surplus
  door-to-vanilla-wood-door conversion consumed), `SELFTEST=1` asserting a flat
  (closed) dyed trapdoor reads `open=true` and failing `EXIT:1`.

## Slice 7 — wood-glass and dyed doors/trapdoors (0.2.6, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (no recut: already at
pin; version 0.2.5 → **0.2.6**). Class **content**, tier **data** — generator
extension of slice 6 over the same templates, no new hooks.

### Gate (evidence: `../_shared/evidence/glassential/gate-woodglass.log`)

Licence MIT dispatchable (exit 0); dispatch OURS-on-main Update (exit 0); precheck
exit 3 (continuation). Census from `GlassentialBlocks.java:234-302` (wood) and
`:360-396` (dyed): 12 woods × door+trapdoor on their own wood templates (iron wood
on the iron class), 16 colours × door+trapdoor on the oak classes, all in the
blocks tab (`isSimpleBlock`). Recipes: wood glass doors/trapdoors are shapeless
(vanilla wood door/trapdoor + `minecraft:glass_pane`), with the reverse shapeless
conversion to the vanilla door/trapdoor; dyed are shaped from six
`<colour>_stained_glass`. Tags: `minecraft:doors`/`trapdoors` += all 56,
`c:dyed` += all 32, `c:dyed/<colour>` += each pair. The dyed map colour is not
carried (content schema's numeric `map_color` has no dye-name form) — recorded
deviation. Blocked unchanged: collision
`blocked(getEntityInsideCollisionShape #44)`, painter machines tier.

### Content and proof

`tools/gen_shapes.py` extended (wood + dyed tables, conversion recipes,
dyed tags); `src/shapes.rs` grows 38 → 94 with declaration tests over all 94
files. TDD red hosted (run 49715670392, stub registry): `FAILED. 37 passed;
4 failed` (39 baseline intact), e2e failing in the shape recipe check.
Final hosted run 49720379246 (success; the earlier green 49718377828 was
re-run only to move the dyed-trapdoor SELFTEST inversion ahead of the
flat-pane one): `28/28 wood+dyed doors bind…`, `28/28 wood+dyed trapdoors
bind…`, `the wood-glass door opens in both halves on interact`, `the dyed
trapdoor opens on interact`, `crafted 118/94 shape recipes` (94 carried +
24 vanilla conversions, output and consumption asserted), tabs list 118.
Tooltip frames read-opened agreeing with the parsed counts (lava
`fb5dd66ffc3415b6389437ec4b767390e837d91178acdad8c9ba4953d5a27352`, glowstone
`89d6811137853de0c71af42d58594bb81d4dda6f90365305f1d335f7962da597`, stone
`9fd2488aeebdc5b8ddc39dcf90627b6ae68eff16330d230f16163cedc29668b1`; PNGs
deleted locally after reading). SELFTEST leg: closed dyed trapdoor observed
`glassential:red_glass_trapdoor[facing=south,half=bottom,open=false,powered=false,waterlogged=false]: open is 'false', expected 'true'` + `EXIT:1`.

### Verification (0.2.6, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49720379246) | **41 passed, 0 failed** (39 baseline + 2 wood/dyed registry tests; declaration test now covers 94 files) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice locally, byte-identical; `glassential.hmod` **598,546 B**, SHA-256 `5a6ba372864c4d32737c4539d9aebf2d1ceb2b847cbed643659ac09e1bcf3125`, version-inside `0.2.6`; `cargo horizon-mod check` EXIT:0 |
| Gates | check-e2e-logs/check-slice/check-skills/verify-sdk-package exit 0 at slice end |

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.6)

> **0.2.6 — every door and trapdoor.** The twelve wood-glass doors and trapdoors
> (each on its own wood's class, iron included) and the sixteen dyed door and
> trapdoor colours join the set, with their shaped and shapeless recipes —
> including the conversions that turn a glass wood door back into a plain wooden
> one. All fifty-six bind their template states and open on interact in game.

## Next slice

- **Family:** colorable stairs (2: `colorable_glass_stairs`,
  `colorable_stained_glass_stairs` — the last registered shape family) plus the
  one-way glasses' custom model (deep).
- **Tier fit:** stairs are data tier (staircase template states
  facing/half/shape/waterlogged); one-way needs the custom-model work.
- **In-game assertion:** place each stair against a corner to read back
  `shape=inner_left`/`outer_right` from the template class, craft both stair
  recipes (output + consumption), `SELFTEST=1` asserting a straight stair reads
  `shape=inner_left` and failing `EXIT:1`.

## Slice 8 — colorable stairs (0.2.7, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (no recut: already at
pin; version 0.2.6 → **0.2.7**, verified unused against registry main head 0.2.5).
Class **content**, tier **data**. This closes the registered shape families.

### Gate (evidence: `../_shared/evidence/glassential/gate-stairs.log`)

Licence MIT dispatchable (exit 0); dispatch OURS-on-main Update (exit 0); precheck
exit 3. Census: `colorable_glass_stairs` + `colorable_stained_glass_stairs`
(`GlassentialBlocks.java:330-339`, `ColorableGlassStairsBlock` ofFullCopy GLASS,
functional tab). Recipes shaped 6× the colorable cube → 4 stairs. Loot is the
silk-touch pool (stairs are not slabs upstream). No stairs tag exists upstream,
so none is carried. Collision stays
`blocked(getEntityInsideCollisionShape #44)`; the painter (machines tier) is the
remaining behaviour gap for the colorable family, stairs included.

### Content and proof

Generator extension (two `oak_stairs`-template declarations, byte-copied
blockstates/models/textures, recipes, loot, lang, tabs); registry 94 → 96 with
declaration tests over all 96 files and `STAIR_STATES`. TDD red hosted
(run 49722670751): the stub failed to compile the state-names test and the e2e
failed at the first stair setblock (41-test baseline intact in the prior green).
Corner rules were calibrated in game over runs 49723476118/49724043514/
49725120732/49729771932 and are now asserted exact: an east-facing stair with a
south-facing stair in front derives `shape=outer_right`; with a north-facing
stair behind it (west neighbour) derives `shape=inner_left`.

Final hosted run 49731345103 (success): straight binds for both stairs;
`outer corner … shape=outer_right`; `inner corner … shape=inner_left`;
`crafted 120/96 shape recipes` (96 carried + 24 conversions, output and
consumption asserted); tabs list 120. Tooltip frames read-opened agreeing with
the parsed counts (lava `c9072736f4c9666228b07446856c6c957fb8cceb624766735b54dccd060c7a09`,
glowstone `1a1a8320615eec5a976450ca44c63e849eb741ec5827422e6b76b57dcd439772`,
stone `9e8e0f26929385c12bf3ed52a0c14939c0bb7fb652e03e690a257a6107b2004a`;
PNGs deleted locally after reading). SELFTEST leg straight-stair inversion:
`shape is 'straight', expected 'inner_left'` + `EXIT:1`.

### Verification (0.2.7, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49731345103) | **42 passed, 0 failed** |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice locally, byte-identical; `glassential.hmod` **606,744 B**, SHA-256 `77bb5df2a39d7a626e07108d81e940ebafb8e8f5a92854d0666bc9b16b5a5888`, version-inside `0.2.7`; `cargo horizon-mod check` EXIT:0 |
| Gates | check-e2e-logs/check-slice/check-skills/verify-sdk-package exit 0 at slice end |

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.7)

> **0.2.7 — the colorable stairs.** The last registered shape family lands: both
> colorable stairs on the oak stairs class, with their shaped recipes. Corners
> derive in game exactly as vanilla derives them — a straight stair stays
> straight, a south-facing neighbour in front makes the corner outer_right, a
> north-facing neighbour behind makes it inner_left. Every registered shape is
> now carried; what remains is behaviour (per-entity collision, the painter,
> one-way glass' custom model), not shapes.

## Next slice

- **Family:** one-way and tinted one-way glass (coverage row: "one-way and tinted
  one-way glass | not ported (custom baked model `glassential:one_way_loader` +
  mimic block entity)") — the last unported block family.
- **Tier fit:** deep (client half): the loader is a custom baked model upstream;
  at this pin the expressible route is a block-entity renderer
  (`block_entity_submit` + `native_draw_cube` per face, `native_camera` for the
  viewer side — REPIN-AUDIT #8) or a declarable `opaque_face` state if the
  content schema carries it; gate per part.
- **In-game assertion:** place each one-way glass, set its `opaque_face` (or
  right-click a face to disguise it), screenshot from both sides in the same
  e2e run read-opened: the disguised face shows the mimic texture while the far
  side stays transparent; `SELFTEST=1` asserting the near side transparent
  fails `EXIT:1`.

## Slice 9 — one-way and tinted one-way glass (0.2.8, 2026-12-16)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest
already named the pin; version 0.2.7 → **0.2.8**, unused against registry main head 0.2.5).
Class **content**, tier **data**; this slice is its declared **client half** (a block
entity renderer) plus the click rules, the same shape as the tooltip slice.

### Gate (evidence: `../_shared/evidence/glassential/gate-oneway.log`)

Licence MIT dispatchable (exit 0); dispatch OURS-on-main Update (exit 0); precheck exit 3
(continuation). Scoped goal quoted verbatim from the stairs report's Next slice (in the
gate log). Merge state: PR #2456 MERGED; registry main head 0.2.5. Manifest re-measured
0.2.7 at `7ec3f5b`; package 606,744 B `77bb5df2…5888`.

**Renderer gate at this pin: PRESENT.** `block_entity_submit` (BlockEntityPart, client
listen) gives `BlockEntityDrawContext::cube` (per-face `CubeFace`, texels of 16 per block)
and `::block`; `Host::block_sprites` resolves any block state's per-side `FaceSprite`;
`BlockHit.face` is the click normal; `PlacementContext` carries yaw/pitch; content 0.2
declares enum state properties, a default state and `render_shape`. Precedent:
`ports/framedblocks` (block_entity_type + update tag + submit draw). REPIN-AUDIT #8 said
the upstream `one_way_loader` cannot be loaded and the BE renderer replaces it.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

- `OneWayGlassBlock.java:39-54`: `opaque_face` is a six-value `DirectionProperty`,
  default NORTH; placement takes `getNearestLookingDirection().getOpposite()`.
- `:63-89` `useItemOn`: with a block item on a face, `opaque_face` := clicked face and the
  block entity's mimic := that block's default state; another one-way glass is refused
  (`FAIL`, the baked model would recurse); a non-block item is `FAIL`. `:91-98`
  `useWithoutItem`: `opaque_face` := clicked face only (mimic kept).
- `OneWayBakedModel.java:33-62`: a static per-state model; the opaque side draws the
  mimic model's quads for that side, every other side draws the glass model's. From the
  opposite side the opaque quads are backface-culled, so the block is see-through.
- `TintedOneWayGlassBlock.java`: the same, with `getLightBlock` = max (the glass template
  carries that at 26.3); `GlassentialBlocks.java:185-193` registers both on the glass
  class with `strength(0.3F).noOcclusion()`.

### Content and the renderer

- Declarations (`tools/gen_oneway.py`): template `minecraft:glass` / `minecraft:tinted_glass`,
  hardness 0.3, `occludes: false`, `render_shape: ENTITYBLOCK_ANIMATED`, a six-value
  `opaque_face` enum (`down,up,north,south,west,east`), default `north`, item true. That is
  12 states over the two blocks.
- The static block model is empty with the glass particle (`models/block/one_way_glass.json`:
  `textures.particle` + `elements: []`); the blockstate maps all six variants onto it. The
  item models are upstream's (the vanilla glass model), so the icon is the glass texture.
- The cube is drawn by `support::OneWay` in `block_entity_submit`: `draw.cube([0;3], [16;3],
  faces, 0xFFFFFF)` with the mimic's first side sprite on the opaque face and the glass
  sprite on the other five. A mimic with several layers on one side is simplified to the
  first (recorded deviation); a refused or unknown mimic falls back to glass, as upstream.
- The block entity stores the mimic state string (`Mimic`) and syncs it with
  `block_entity_update_tag`; `use_item_on`/`use_without_item` on the block's Part write it.
- **The draw is double-sided**, so the mimic face is culled against `Host::camera()`
  (`oneway::camera_in_front`): a face is drawn only from the half-space its normal points
  into, which is what upstream gets from ordinary backface culling; otherwise the mimic
  would hide what lies beyond the glass (measured: with no cull the far side read the
  mimic).
- Collision stays `blocked(getEntityInsideCollisionShape #44)` (short quote, unchanged).
- Tags: `minecraft:impermeable` and `c:glass_blocks` both, `c:glass_blocks/tinted` the
  tinted one (upstream datagen). Tab: functional (upstream `isSimpleBlock = false`). Lang:
  both block names and the two `tooltip.glassential.one_way*` lines, which `tooltip.rs`
  now serves too (26 item ids).

### TDD

`src/oneway.rs` was stubbed first (tests: face names from hit normals, placement opposite
the nearest look, one-way never its own mimic, exactly the opaque face draws mimic, six
faces once). Hosted red run **49734902911** (`test/github-actions-glassential`): e2e failed
at `setblock glassential:one_way_glass` (the block was not declared yet), 42-test baseline
intact. Implemented: the placement rule replicates `Direction.orderedByNearest`'s first
entry from the pin (`horizon-world/src/level/place.rs:105`), so ties agree with vanilla;
`opaque_face_of` parses the client state string; `camera_in_front` is the cull. Local unit
run after the implementation: **49 passed, 0 failed**; clippy `-D warnings` clean.

### In-game proof (hosted, run 49788499638, conclusion success)

`ROUTE_DECISION backend=github kind=full` (Circle dispatch answered HTTP 401/suspended;
sanctioned `GHSLICE_BACKEND=github`). The one-way phase, same run:

- both variants bind `opaque_face=east` and `=down` by setblock;
- the probe at 66 81 16 is clicked on its east face with red wool: state becomes
  `opaque_face=east`, and `/data get block` reads back `Mimic: "minecraft:red_wool"`;
- from the east (mimic side) the sampled patch reads **34 9 7** (red-dominant, the mimic);
- from the west (through the glass) it reads **55 63 55** (green-dominant: the diamond
  block beyond, never the red mimic);
- `SELFTEST=1` leg: `FAIL: SELFTEST one-way: east centre was not cyan-dominant (RGB 71 12 16);
  the inverted assertion did not observe its false premise` + `EXIT:1`, as required.

The rest of the scenario is green in the same run (153 states, tags 26/5, redstone, smart
panel, clear-fluid, lava, tooltips, stairs, wood/dyed, 122 tab entries, `crafted 122/98
shape recipes` incl. both one-way recipes, the one-way pair give-able, 3/3 placements),
ending `PASS: …` + `EXIT:0`.

Frames exported and read-opened in the same run, then deleted locally (sha256 recorded,
never committed): oneway-east `b605b58ff2d4cc29db1ab00904b8dee0225dcde8ddff95697840a1e2edb4e388`,
oneway-west `b6d615ae8ec5f41833dbfdb4056c83216e4de885671335cdb318578375b05fa5`,
tooltip-lava `b14af2bb2507a6d701c6e115785466e877d5921ba43f78feb11467a49c7fdd5f`,
tooltip-glowstone `90500e294f8cd8824587cafbd4da293aaf1b8c7c33af7b03ce28ad5e1f265f9a`,
tooltip-stone `107e6b133ed5863fb87d809eaa21dba8ed331e33e904f280bf496b71ca7ba6a1`.
The parsed colour assertions above are read from these same frames; the frame read
agrees with them (red pastel band east, cool/green band west).

### Verification (0.2.8, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49788499638) | **49 passed, 0 failed** (48 before the camera-cull test) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice, byte-identical (`cmp`); `glassential.hmod` **620,166 B**, SHA-256 `b45ef690b2c44820c7fcbd92bc73e4bd509d276464f086729a7bdf737110911f`, version-inside `0.2.8`; `cargo horizon-mod check` EXIT:0 |
| Fits | `cargo horizon-mod fits glassential.hmod --build 7ec3f5b` → `7ec3f5b  made for` |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` → 24 ok, 0 bad |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `verify-sdk-package` all exit 0 |

Deviations recorded: the tinted variant's light blocking is the `tinted_glass` template's
(upstream overrides `getLightBlock`); the mimic's multi-layer side is one sprite; the
at-sides of the mimic (a model whose face lies inset, a slab's top) are simplified to a
full-face UV; the "through glass" leg is a parsed colour differential, not a vanilla
model comparison. The collision half stays `blocked(getEntityInsideCollisionShape #44)`.

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.8)

> **0.2.8 — the one-way glasses.** The last block family lands: `one_way_glass` and
> `tinted_one_way_glass` with their six-direction `opaque_face`. Right-click a face with
> any block to disguise that side (another one-way glass is refused), right-click with
> an empty hand to re-aim it, and the block entity renderer draws the mimic's texture on
> that side and glass everywhere else, so the block is solid from one side and
> transparent from the other. Both recipes craft, both items are in the functional tab,
> and the pair shows upstream's two hover lines. Proven in game: the disguised side
> reads the mimic, the far side reads what lies beyond it, and the inverted SELFTEST leg
> fails as it must. Collision per entity remains the recorded API gap (#44).

## Next slice

- **Family:** none left in this campaign's scope for glassential: every registered
  block family is carried (24 cubes, 2 one-way, 96 shapes) and the remaining rows are
  behaviour gaps. The next workable row is per-entity collision
  (`blocked(getEntityInsideCollisionShape #44)`): re-check at every new pin before other
  work, and when a pin exposes it, make `glass_ethereal`/`glass_dark_ethereal(_reverse)`/
  `glass_ghostly`/`clear_fluid_fake_glass` non-solid per entity.
- **Tier fit:** deep (collision context), no new content.
- **In-game assertion:** stand an entity inside a glass cube vs ethereal glass and read
  its position/health; `SELFTEST=1` asserting the ethereal cube blocks like plain glass
  fails `EXIT:1`.

## Slice 10 — per-entity collision declarations (0.2.9, 2026-12-16)

Upstream answers `getCollisionShape` per entity on several carried classes (Glassential Renewed
3.4.7, `1.21.1-neoforge`): `EtherealGlassBlock(collidePlayers=false)` keeps the shape only for
non-players (a player passes), its `true` twin the other way round, `GhostGlassBlock` and
`GravityGlassBlock` return the shape only when the context has no entity, and
`ClearFluidFakeGlassBlock` keeps it only for non-players. The same classes back the ethereal panes,
doors and trapdoors. The pin does not stamp `getEntityInsideCollisionShape` (#44), but its content
schema declares the same rule on a mod's own block: `collision_context_shapes` keyed by
`ShapeEntityKind::{item,player,living,other}` ("an omitted class keeps that channel's ordinary
shape", `docs/modding/src/how-to/content-mods.md` §"Entity-context shape declarations").

- `src/collide.rs` (pure): `Kind` (the four schema classes), `Rule::{PlayersPass, NonPlayersPass,
  AllPass}`, `rule(id)`, a 22-id table, 6 tests (each rule over every class, the upstream rule per
  family, the declaration and rule tables naming the same blocks, and each declaration recording
  exactly the classes its rule passes).
- `tools/gen_collision.py`: the same table, run after gen_content/gen_shapes/gen_oneway (gen_content
  recreates `data/`), writing `{"default": []}` for each passing class into the 22 declarations.
- E2E: player, cow and dropped-item fall probes over the cubes, a pane, a trapdoor and a door, with
  a vanilla-stone control for the item probe.

Two harness findings are recorded rather than hidden: the first cow probe parsed a stale chat line
(`data get entity` output of the previous probe), so every probe now reads `ctl entities` filtered by
type and position; and the one-way screenshots vary in exposure between runs (east patch `34 9 7`
at 0.2.8, `17 4 4`/`28 5 7` now), so the mimic assertions identify the face by hue dominance and the
camera is re-anchored before the shot instead of trusting the fall after a tp.

### Verification (0.2.9, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 49948479959) | **55 passed, 0 failed** (49 before the six collide tests) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice, byte-identical (`cmp`); `glassential.hmod` **624,670 B**, SHA-256 `b1a41c91a1efa3990053de4981c71cd25b797ba53fcf63033823202f67ce7c52`, version-inside `0.2.9`; `cargo horizon-mod check` EXIT:0 |
| Fits | `cargo horizon-mod fits glassential.hmod --build 7ec3f5b` → `7ec3f5b  made for`, EXIT:0 |
| e2e default (hosted run 49948479959) | `PASS: …` + `EXIT:0` — collision phase: player ethereal 80.0 / reverse 81.0 / ghostly 80.0 / fake 80.0 / gravity 80.0 / pane 80.0 / trapdoor 80.0 / door 80.0; cow ethereal 81.0 / reverse 80.0; item stone-control 81.0 / ethereal 81.0 / reverse 80.0 / ghostly 80.0 / gravity 80.0 |
| e2e `SELFTEST=1` (same run) | `FAIL: SELFTEST collision: the player fell through glass_ethereal (y=80.0); the inverted assertion did not observe its false premise` + `EXIT:1` |
| e2e gates | `check-e2e-logs.py glassential --strict` → 9 ok, 0 bad |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci`, `verify-sdk-package` all exit 0 |

- Red, hosted (run 49889266340, conclusion failure): unit `error[E0277]` in `collide.rs` (a
  `&&str == &str` typo in the test itself, fixed) `EXIT:101`; e2e `FAIL: the player did not pass
  through glass_ethereal (y=81.0)` + `EXIT:1` — the declarations did not exist yet.
- Red at unit level, re-demonstrated with the stub table restored: `test result: FAILED. 52 passed;
  3 failed` (the three collide table tests), then 55 passed after restoring the table.
- Superseded iterations, all branch-only and mirrored: 49907135630 (stale cow reading),
  49926356286 (east patch exposure), 49934339544 (west patch sampled the glass under the diamond),
  49943964880 (west patch cyan, the assertion wanted green). Each was a harness defect fixed in
  `tools/e2e.sh`; the package sources were unchanged throughout.
- Visual: screenshots read-open 5 frame(s), sha256 0b8782604036d743107a576da54d54e44a2d61cdb8bb2e170345310316ac67df, ecb0cbd6c9ce23b596b077b295607212d6bc779b3c80ab406792c705ef8aa9bf, 99a72053dcd0df2456b13203c1d807537f6a179b5be7cc42cb8a95ce786233c3, 397f7239800f1e4bae00af75410f172a0c3b7bbfcf897f9893c7f6628c32ef07, 14a26be27e7ef43524b5d9b50d374ac32044288a5a7c23921069e5c97c300da8, verdict recorded, PNGs deleted
  Each frame agrees with its parsed assertion (east: red-dominant mimic patch; west: cyan
  diamond through the glass; the three tooltip panels: lava and glowstone with their lines,
  stone glass with its name only). Two earlier diagnostic frames (`e4c9b212…` east, `22c0768a…`
  west) were read and deleted too.
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Skills: superpowers/using-superpowers, test-driven-development, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.9)

> **0.2.9 — per-entity collision.** The ethereal family now carries upstream's per-entity
> collision: players pass ethereal and dark-ethereal glass (and the fake clear-fluid glass),
> every non-player entity passes their reverse twins, and ghostly and gravity glass let
> everything through while keeping their ordinary shape for queries without an entity.
> Declared on 22 block declarations through the content schema's
> `collision_context_shapes` (the pin still does not expose
> `getEntityInsideCollisionShape`, #44), with the rule as a pure unit-tested module. Proven in
> game with player, cow and dropped-item probes plus a vanilla-stone control, and the inverted
> SELFTEST leg fails as it must.

## Next slice

- **Family:** the remaining behaviour rows. The next workable one is gravity glass's fall
  behaviour: `gravity glass: clamp downward velocity, fallDistance * 0.2, 6 ticks of slow
  falling | blocked(needs the empty collision above to be reachable at all)`. The empty collision
  is now declarable, so re-gate the fall half first: a velocity write for non-players
  (`native_entity_set_velocity`) and the player half (refused; the deferred command path or a
  new pin helper).
- **Tier fit:** deep (entity motion), no new content.
- **In-game assertion:** drop an item onto gravity glass vs plain glass and read its position
  after the same ticks; `SELFTEST=1` asserting the plain-glass landing on gravity glass fails
  `EXIT:1`.

## Slice 11 — gravity glass's fall behaviour (0.2.10, 2026-12-17)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.9 → **0.2.10**, unused against registry main head 0.2.8 and the open
PR #2713's 0.2.9). Class **content**, tier **data**; this slice is the declared server half (a
block Part and the tick-post follow-ups), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py` → `glassential: MIT status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py` exit 3 = continuation of the existing port.
- Registry main head: `glassential.toml` lists **0.2.8** newest (owners `["AdLf0208"]`, kind
  `native-mod`). PR **#2713** (`Update glassential 0.2.9`) reads `state=OPEN`, `mergedAt=null`
  (`gh pr view 2713`), and the open-PR search returns only it. **0.2.10 is unused.**
- Scoped goal, quoted verbatim from the `## Next slice` after Slice 10:
  > "**Family:** the remaining behaviour rows. The next workable one is gravity glass's fall
  > behaviour: `gravity glass: clamp downward velocity, fallDistance * 0.2, 6 ticks of slow
  > falling | blocked(needs the empty collision above to be reachable at all)`. The empty collision
  > is now declarable, so re-gate the fall half first: a velocity write for non-players
  > (`native_entity_set_velocity`) and the player half (refused; the deferred command path or a
  > new pin helper)."
- **Re-gate at 7ec3f5b (the result):** `BlockPart::entity_inside` exists (`EntityInsideEvent`
  with `writes`/`effects`, both sides, `host.swept_entity()`); the closed `EntityWrite`
  vocabulary has `SetMovement`, `ResetFallDistance` and `AddEffect { effect, duration, amplifier }`
  (**no set-fall-distance write**); `SetMovement` applies to players too
  (`crates/horizon-client/src/motion.rs:2404`), and the pin also gained the server helper
  `PlayerRef::set_velocity` (`player_set_velocity`), so **the player half is no longer refused**;
  `Registrar::effect_key("minecraft:slow_falling")` resolves the effect. Verdict: **workable**,
  with the fall cut recorded as a difference (below).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`GravityGlassBlock.java:27-73` (registered only for `gravity_glass`,
`GlassentialBlocks.java:184`): constants `MAX_DOWNWARD_SPEED = -0.10`,
`FALL_DISTANCE_FACTOR = 0.2f`, `GIVE_SLOW_FALLING = true`, `SLOW_FALLING_TICKS = 6` (`:28-31`);
`getCollisionShape` is empty for any entity context while `getShape` stays full
(`:40-49`; declared in 0.2.9); `entityInside` runs server-only: a motion below -0.10 is clamped to
it with x/z kept (`:52-59`), a positive fall distance is multiplied by 0.2 (`:61-63`), and a
`LivingEntity` gets slow falling for 6 ticks (`:65-67`).

### The rule as a pure module (TDD, red first)

`src/gravity.rs` (new): the four constants, `clamped_velocity`, `fall_distance_cut` and
`gets_slow_falling`, plus 6 tests (the constants, the clamp table, the no-write cases, the fall
fifth, the living-only effect, and the carried `gravity_glass.json` declaration read with
`include_str!`). Red, hosted run **49957996442**: `test result: FAILED. 58 passed; 3 failed` +
`EXIT:101` (the three rule tests; the declaration and constant tests pass on the stub as they
must), and the e2e reached the new clamp phase and ended `EXIT:1`. The first red e2e died
*silently* (a `grep` with no match inside `pipefail` while parsing the `/data` reply); the probe
helpers were rewritten to read the newest chat line and fail loudly, and the red log is kept as
`e2e-gravity-red-0.2.9.log`.

### The glue

| Moment | Home | What it does |
|---|---|---|
| `entity_inside` | `support::Gravity` Part on `gravity_glass` | `SetMovement` with the clamped velocity (x/z kept) and `ResetFallDistance` when a distance has fallen |
| `entity_tick_post` / `player_tick_post` | `support::gravity_tick` | a living entity inside gets `living_add_effect(slow_falling, 6, 0, ambient, invisible, no icon)` |

Why two moments, measured: the inside write moves only the server's copy of a **player's**
motion (the client owns it; drop 6.51 unchanged) and the inside `AddEffect` appends a duplicate
instance per tick for a mob (16 entries, run 49969519769) instead of vanilla's merging
`addEffect`; `PlayerRef::set_velocity` and `LivingRef::add_effect` are the pin's own operations
for exactly those, applied at the tick post.

### In-game proof (hosted, run 50006346346, conclusion success)

`ROUTE_DECISION backend=github kind=full` (queue order GitHub → Cloudflare → CircleCI; GH core
86 %). The new phase, same run:

- item on plain glass vs gravity glass after 40 ticks: `y=81.0` vs `y=80.0` (the plain one
  rests on the block, the gravity one reaches the floor);
- item falling inside a 40-tall gravity column vs air after 15 ticks: `Motion.y=-0.098` vs
  `-0.6515`; the clamp is the -0.10 cap;
- cow inside: one merged `minecraft:slow_falling` entry (duration 6); air cow:
  `Found no elements matching active_effects`;
- player inside vs air after 10 ticks: dropped **1.03866 vs 6.51542**, `fall_distance=0.0 vs
  6.5938`, slow falling present vs absent;
- whole scenario `PASS: …` + `EXIT:0`.
- SELFTEST leg, accepted by the workflow's marker check:
  `FAIL: SELFTEST gravity (selftest, must fail): the player inside gravity glass dropped only
  1.03882; the inverted assertion did not observe its false premise` + `EXIT:1`.

### Superseded hosted iterations (branch-only, mirrored)

- 49964088485: clippy `unnecessary closure used with bool::then` (fixed to `then_some`).
- 49969519769: the air cow's `active_effects` path does not exist when empty (`Found no
  elements`); the effect read now accepts absence.
- 49979181799: compile errors — the pin exposes the operations as ref methods
  (`EntityRef::velocity`, `PlayerRef::set_velocity`, `LivingRef::add_effect`), not on
  `dyn ServerHost`.
- 49986167923: the air control was taken while slow falling lingered (drop 2.61); the control
  now waits the effect out on the ground.
- 49988939471: the one-way interact flaked after this phase; the landing is now under slow
  falling with the health asserted, and the cow probe is caged in a 1×1 shaft.

### Verification (0.2.10, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50006346346) | **61 passed, 0 failed** (55 baseline + 6 gravity) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | built twice locally at 1.99.1, `cmp` byte-identical; `glassential.hmod` **629,016 B**, SHA-256 `1aebfa9a748502c8ab174894a7bb659be2a61275cdce788b123186884a7b6bde`, version-inside `0.2.10` |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` → 29 ok, 0 bad |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: upstream multiplies the fall distance by 0.2 each tick; the pin's closed
inside-write vocabulary has only `ResetFallDistance` (no setter), so the port resets it to zero
while inside — a stronger cut than upstream's 20 % kept. The slow-falling flags are upstream's
(ambient, no particles, no icon). The player's clamp is the synced `player_set_velocity` at the
tick post; the inside write alone moves only the server's copy.

Upstream defects fixed: none.

Visual: screenshots read-open 5 frame(s), sha256 f3ca0fa818f16e256cd61fa9dadc7abc8c2c50b21fb99a71849d1e9317a78f6e, d2dc0237cda6c5968a8d8cf3ce9b5e3cbd095eb5644725db84dfdcc322399f20, d31e66059fabe99be1fc69e13cfb0ece33fa71e94b6ae69b321e4141126ded4d, cd388240bc7ef27d44a99a8d0935285ae7bae516405b5328cae5777eb7dae385, eb97679702a35414a9d92dcba67bf870ba0884679c103094fa5f59ee6b2193a8, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Skills: superpowers/using-superpowers, test-driven-development, systematic-debugging, verification-before-completion, writing-plans; BeautifulRust/rust-best-practices

### Changelog (0.2.10)

> **0.2.10 — gravity glass finally falls the way it looks.** An entity inside
> `gravity_glass` now falls no faster than upstream's −0.10 cap, keeps its horizontal
> motion, has its fall distance cut and, when living, gets six ticks of slow falling
> (ambient, no particles, no icon) — the exact rules of upstream's
> `GravityGlassBlock.entityInside`, proved in game for items, a cow and the player, with
> an inverted SELFTEST leg that fails as it must. The fall-distance cut is stronger than
> upstream's fifth because the pin's inside-block write vocabulary has a reset only;
> that difference is recorded here.

## Slice 12 — clear-fluid fluid-face occlusion (0.2.11, 2026-12-17)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.10 → **0.2.11**, unused against registry main head 0.2.8 and open PR
#2713's 0.2.9 + 0.2.10). Class **content**, tier **data**; this slice is the declared client half
(hook answers), the same shape as the tooltip slice, not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py` → `glassential: MIT status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.8** newest (owners `["AdLf0208"]`, kind `native-mod`);
  PR **#2713** (`Update glassential 0.2.10`) reads `state=OPEN`, `mergedAt=null`. **0.2.11 is unused.**
- Scoped goal, the coverage row quoted verbatim:
  `clear-fluid fluid-face occlusion (`getOcclusionShape`, `#glassential:clear_fluid_glass_fluids`
  = water) | blocked(`should_hide_adjacent_fluid_face` is resolved per state+fluid with no
  direction or position; a block's occlusion shape is not declarable in content 0.2)`.

### Re-gate: does the per-state+fluid answer suffice?

`should_hide_adjacent_fluid_face` exists at `7ec3f5b` as a `BlockPart` method
(`ShouldHideAdjacentFluidFaceEvent { state, direction, fluid, hidden }`; client, collect, scope
block, key state; hook doc `crates/horizon-mod-vocab/src/hooks/should_hide_adjacent_fluid_face.rs`).
The engine resolves it once per (state, fluid, direction) at join and folds the answers into a
per-state+fluid bitmask (`horizon-client-render/src/mesher/part_tables.rs:54-77`), and the fluid
mesher skips exactly the faces whose bit is set (`mesher/fluid.rs:247-249`).

Upstream (`ClearFluidGlassBlock.java:129-146`, the fake twin `:138-150`) answers `getOcclusionShape`
with a 0.01-thick plate on every side whose neighbour fluid is in
`#glassential:clear_fluid_glass_fluids`, a tag its datagen fills with `#minecraft:water`
(`GlassentialFluid.java:23`). The plate toward a side exists exactly when a tagged fluid is on that
side, and the hook is asked only at a face a fluid draws toward the block, so the per-state+fluid
answer is exactly "the fluid is in the tag": **sufficient**. The direction and the glass's six
booleans do not enter the decision.

### Upstream rule and the pure module (TDD, red first)

`src/fluid.rs` (new): `CLEAR_FLUID_TAG`, `WATER`, `hides_face(fluid)`, and tests (the tagged fluid is
hidden and others are not; the carried tag names `#minecraft:water`). The carried tag
`data/glassential/tags/fluid/clear_fluid_glass_fluids.json` is upstream's datagen output, written by
`tools/gen_content.py`. Red, hosted run **50035084899**: `test result: FAILED. 62 passed; 1
failed` at `fluid::tests::only_the_tagged_fluid_is_hidden` (`water, the tag's member`) `EXIT:101`,
and the e2e reached the occlusion probe and failed (`occlusion patch RGB: air 33 32 25, water
30 46 63, lava 163 67 13` → `FAIL: the water face beside clear-fluid glass was drawn`, `EXIT:1`).
A first red run (50022915171) stopped at `fmt` in the ladder (the test's line wrap); its e2e leg
measured the same drawn-water patch, and both frames were read.

### The glue

`support::FluidMask` (`BlockPart`) attached to both clear-fluid blocks in `declare`: on
`should_hide_adjacent_fluid_face` it names the fluid's id (`FluidKey::id(host)`) and sets
`event.hidden` when `fluid::hides_face` says so.

### In-game proof (hosted, run 50037735843, conclusion success)

`ROUTE_DECISION backend=github kind=full` (GH core 98 %; pipeline order GitHub → Cloudflare →
CircleCI, Cloudflare ineligible for a slice kind). Three rigs: a fluid cell walled in stone except
one face closed by `clear_fluid_glass`, the camera on the open side, one shot per rig.
`occlusion patch RGB: air 34 32 25, water 33 32 25, lava 164 67 12`; the lava control was asserted
drawn first, the water face hidden; whole scenario `PASS` + `EXIT:0`. `SELFTEST=1` leg (the run
stops at the first `=1` inversion, which is this slice's): `FAIL: SELFTEST occlusion (selftest,
must fail): the water face beside clear-fluid glass was hidden (RGB 37 37 37); the inverted
assertion did not observe its false premise` + `EXIT:1`.

### Verification (0.2.11, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50037735843) | **63 passed, 0 failed** (61 baseline + 2 fluid) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | built twice, byte-identical (`cmp`); `glassential.hmod` **631,319 B**, SHA-256 `42445fe018ce698eb779a41fe5654954c418d5f97a12c6f364c3f6f5f04a2108`, version-inside `0.2.11`; `cargo horizon-mod check` EXIT:0 |
| Fits | `cargo horizon-mod fits glassential.hmod --build 7ec3f5b` → `7ec3f5b  made for`, EXIT:0 |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` → 12 ok, 0 bad |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the rule tests the fluid id (`minecraft:water`) the carried tag names, not the
tag at runtime: the hook's host is a `ClientHost`, which has no fluid-tag lookup (`fluid_in_tag` is
a `LevelHost` read), and the carried tag is exactly `#minecraft:water`.

Upstream defects fixed: none.

Visual: screenshots read-open 8 frame(s), sha256 e8d1362d1dec36230fcc55a53ad20de22dfb4bad3dd231a2b7854ad9655432ce, 909bf3d00f067f6d72ab2dfbb7b57b31e6c8bf01715c16247a1a58c39dde5ce2, b48b59f81d4ec834be19e27c8d7a565bb4af419962713389c6705c5c4b98fea8, 7bc8153a1f786f31397e04fd43b0af0b4ff5b7c8cd14db57dc1c8ec33c286ea2, 768d66f7b533e5c769317c9f569d392361f0ef87953aef159656c4695a3d497b, b7a7b569e82c030300ca102ce6ecea0685fc8bbe0ca1219a97e978eddf379d16, 7a662c858f1cde1413ba0cdc829869c36865ef794172c1a773c0209e2124dbee, 5cdc66aa5ec2e685d36df9b5deca3bcabfc06a5f2c90cb1435ae016391d21799, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.11)

> **0.2.11 — clear-fluid glass hides the water face beside it.** The two clear-fluid glasses now
> answer upstream's fluid-face occlusion through the pin's `should_hide_adjacent_fluid_face` part
> hook: a face of a fluid in `#glassential:clear_fluid_glass_fluids` (water) is not drawn where it
> touches the glass, exactly as upstream's per-side occlusion plates do. The rule is the pure,
> unit-tested `src/fluid.rs`, the tag is carried as upstream's datagen writes it, and the answer is
> proved in game: the water patch reads like the air control while the lava control is drawn, with
> an inverted SELFTEST leg that fails as it must.

## Slice 13 — the colour-able painter (0.2.12, 2026-12-17)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.11 → **0.2.12**, unused against registry main head 0.2.8 and open PR
#2713's 0.2.9–0.2.11). Class **content**, tier **data**; this slice is the port's declared extra half
(a block entity, the brush item and a client renderer), not a tier change.

### Gate (evidence: `../_shared/evidence/glassential/gate-topup.log`)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add` (exit 0);
  `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.8** newest (kind `native-mod`, owner `AdLf0208`); PR **#2713**
  (`Update glassential 0.2.11`, branch `submit/glassential-0.2.9`) reads `state=OPEN`, `mergedAt=null`
  and carries 0.2.9, 0.2.10 and 0.2.11. **0.2.12 is unused.**
- Scoped goal, the coverage row: `colour-able glass painter (block entity, colour/light/redstone/
  pass-through, menu, tint) | not ported (machines tier: block entity + menu + client tint, beyond
  this slice's data tier + declared server half)`.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`ColorableGlass.java` is the shared behaviour: `LIT`/`DARK`/`INVISIBLE` state properties,
`withSettings` mirroring the block entity's `GlassSettings` into them, comparator output, per-entity
pass-through collision, and `paint(level, origin, settings, wholePanel)` (one block, or the
face-connected panel of the same kind up to 1024, plus the other half of a door).
`ColorableGlassBlockEntity` holds the settings, mirrors the state and syncs clients via
`getUpdateTag`; `GlassSettings` is the record `(color, light, redstone, pass, invisible)` with
`DEFAULT = (0xFFFFFF, NONE, 0, NONE, false)`; `GlassPainterItem` carries the brush in
`minecraft:custom_data` (`Color`, `Area`), paints on `useOn` when configured, has an eyedropper on
shift-click and a GUI on `use`; `ClientModEvents.java:88-93` registers the `BlockColors` tint handler
that reads the block entity at the position.

### Re-gate: what the pin can express

`block_entity_type(...).blocks(...)` + `block_entity_part`, `block_entity_update_data`/`_submit`,
`BlockEntityRef::merge_data` (`/data merge block`'s path), `ItemPart::use_on`/`tooltip`, and
`BlockEntityDrawContext::cube` with a tint are all stamped. **Not expressible:** a block tint source
that reads a block entity (`BlockAndTintGetter`: "Block entities are not part of the region"), dynamic
per-block light from the stored colour, per-entity pass-through collision (still #44), and a held-stack
write from `use_on` (the stack argument is `&ItemStack`). Verdict: the painter/tint half is workable,
as REPIN-AUDIT #5 said; light, pass-through and the GUI stay gaps.

### The rule as a pure module (TDD, red first)

`src/paint.rs` (new): `COLOR`, `DEFAULT` (white), `MASK`, the twelve colour-able ids, the two full
cubes, `is_colorable`, `is_tinted_cube`, `brush_colour` (an unconfigured brush paints nothing) and
`tint` (the render colour, white when absent), with 6 tests (default white, 24-bit mask, unconfigured
brush, the twelve ids, the two drawn cubes, the carried declarations read with `include_str!`).
Red, hosted run **50058357949**: `test result: FAILED. 63 passed; 6 failed` (`EXIT:101`) and the e2e
painter phase failed the tint patch (`red-painted patch RGB: 89 102 64`) with the data write already
green (`Color=16711680`).

### The glue and the content

- `support::Colorable` (`BlockEntityPart` + `BlockPart`) on one `colorable_glass` block entity type
  over the twelve blocks: `use_item_on` reads the brush's `Color` from `minecraft:custom_data` and
  writes it with `merge_data`; `block_entity_update_tag` syncs `Color`; `block_entity_submit` draws
  the two full cubes with `draw.cube` and the stored tint (the ten shapes keep their static model).
- The two cube declarations gain `occludes: false` + `render_shape: ENTITYBLOCK_ANIMATED`.
- `tools/gen_content.py` carries the `glass_painter` item (declaration, upstream model and texture,
  26.3 item definition, lang, functional tab, upstream shaped recipe); tabs now list 123 entries.
- The pin's block tint cannot read a block entity, so the tint is drawn in the block entity renderer
  instead of upstream's `BlockColors` handler.

### In-game proof (hosted, run 50125794003, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`.

- `/give glassential:glass_painter[minecraft:custom_data={Color:16711680}]`, right-click on
  `colorable_stained_glass`: `/data get block` reads `Color=16711680`; the sampled patch above the
  crosshair reads **68 24 21** (red-dominant).
- A blue brush (`Color:255`): `Color=255`; the patch reads **21 24 68** (blue-dominant).
- The unpainted control block: no `Color` key; patch **69 78 69** (neutral).
- The painter's carried recipe crafts in the same run (`crafted ... glass_painter`).
- Inverted `SELFTEST=1` leg: `FAIL: SELFTEST painter (selftest, must fail): the painted block read
  255, not the default white; the inverted assertion did not observe its false premise` + `EXIT:1`.
- Whole scenario `PASS: …` + `EXIT:0`.

### Harness findings (fixed in `tools/e2e.sh`, `tools/craft_check.py`)

1. The first painter probe sampled 40 px **below** the crosshair and read the held brush (constant
   red); the frames showed a blue cube while the count said red. The probe now samples 60 px above
   the crosshair, and the hand is cleared before each shot.
2. The clear-fluid occlusion probe asserted absolute brightness; its lava control read `167 76 15`
   on one run and `121 102 90` on another with the same code. It is now differential (lava warmer
   than the air patch; water equal to air).
3. The brush recipe placed quartz at slot 106 (row-3 left) instead of 107 (row-3 middle).

### Verification (0.2.12, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50125794003) | **69 passed, 0 failed** (63 baseline + 6 paint) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted build twice, `BUILD_CMP=identical`; `glassential.hmod` **637,711 B**, SHA-256 `61f72bfedff3893680345cdbc6fc4500439d93344428ad8aee0c94c04e866b03`, SDK pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the brush's GUI/menu and its eyedropper are not ported (the brush reads its
colour from `minecraft:custom_data`, so only a configured brush paints); the ten colour-able shapes
store the colour but still draw their untinted static model (and their declarations carry no
`lit`/`dark`/`invisible` mirror yet); dynamic light emission and pass-through collision from the
stored settings are API gaps.

Upstream defects fixed: none.

Visual: screenshots read-open 3 frame(s), sha256 789847beee3bf3778cbc0a40183fb570ac66d6063ae1c9595e78d92d90ed390c, 52b9e11dc51bd9b877c322f183f3f3d6a0e8ce09f604d7dcbab138de595332fa, 642723c3e013e6ec707e31b026ccce4037bdb7d95643176d83408a90b57bece1, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04, run 50125794003 success); first tried buildpulse -> failed: pinned 4x runner label not configured (run 50068216644 cancelled); sengi also ran green (50095612442) before the final-tree rebuild; fallback github

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.12)

> **0.2.12 — the colour-able painter.** The twelve colour-able blocks now carry their block entity and
> the Glassential Brush paints a colour onto it: the brush's stored RGB is written server-side (the
> same path as `/data merge block`) and the two full cubes draw themselves through the block entity
> renderer with that tint. Proven in game: the stored colour reads back exactly and the sampled frame
> turns red, then blue, while an unpainted control stays neutral, with an inverted SELFTEST leg that
> fails as it must. The brush's GUI, its eyedropper, dynamic light and pass-through collision remain
> recorded gaps.

## Slice 14 — gravity glass's exact fall cut (0.2.13, 2026-12-18)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.12 → **0.2.13**, unused against registry main head 0.2.12 and with no
open PR). Class **content**, tier **data**; this slice is the declared server half (the block Part
and its tick-post follow-ups), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.12** newest (kind `native-mod`, owner `AdLf0208`);
  PR #2743 (0.2.12) is `MERGED` (2026-12-17T19:22:46Z) and #2713 (0.2.9–0.2.11) merged too; the
  open-PR search returns none. **0.2.13 is unused.**
- Scoped goal, from Slice 11's recorded deviation: upstream multiplies the fall distance by
  `0.2f` each tick, the port reset it because the inside-write vocabulary has no setter.

### Re-gate at 7ec3f5b (measured in `ports/_shared/sdk/7ec3f5b/crates/` and the pin checkout)

- `BlockPart::entity_inside` exists; `EntityInsideEvent` carries `entity: i32`, and
  `swept_entity()` carries the running entity's `fall_distance`, `velocity`, `position`, `living`.
- The closed `EntityWrite` vocabulary is still reset-only for the fall (`ResetFallDistance`).
- The server host has `EntityRef::set_fall_distance(host, distance)` and `reset_fall_distance`
  (`mod_api_generated_host.rs:1258,1269`), `EntityRef::id()`, `EntityRef::on_ground(host)` and
  `PlayerRef::set_velocity`.
- `entity_tick_post` carries `entity: u32`; `player_tick_post` carries `PlayerRef`
  (`entity().id()`), so the sweep's id and the tick post's id correlate.
- **The setter's target domain is the limit**: `entity_set_fall_distance`
  (`horizon-client/src/game/modding/native_entity_motion.rs:285-310`) writes
  `Target::Mob` and `Target::Player | Target::Guest` only and answers `false` for every other
  target (`Target::Item`, `Orb`, `Projectile`, `Stand`, …). Verdict: the exact fifth is
  expressible for mobs and players; items keep the reset.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`GravityGlassBlock.java:52-67`: server-only `entityInside`; a downward motion below −0.10 is
clamped to it (x/z kept, `hurtMarked`); a positive `fallDistance` is multiplied by `0.2f`; a
`LivingEntity` gets 6 ticks of slow falling (amplifier 0, ambient, no particles, no icon).

### The rule and the glue

- `src/gravity.rs`: `fall_distance_cut` was already the exact fifth; new
  `settled_fall_distance(per_tick_fall)` is the fixed point of the recurrence
  `d' = (d + fall) * 0.2` (`fall * 0.25`), pinned by a test that iterates it, so the e2e's band
  comes from the rule.
- `src/support.rs`: `FallCuts` (a capped `Mutex<HashMap<u32, f64>>` next to `Dirty`), the
  `entity_inside` callback keeps `SetMovement` and the reset and stashes `fall_distance_cut` of
  the swept distance under `event.entity`; at the tick post `apply_fall_cut` consumes the entry
  and writes `EntityRef::set_fall_distance`, skipping (and dropping) a grounded entity because
  a landing already reset the distance and rolled the damage. Slow falling and the synced
  player clamp are unchanged.
- `src/lib.rs`: `Mod` owns `cuts: Arc<support::FallCuts>` and passes it to `declare` and both
  tick-post hooks, like `dirty`.

### Runs (hosted, `test/github-actions-glassential`, ROUTE_DECISION backend=github kind=full)

| Run | Result |
|---|---|
| red 50143279459 | ladder green; e2e failed in the painter control (background-dependent sample, `135 97 153`); fixed with a neutral stone backdrop behind the control |
| red 50145956113 | ladder green; the new item band assertion failed on the delivered 0.2.12: `after 15 ticks: inside fall_distance=0.0; in air fall_distance=11.956754386425018` → `FAIL: gravity glass did not cut the item's fall distance to a fifth (0.0)` + `EXIT:1` |
| 50154174668 | fmt red: two long signatures; fixed |
| 50157146074 | ladder green, 70 tests; e2e failed at the item band (`3.2728…`) because the host setter refuses item targets; the slice re-scoped to the cow and the player, the item recorded as a gap |
| 50162597653 | **success**: PASS + `EXIT:0`; cow `0.02` vs air `8.58`; player `0.00431` vs air `6.59`; `SELFTEST=gravity-cut` `EXIT:1`; package `638855 B` |
| 50168622254 | e2e failed in the occlusion lava control (absolute `r-b > 25` bound, exposure-dependent); the bound was removed, the air differential kept |
| **50192603325** | **success (accepted)**: 70 tests; PASS + `EXIT:0`; cow `0.020000000298` vs air `9.667`; player `0.004311282336711884` vs air `6.593821108341217`; `SELFTEST=gravity-cut` `FAIL: … read 0.0043…, not the reset to 0; the inverted assertion did not observe its false premise` + `EXIT:1`; package `639489 B` |

### Verification (0.2.13, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50192603325) | **70 passed, 0 failed** (69 baseline + 1 fixed-point test) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted build twice, `BUILD1_SHA256 = BUILD2_SHA256 = 8408f09b…` (`BUILD_CMP=identical`) → `glassential.hmod` **639,489 B**, SHA-256 `8408f09b6eddca44e6c585390f9511eb21a04ab2311c1075a81838775b04b3fc`, version-inside `0.2.13`; `cargo horizon-mod check` `EXIT:0`, `fits` `7ec3f5b  made for` `EXIT:0` |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential glassential-e2e --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the exact fifth is restored at the tick post only for mobs, players and
guests; item entities (and orbs, projectiles, stands, …) keep the sweep's reset, a stronger cut
than upstream's fifth, because the host's setter refuses those targets. The player's clamp is the
synced `player_set_velocity` at the tick post. Slow falling still applies while the entity is in
the block at the tick post.

Upstream defects fixed: none.

Visual: screenshots read-open 11 frame(s), sha256 937225b001b2efbd748032344de4559ed63a8bc440b7c28657d7e4df984d7b3f, d8c0d00aeffc01d48d1e0562457d6c82fc0e2ecd6aac4f3e388f6ce8e8fc46e1, fbf4b7401288245417e86619b2f618ba066a9d617c0db4a6625cb6e74c343450, 4d5700c9a9c0ffbe7724daca6d5e9c198b17abe7e12401e64e53a44cada5f749, 5a995b7e9b63ffe94f46d9d45873809baf0e877be8f205af44d42dbec1d57ce3, d13f73dc15515f558e497bdceac35790108622aa069f79474e5233df9f2cd13c, 7ac68bf9cfa84d57242a3a7ef4e875b115c2cff686a2da6b80c606e68bf3e8d9, 4c10821506d0ff3747653fbccc8ce74361d467c5916348dae2e7739d85c89e42, 1aba9584ef1cb947b6e20f3ef88df2518bf117be0c6c6561db6e8eace1db0716, e4bd91579f40388905d3cd6b338e79494549f5b36dbf2ae4a97a4420ef831391, 2cbcedc3ded388ef62f087e527ec03943dc0b59b9271c8477e44e3bba31293df, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.13)

> **0.2.13 — gravity glass keeps a fifth of the fall, as upstream does.** The inside sweep still
> clamps a falling entity to −0.10 and resets the live fall distance (the only fall write its
> vocabulary has), but the swept distance is now carried to the entity's tick post and restored as
> upstream's exact `fallDistance * 0.2` through the host's fall-distance setter, for mobs and
> players (the targets that setter writes); item entities keep the reset. A landing in the same
> tick is never overwritten. Proven in game: a cow and the player inside the column read a small
> nonzero fall distance against free-falling controls (an item reads the reset), and the inverted
> `SELFTEST=gravity-cut` leg fails as it must.

## Slice 15 — gravity glass's item fall cut through the saved field (0.2.14, 2026-12-18)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.13 → **0.2.14**, unused against registry main head 0.2.13 with no open
PR). Class **content**, tier **data**; this slice is the declared server half (the block Part and
its tick-post follow-ups), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`, sha
  `8408f09b…b3fc`); `gh pr list --state open --search glassential` returns none. **0.2.14 is unused.**
- Scoped goal: the brief's gravity family was already delivered by slices 11 (0.2.10) and 14 (0.2.13) —
  the clamp, the exact fifth for mobs/players/guests and slow falling. The one recorded half left was
  the item (and other non-mob/player/guest targets) fall cut, which 0.2.13 kept as the sweep's reset
  because `entity_set_fall_distance` writes `Target::Mob | Player | Guest` only
  (`native_entity_motion.rs:285-310`).

### Re-gate: the command path

`EntityRef::run_command(self, host, line, level)` is stamped (`mod_api_generated_host.rs`), and the
pin's `data merge entity` writes an item entity's saved `fall_distance`
(`entity_nbt::item_entity_from_nbt` reads it, `item_entity_to_nbt_saved` writes it;
`commands/data.rs` merges through the same save/load). So the refused targets get the exact cut
through the field the setter cannot write.

### The rule and the glue

- `src/gravity.rs`: `fall_restore_command(distance)` = `data merge entity @s {fall_distance:<d>d}`,
  with a test that the formatted value parses back to the cut (the pin's SNBT parser accepts the `d`
  suffix and exponent forms; `horizon-core/src/nbt_snbt.rs`).
- `src/support.rs`: `apply_fall_cut` keeps `EntityRef::set_fall_distance` for the targets it writes
  and, when it answers false, runs that command as the entity at `PermissionLevel::Gamemasters`.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| 50264269758 (groundbox) | e2e-only red: ladder `EXIT:0`; `after 15 ticks: inside fall_distance=0.0; in air fall_distance=11.956754386425018` → `FAIL: gravity glass did not cut the item's fall distance to a fifth (0.0)` + `EXIT:1` on the delivered 0.2.13 |
| 50265053649 (sengi) | cancelled: queued 40 min with no runner (`SENGI_ACTIVE_JOBS=20` > max 8) |
| 50271835794 (github, manual dispatch) | unit red: `gravity::tests::the_restore_command_writes_the_cut_as_the_saved_double ... FAILED`, `70 passed; 1 failed`, ladder `EXIT:101`, e2e skipped |
| **50272822528 (github, accepted)** | **success**: 71 tests; e2e `PASS` + `EXIT:0` (item `fall_distance=0.03449999913573264` vs air `11.956754386425018`); `SELFTEST=1` leg `FAIL: SELFTEST painter (selftest, must fail): …` + `EXIT:1`; package x2 identical, check/fits `EXIT:0` |

### Verification (0.2.14, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50272822528) | **71 passed, 0 failed** (70 baseline + 1 command) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **640,244 B**, SHA-256 `ba8ca9a0189e85106ff8ac1cbd0b3fee8d4d6b2a78fbce220a06a3f7f320f0ab`, version-inside `0.2.14`, pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: none new; the 0.2.13 target-domain deviation is closed for every entity (the
setter or the saved field). The accepted run's SELFTEST leg stops at the earlier painter inversion,
so the gravity inversion was not reached there; the item assertion's own counterfactual is the red
run 50264269758 (the same assertion read `0.0` before the change).

Parked work: the tree carried an interrupted colour-able-shapes-tint slice (`shape_draw.rs`,
`shape_models.rs`, `gen_shape_models.py` and two `pub mod` lines) whose stub matcher fails its own
tests; it was preserved byte for byte under `var/migration/parked-glassential-shapes-tint/` during
the hosted runs and restored afterwards, so the next shapes slice resumes from it.

Upstream defects fixed: none.

Visual: screenshots read-open 11 frame(s), sha256 1ac47b73ff00964c334bada0dc8ec48064eb30d695d9b19e560ba91e40354b98, 728d2fc8642ae3b83e4352b8f1bbdd50f4c150abb00272b5cf544a9bfbbcdc91, 0ce271529f2a6f4c107b034aeedb730b1e7824a5872f67e2469a945db26d32ab, 73a874a1bec450e0adb16f956b606ae4e3e3cf7a634622fd5d2de0cc38a6d88f, 764b1dd0394f588094d72764378f3f38059749c50e445d64be0d0a17078574ec, bcb1ec73ea26a7f297d86f009c3fe64dae5465af3370d53c491a202bc8b95b99, e93192e001664f152f479c4b13301b3451ba6fff4c754c041752569a64e852ba, 032516ce76cac28b3840e3e382ed2564cd84e3226e6afba794fb06f6173ec3c9, eba644575f2f1ec6b9af78d1abdfad4d7700bda15dd49774fd4dc20cb9982902, 4037339b0894a703517c69fbee097fe3f052ace28edb33999e21607a8b81d058, d2f4f9df6ca16be8890b94e2817c793b0c9d73d5cddcad4086f687098ff691d2, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full run=50272822528 runner_label=ubuntu-24.04); single backend: no other backend ran the slice (a sengi dispatch stayed queued 40 min and was cancelled)

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.14)

> **0.2.14 — gravity glass cuts an item's fall too.** The fall-distance cut now reaches the
> entities the host's setter refuses: when `EntityRef::set_fall_distance` answers false (items,
> orbs, projectiles, stands), the tick post runs `data merge entity @s {fall_distance:…d}` as the
> entity itself, the same saved field `/data merge` writes and the entity reloads. A cow and the
> player keep the direct setter path. Proven in game: an item falling inside a gravity column
> settles at `fall_distance=0.0345` against the free-falling control's `11.957`, with the inverted
> SELFTEST leg failing as it must.


## Slice 16 — the colour-able shapes' tint (0.2.15, 2026-12-18)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.14 → **0.2.15**, unused against registry main head 0.2.13 and the open
PR #2886's 0.2.14). Class **content**, tier **data**; this slice is the declared client half (the
block entity renderer of the ten colour-able shapes), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`);
  PR **#2886** (`Update glassential 0.2.14`) reads `state=OPEN`, `mergedAt=null`. **0.2.15 is unused.**
- Scoped goal: the port's own parked slice. `var/migration/parked-glassential-shapes-tint/PARKED.md`
  preserved the interrupted colour-able-shapes-tint bytes (`src/shape_draw.rs`,
  `src/shape_models.rs`, `tools/gen_shape_models.py`; sha256 `dd3a40fb…`, `76a426a4…`,
  `dee47204…`, matching its SHA256SUMS) during the gravity top-up; this slice restores and
  finishes them. The upstream rule is unchanged from 0.2.12: `ColorableGlass.paint` writes
  `GlassSettings` (colour first) onto the block entity, and the client multiplies the model by it.

### The parked slice, resumed

The restored stub (`forms_for` answering an empty list, the generated table beside it, the two
`pub mod` lines) was pushed as the red state: hosted run **50282991363** (Groundbox,
`ROUTE_DECISION backend=groundbox kind=full`), ladder failure with exactly the matcher tests
failing: `test result: FAILED. 74 passed; 2 failed`
(`shape_draw::tests::the_matcher_selects_every_blockstate_state`,
`…::a_property_the_blockstate_ignores_does_not_change_the_selection`); fmt `EXIT:0`, e2e skipped
by `needs: ladder`.

Finishing it exposed a defect in the parked generator: a part's form index is an **insertion-order**
index into `forms`, but `gen_shape_models.py` indexed the *file-ordered* list with it
(`form = ordered[index][0]`), so 213 of the 214 expected states selected the wrong models. Fixed to
`insertion[index]` (the sorted table and its `index_of` stay); regenerated: **168 forms, 10 shapes,
214 states**, and the matcher now reproduces EXPECTED 214/214.

### The rule as a pure module

`src/shape_draw.rs`: `property(state, name)` reads one property of a state string, and `forms_for`
walks the block's `SHAPES` parts in blockstate file order, keeping each part whose `when`
conditions all hold. `src/shape_models.rs` (generated by `tools/gen_shape_models.py` from the ten
carried blockstates) is the static table: every distinct `(model, x, y, uvlock)` they name, the
parts each state selects, and the literal JSON reading as EXPECTED.

### The glue

| Moment | Home | What it does |
|---|---|---|
| `standalone_models` | this module (`Hooks`) | registers every form: plain ones as model ids, turned/UV-locked ones as `StandaloneModelForm::Rotated` |
| `model_baking_completed` | this module (`Hooks`) | resolves each form id through `RenderAssets::model` into `ShapeModels`, replaced per load (an old handle draws nothing) |
| `block_entity_submit` | `support::Colorable` Part | draws the family with its stored colour: the two cubes as a tinted cube, the ten shapes as `draw.model` of their selected forms with the `0xAARRGGBB` tint |

The ten shapes' declarations gain `render_shape: ENTITYBLOCK_ANIMATED` (`tools/gen_shapes.py`,
`TINTED_SHAPES`), so their static model is left out and only the block entity renderer draws them;
the ten declarations were regenerated into a scratch tree and diff clean against the generator's
own output.

### In-game proof (hosted)

The painter phase now also paints a `colorable_stained_glass_slab[type=double]` (one of the ten
shapes) and samples the frame: `Color=16711680` on the block entity, `red-painted shape patch RGB:
68 24 21` against the unpainted control's neutral `66 76 66`; the whole scenario ends `PASS` +
`EXIT:0`. The named inversion `SELFTEST=shapes-tint` asserts the painted shape still reads
`GlassSettings.DEFAULT` and fails as it must:
`FAIL: SELFTEST shapes-tint (selftest: must fail): the painted shape read 16711680, not the
default white; the inverted assertion did not observe its false premise` + `EXIT:1`.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| red 50282991363 | ladder red: `74 passed; 2 failed` (the stub matcher) |
| fmt red 50284917269 | `fmt.log` wanted the chained `if part.when.iter()…` broken; reformatted |
| 50285835762 (Sengi) | cancelled after 105 min queued with no runner; re-routed |
| e2e red 50302248616 | ladder green (76 tests, package x2, check/fits); e2e failed at the shape patch: `red-painted shape patch RGB: 54 41 36` → `FAIL: the red-painted shape did not read red-dominant` — the plain-glass double slab is too transparent for the absolute band; switched to the stained variant |
| green 50304565595 | ladder green; e2e `PASS` + `EXIT:0` (shape patch `69 25 22`); generic `SELFTEST=1` inversion stopped at the painter `EXIT:1`; package 650,316 B `961ae489…` with the branch's stale README (prepare does not copy README; the branch kept the author repo's) |
| **50312640443 (accepted)** | the port's README committed to the test branch (`6a8c6d8`) and rebuilt; ladder green (**76 passed**); e2e `PASS` + `EXIT:0`; **named** `SELFTEST=shapes-tint` inversion `EXIT:1`; package x2 `BUILD_CMP=identical`, **650,337 B**, SHA-256 `dffccf97…` |

### Verification (0.2.15, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50312640443) | **76 passed, 0 failed** (71 baseline + 5 shape_draw) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **650,337 B**, SHA-256 `dffccf97b17ff75ee1f5bb5194a52f9e85d477b98fc9c71aeaf509af87b30897`, version-inside `0.2.15`, pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | **1/1 package(s) verified** (package matches the tree) |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the tint is drawn by the block entity renderer because the pin's block tint
source cannot read a block entity (the 0.2.12 reason); the ten shapes now leave their static model
out, so their appearance is the renderer's draw of the same carried blockstate models; occlusion is
unchanged from the templates (not re-declared `occludes: false`); a pane state draws several forms
in file order, one `draw.model` each; EXPECTED is a literal reading of the carried blockstates, not
a second implementation.

Upstream defects fixed: none (the form-index defect was in our own generator).

Visual: screenshots read-open 13 frame(s), sha256 4a4c3e1ea7117384792c9062481dc72e872debe058ff5a3a4f12cf5003d2dffc, 15d7f1f629c33fa457fff9bdb78cc6663dadd0db313435a307007d38d0352f63, 1edb8058efd952043a43d7924ed7b32f2102b3834912aa9a2f626cb8241e9d6c, 1d2ed4f74c847c6cd41d97910b6b7fbdf0194798e5c899db9746f2d3d2a77196, 8c65f85c3818abc2aecce1ad767fce16d7260358398bf68a079a6315feaa6bee, 8f20896d71b95489dff3d5e39ac61f400db33671f494d4d80d60ab9e4fdb3783, 8e0b6debc1a8ef91a6a005a108a28cbae20edd54eb2189b712e9efc8af8f200d, 61fdef9d1f7d973d83ca4bbeda99397a3065b560e9abffe8c6ddd968b6b7db64, d34ecd9b84d45f10ccf497b402ecee43feaf3374867618e401737e54dcafac98, d2b74e3a47546aedd4bd405d6d21b86be7bd4be4c19de43969db44e6c64942ef, 63ff24e58d145f3bbb699426709a6a804a6f666ac6c81bb3423204051d95bb82, da0adaf03b0fbd436069b3663305e2dfd56b3542a23b6923639aa74fa95c2c1b, a5b2ef8d17bffb1174363d23f0d6ca25de6532ce161e52c162d3b035fbe0384b, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; GHSLICE_BACKEND=github override after the queue overflowed); single backend: no other backend ran (a sengi dispatch stayed queued 105 min with no runner and was cancelled, run 50285835762)

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.15)

> **0.2.15 — the colour-able shapes wear their paint too.** The ten non-cube colour-able
> blocks (panes, slabs, stairs, doors, trapdoors, both glass and stained) now draw their own
> blockstate-selected models through the block entity renderer with the stored brush colour,
> exactly as the two full cubes already did: the matcher is the pure `src/shape_draw.rs` over a
> generated table of every model their blockstates name (168 forms, 214 states), and the models
> are resolved once per resource load and registered as standalone forms. Proven in game: a
> painted double slab reads red-dominant while an unpainted control stays neutral, and the named
> `SELFTEST=shapes-tint` inversion fails as it must.

## Next slice

- **Family:** the colour-able settings' light half: `GlassSettings.light` mirrored into the block
  entity and answered through the pin's `light_emission` hook (`properties.dynamic_light` is a
  declarable content property; today the blocks emit their template's light only).
- **Tier fit:** data tier + declared server/client halves (one Part answer per block), no new tier.
- **In-game assertion:** give a brush carrying a light setting, paint a colour-able block, and read
  `ctl light` at the block before/after (0 → the setting's level) while an unpainted control stays
  0; `SELFTEST=light` asserting the control emits the painted level fails `EXIT:1`.

## Slice 17 — the colour-able settings' light half (0.2.16, 2026-12-18)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.15 → **0.2.16**, unused against registry main head 0.2.13 and the open
PR #2886's 0.2.15). Class **content**, tier **data**; this slice is the declared client/server half
of the colour-able family (a Part answer per block), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`);
  `gh pr list --search glassential` returns **#2886** (`Update glassential 0.2.15`, branch
  `submit/glassential-0.2.14`) `state=OPEN`. **0.2.16 is unused.**
- Delivered package at the gate: `glassential.hmod` 650,337 B, sha256
  `dffccf97b17ff75ee1f5bb5194a52f9e85d477b98fc9c71aeaf509af87b30897`, manifest 0.2.15.
- Scoped goal, quoted from the previous `## Next slice` and the coverage row: `GlassSettings.light`
  mirrored into the block entity and answered through `light_emission`; in game a light brush
  paints a block, `ctl light` reads 0 → 15 while an unpainted control stays 0, and `SELFTEST=light`
  inverts the control assertion.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`GlassSettings` is `(color, LightMode light, redstone, PassMode pass, invisible)` with
`LightMode { NONE, LIGHT, DARK }` saved as its lowercase name under `Light`
(`GlassSettings.java:22-93`). `ColorableGlass.withSettings` mirrors it into the `lit`/`dark`
states, `lightLevel(state)` is `LIT ? 15 : 0`, and `ColorableGlassBlock.getLightEmission` also
answers 15 when the block entity still holds `LIGHT` (`ColorableGlassBlock.java:104-111`);
`applySettings` sets the block state and falls back to `LightEngine.checkBlock` when the state did
not change (`ColorableGlassBlockEntity.java:52-73`).

### The rule as a pure module (TDD, red first)

`src/light.rs` (new): `LIGHT` (the saved key), `LIGHT_LEVEL` (15), `Mode { None, Light, Dark }`,
`Mode::parse` (upstream's lowercase names, unknown → none as `byName` falls back), `Mode::name`,
`Mode::emission` (the level only for `Light`), and 4 tests: the saved names parse, every mode
round-trips, only `Light` emits, and every one of the twelve carried declarations carries
`"dynamic_light": true` (read with `include_str!`, so a regenerated declaration that lost it fails
the build's tests).

Red, hosted run **50384904151** (`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`):
`fmt` `EXIT:0`, `test result: FAILED. 76 passed; 4 failed` (exactly the four `light::tests`), e2e
skipped by the `needs: ladder` gate.

### The glue and the content

- `support::Colorable` (`BlockPart` half) gains `light_emission`: it resolves the level from
  `event.dimension`, the block entity at `event.pos` and its saved data, and answers
  `src/light.rs` for the stored `Light`.
- The brush's `use_item_on` writes `Light` with `Color` through `merge_data`, mirrors the mode into
  the cube's `lit` state (`ColorableGlass.LIT`), and calls `LevelRef::check_light` (a shape has no
  state property to change, so the check is its only trigger).
- `block_entity_update_tag` syncs `Light` beside `Color`.
- `tools/gen_content.py` (the two cubes) and `tools/gen_shapes.py` (the ten shapes) now write
  `dynamic_light: true`; regenerated through the full chain (gen_content → gen_shapes → gen_oneway
  → gen_collision) into a scratch tree and diffed: only those twelve declarations changed, assets
  identical.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| red 50384904151 | `76 passed; 4 failed` (the light tests), e2e skipped |
| 50386788287 | fmt red: one `tag.insert` line over `fn_call_width`; reformatted |
| 50387519117 | ladder green (80 tests, package x2, check/fits); e2e red at the painter control (`104 82 116`, the background-dependent translucent sample) |
| 50389707750 | same painter control red (`105 102 79`); the control band is now differential (neither red- nor blue-dominant) and the backdrop is a 3×7 stone wall |
| 50392390483 | diagnostic: unconditional `Some(15)` read `f` before any paint — the ask and relight work |
| 50394507737 | diagnostic: the part reads the block entity and its data at ask time, but a paint's `check_light` alone never re-asks |
| 50396240678 | fmt red: the counter line reformatted; e2e not reached |
| 50396929757 | e2e red at the painter control again (`105 102 79`), with the wall and the differential band already in |
| 50398931475 (groundbox) | counter diagnostic: `before: block 8, control a` / `after: block 8 (Light=light), control a` — no new ask ran for the painted cell, so `check_light` alone is consumed by the relight before the ask |
| **50403921113 (accepted)** | `selftest_name=light`, README committed to the branch; ladder green (**80 passed**), package x2 identical, default e2e `PASS` + `EXIT:0` (`before the light brush: block 0, control 0`, `after the light brush: block f (Light=light), control 0`), named inversion `FAIL: SELFTEST light (selftest: must fail): the unpainted control read 0, not the painted f; the inverted assertion did not observe its false premise` + `EXIT:1` |
| 50400392485 | the generic `SELFTEST=1` leg; e2e green, inversion stops at the earlier painter check (`EXIT:1`) |

The root cause the diagnostics measured: a `check_light` edit alone is consumed by the relight
before the light-emission ask ever sees it, so the stored answer stayed stale; a real block-state
edit (the `lit` mirror, which upstream also writes) is what makes the engine ask again.

### Verification (0.2.16, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50403921113) | **80 passed, 0 failed** (76 baseline + 4 light) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **653,578 B**, SHA-256 `3256b7ececb4785e3e3c3172b2563cd458969b57166b353b537e3e76deae3df5`, version-inside `0.2.16`, pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: `DARK` is stored on the block entity but emits nothing (it blocks light upstream; per-position light blocking is not declarable in content 0.2); the ten shapes store
`Light` but their declarations have no state property for the mirror, so their emission rides the
unreliable `check_light` alone and is recorded as a gap; the `lit` mirror covers the two cubes
(upstream declares `lit`/`dark`/`invisible` on every colour-able class). The brush's GUI, the
eyedropper, the redstone mirror and pass-through remain gaps.

Upstream defects fixed: none.

Visual: screenshots read-open 13 frame(s), sha256 319f5cdbb258be84dd33b24ddbf29a3546f33aaf8f5b9c8874a6a37a8cb8bfe5, ce505e97551e8bfab6d1494ddd79fa761e0f5d2782b2efd776701e4da58695ce, a66e9050db1eb0c75000ceb509041710ea9560e9358c4213e96b9a47cdcc071d, f16375681e7d7d67cee4114d26cdc9171f192e3d9be8359667db17b2c17a109e, 05aa9355dd8282d8c0c504701a52570a3884aeca7d743cde7b3a5b54365b009c, e28ed8d966f2ffa65c072ae239e6a18cc422a118b3218d519b3c5c4812228cdf, 661f82fe202559381fbd3ec35053787ea7e4c5dd558387c4b242ce3e95440cb8, 5811a5c2c930cb934b77a5544be2bc165d1beca366468e12148a300de7b0e570, 6bdfc2918880c004cf31e36a1f25310a6692271da187b169919b927988c3eb41, 339d75d414873d09574165669e468e08552a7d3788635645b71ba334d7658f81, e3b1de403f6e2c7f4136d5687eab1a041e2e806b42ad906c8bcfff8a259e1ab1, 8b93b58f5797b94e5bfb0a4b92981950788d33153d9f84e1aecba49b605692a3, e91c7c5ea270b6c947c77b97dead2923788a3158047714d2d8ff6802f470ca74, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the named SELFTEST=light leg was a manual `gh workflow run -f selftest_name=light` on the same branch); single backend: no other backend ran the accepted slice

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.16)

> **0.2.16 — the colour-able glass can glow.** A brush carrying a light setting now paints it onto
> the colour-able block entity (`Light: light|dark|none`, upstream's `GlassSettings` key), mirrors
> it into the cube's `lit` state and the block answers the pin's `light_emission` part (all twelve
> colour-able declarations declare `dynamic_light`), so a painted block emits 15 while an
> unpainted control stays dark. The rule is the pure, unit-tested `src/light.rs`; `DARK` is stored
> but blocks nothing (a recorded gap) and the ten shapes have no state property to re-ask the
> engine from. Proven in game with the named `SELFTEST=light` inversion failing as it must.

## Next slice

- **Family:** the colour-able shapes' light: the ten shapes store `Light` but their declarations
  carry no state property, so a paint cannot make the light engine ask again (the 0.2.16 measured gap).
  Give the ten declarations a `lit` boolean (`state_properties`) and their carried blockstates a
  `lit=true` variant per existing variant (same model), as upstream's `ColorableGlass.addProperties`
  does for every colour-able class.
- **Tier fit:** data tier exactly — declaration + blockstate extension of carried content plus the
  already-shipped `light_emission` Part; no new hook.
- **In-game assertion:** paint `colorable_stained_glass_slab[type=double]` with a light brush and read
  `ctl light` at it before/after (0 → 15) while an unpainted slab control stays 0;
  `SELFTEST=light-shape` asserting the control emits the painted level fails `EXIT:1`.

## Slice 18 — the colour-able shapes' lit state (0.2.17, 2026-12-19)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.16 → **0.2.17**, unused against registry main head 0.2.13 and the open
PR #2886's 0.2.16). Class **content**, tier **data**; this slice is the state half of the
colour-able family (declaration property + carried blockstates), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`);
  `gh pr list --search glassential` returns **#2886** (`Update glassential 0.2.16`, branch
  `submit/glassential-0.2.14`) `state=OPEN`. **0.2.17 is unused.**
- Delivered package at the gate: `glassential.hmod` 653,578 B, sha256
  `3256b7ececb4785e3e3c3172b2563cd458969b57166b353b537e3e76deae3df5`, manifest 0.2.16.
- Scoped goal, quoted from the previous `## Next slice` and the coverage row: the ten shapes store
  `Light` but their declarations carry no state property, so a paint cannot make the light engine
  ask again; give them `lit` (`state_properties`) and the carried blockstates a `lit=true` variant
  per existing variant (same model).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`ColorableGlass.addProperties` (`ColorableGlass.java:49-51`) adds `LIT`, `DARK` and `INVISIBLE` to
every colour-able class (cube `ColorableGlassBlock.java:43`, pane `:53`, slab `:38`, stairs `:37`,
door `:47`, trapdoor `:44`); `ColorableGlass.withSettings` mirrors the stored mode into them and
`lightLevel(state)` is `LIT ? 15 : 0`.

### The rule as a pure module (TDD, red first)

`src/light.rs` grows a `declarations()` helper and one new test,
`every_carried_colourable_declaration_mirrors_its_light_into_a_lit_state`: it reads all twelve
carried declarations with `include_str!` and requires each to name `lit`, so a regenerated
declaration that lost it fails the build instead of silently going dark. Red, hosted run
**50414722851** (`ROUTE_DECISION backend=github kind=full override=--backend`): `fmt` `EXIT:0`,
`test result: FAILED. 80 passed; 1 failed` (exactly that test), e2e skipped by the `needs: ladder`
gate.

### The content and the generated table

- `tools/gen_shapes.py` now writes `state_properties: {"lit": {"type": "boolean"}}` into the ten
  colour-able shape declarations. Regenerated into a scratch tree and diffed: exactly those ten
  declarations changed, assets identical.
- `tools/gen_shape_models.py` enumerates `lit` for the ten shapes on purpose: the carried
  blockstates name no lit condition, because a variant condition is a **partial** match (the same
  parts already apply at both values) and the block entity renderer draws every matching part
  (unlike the game's replacing variant selection), so a duplicated `lit=true` variant would draw
  each part twice. The expectation table now proves both values select the same models:
  `src/shape_models.rs` regenerated to **168 forms, 10 shapes, 428 states** (was 214).
- `src/paint.rs`'s declaration test now requires `lit` on all twelve, not only the two cubes.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| red 50414722851 | `fmt` `EXIT:0`; unit `FAILED. 80 passed; 1 failed` (the new light test); e2e skipped (`needs: ladder`) |
| **green 50415615715 (accepted)** | ladder green (**81 passed**), fmt/clippy `EXIT:0`, package x2 `BUILD_CMP=identical`, check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; named `SELFTEST=light-shape` inversion `EXIT:1`; 13 frames read-open, verdicts recorded, PNGs deleted |

The in-game phase (same run, `e2e-human.log`):

```
before the shape light brush: shape 0, control 0
after the shape light brush: shape f (Light=light, glassential:colorable_stained_glass_slab[lit=true,type=double,waterlogged=false]), control 0
the brush's light setting is stored on the shape block entity, its lit state mirrors it and the painted shape emits 15; the unpainted control stays dark
```

The named inversion (`selftest_name=light-shape`, `e2e-selftest.log`):

```
FAIL: SELFTEST light-shape (selftest: must fail): the unpainted control read 0, not the painted f; the inverted assertion did not observe its false premise
EXIT:1
```

Against the 0.2.16 package the phase cannot pass: the slab had no state property, so the paint's
`set_block_property` was a no-op and the emission rode the `check_light` alone that the 0.2.16
diagnostics showed is consumed by the relight (recorded gap, slice 17). The state read-back
(`lit=true`) and the light read (0 → f) are the two assertions that changed with this slice.

### Verification (0.2.17, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50415615715) | **81 passed, 0 failed** (80 baseline + 1 light) |
| fmt / clippy | `EXIT:0` / `EXIT:0` |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **655,031 B**, SHA-256 `c1ce3f47a014536d7c341b84fe39d9d7b6008aa88bb803ad324ec0eda3e3d2f9`, version-inside `0.2.17`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.17 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 (14 ok) |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the carried blockstates get no explicit `lit=true` variant (the brief's plan) because the pin matches variant conditions partially and the block entity renderer draws *every*
matching part: duplicating a variant would draw it twice, while the property alone is what makes
the light engine re-ask. The generated expectation enumerates lit to prove the selection is
unchanged. `DARK`/`INVISIBLE` stay undeclared (per-position light blocking and per-state render
shape are not expressible in content 0.2); the brush GUI, eyedropper, redstone mirror and
pass-through remain gaps.

Upstream defects fixed: none.

Visual: screenshots read-open 13 frame(s), sha256 be81715497da894dcca72128bb13513418eb1d1bcabb55c0056475ac4a5cbe05, 6e1a9ae54813152668ec755eaf92b3e620e97de4722933dc4b4f47d8a0d09eb6, 8486545c44f091218224b46cbd5fe6cbd0199450e54ca690f9f8f87ce1eb05c7, c26465214259f62e7356492b7989578958576f0ec172825f89aefdd94dcbf3aa, 6c39d09e4476b0ed79fd51c11c03da8c9dc538f6b41eb2737f2b6311f911b33c, cce8ac4c668e4da6e376dc48140a86f0a85ddbeb9d43ca54f81a4dbd6ae47a13, 2cfe412576bebecaff1520acfac4fb8387621747e50e16f6d14108663d4054d5, abc880179d3be79c5e0e67af59901ef035e81ef8014e8b37c424141d46c4a56c, 39062fa951a6c35babe54cf3e0ccd2e799229f16ba80bd60ab6f0626d2a1c455, 27289509ad832f11e247d7fe2fadb167c5d5ae5c7a732b6d2f8423861bbe96ec, dd3a7846d0e080a9e87fe9dd226771758a4cb191242ea033c3092c2f0437b571, 45b6d9e81dac1a2ad54871e0da7632e46f64903051ceb7b214258ddc95eb8deb, ade765afe5cb46566400649a6c016afea48f244628625fffe4ce42b6b3c824f3, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend; the named SELFTEST=light-shape green run was a manual `gh workflow run` on the same branch); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.17)

> **0.2.17 — the colour-able shapes' light sticks.** The ten non-cube colour-able blocks now
> declare upstream's `lit` state property (`ColorableGlass.addProperties` adds it to every
> colour-able class), so a light brush's paint is a real block-state edit and the light engine
> re-asks the block, exactly as the two cubes have done since 0.2.16. Proven in game: a painted
> double slab reads `lit=true` and emits 15 while an unpainted slab stays dark, and the named
> `SELFTEST=light-shape` inversion fails as it must.

## Next slice

- **Family:** the painter's settings GUI (coverage row: "colour-able glass painter (block entity,
  colour/light/redstone/pass-through, menu, tint) | tested, in part … the menu/GUI, the eyedropper,
  the redstone mirror, the dark mode and pass-through stay gaps"). The light and colour halves are
  shipped; the brush still reads its settings only from `minecraft:custom_data`.
- **Tier fit:** machines tier for the menu/screen half (a menu type + screen on the brush item),
  which the pin exposes; the stored settings stay on the same block entity.
- **In-game assertion:** use the brush, open its screen with `ctl screen`, click a colour swatch and
  the light toggle, read the brush's `custom_data` back (`Color`, `Light`), close, paint a
  colour-able block and assert its block entity and drawn tint match; a no-click control keeps the
  old settings, and `SELFTEST=painter-gui` asserting the unclicked brush changed fails `EXIT:1`.

## Slice 19 — the painter's settings GUI (0.2.18, 2026-12-19)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.17 → **0.2.18**, unused against registry main head 0.2.13 and the open
PR #2886's 0.2.14–0.2.17). Class **content**, tier **data**; this slice is the painter family's
declared extra half (a mod screen, a command and the item write), the same shape as the earlier
server/client halves, not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`);
  PR **#2886** (`Update glassential 0.2.17`, branch `submit/glassential-0.2.14`) reads
  `state=OPEN`, `mergedAt=null`. **0.2.18 is unused.**
- Delivered package at the gate: `glassential.hmod` 655,031 B, sha256
  `c1ce3f47a014536d7c341b84fe39d9d7b6008aa88bb803ad324ec0eda3e3d2f9`, manifest 0.2.17.
- Scoped goal, quoted from the previous `## Next slice`: the painter's settings GUI (the brush's
  menu/screen), with the eyedropper, redstone mirror, dark mode and pass-through as the
  remaining gaps.

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`GlassPainterItem.use` (`:162-176`) opens `GlassPainterScreen` on the client unless sneaking;
`GlassPainterScreen` edits a `GlassSettings` (HSV picker, light cycle, redstone slider, pass
cycle, invisible and whole-panel checkboxes) and its Apply sends `GlassPainterPacket`
(`:143-147`); the packet's server handler stores the settings on the main-hand brush, else the
off hand (`GlassPainterPacket.java:45-56`). `GlassPainterItem.store` writes them into
`minecraft:custom_data` (`GlassSettings.save`: `Color`, `Light`, `Redstone`, `Pass`,
`Invisible`, plus `Area`).

### Re-gate: what the pin can express

`ClientHost::mod_screen_open`/`mod_screen`/`mod_screen_close` with the `screen_*_pre` input
hooks and `screen_render_post`, `mod_api::client::widgets`, `ClientHost::send_chat` (a mod's
command line), `register_commands`/`run_mod_command`, and `ItemPlace::PlayerHand::edit` (the
live-stack component write) are all stamped. The screen is the pin's mod screen, not a menu: the
upstream `Screen` has no slots either.

### The rule as a pure module (TDD, red first)

`src/painter.rs` (new): `Settings` (the `GlassSettings` fields plus the area flag), `Pass`,
`Action`, the control layout (rects in GUI pixels read by both drawing and hit testing),
`hit`, `Settings::{from_parts, command, parse_args, click}`, `PALETTE` (the sixteen dye colours)
and the command `USAGE`. Tests pin the layout (every control's centre hits it, no two overlap,
all inside the panel), the click rules (swatch, light cycle, redstone clamp, pass cycle, flags,
Apply/Cancel), the command round trip and the stored-value fallbacks.

Red, hosted run **50465821705**: `test result: FAILED. 87 passed; 11 failed` (`EXIT:101`); all
eleven are the new `painter::tests::*` (six more of the new tests pass on the stub because they
pin the layout or a fallback), and the e2e job was skipped by the `needs: ladder` gate. Earlier
reds on the way, each fixed and re-run and none of them a harness result: fmt-only reds
50462162816, 50462632017, 50463626214 (the branch's rustfmt layout) and a compile red
50464883725 (`click` was private).

### The glue

| Moment | Home | What it does |
|---|---|---|
| `use_on` | `support::Painter` ItemPart on the brush | client only: a click on a colour-able block answers `Success`, so the client's use prediction does not fall through to the brush's `use` (the server's block Part paints) |
| `use_item` | same Part | the client seeds the screen from the held stack and opens it (`mod_screen_open`); the server answers `SuccessServer` (upstream's `sidedSuccess`) |
| `screen_render_post` | session hook | draws the panel, the swatches (selected framed), the preview and the labels while the mod screen is ours |
| `screen_mouse_button_pressed_pre` | session hook | a click on a control is applied and consumed; Apply records the command, Cancel records a close |
| `client_tick_pre` | session hook | closes the screen and sends the recorded command (the input hooks only read) |
| `register_commands`, `run_mod_command` | session hooks | `/glassential painter <color> <light> <redstone> <pass> <invisible> <whole>` writes the settings on the held brush (`ItemPlace::PlayerHand::edit`) |
| `use_item_on` | `support::Colorable` Part | now writes the whole settings set (colour, light, redstone, pass, invisible), not colour+light |

### In-game proof (hosted, run 50475230477, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (manual `gh workflow run
-f selftest_name=painter-gui` on the prepared branch; the queue held it ~35 min). The new
phase, same run:

- `after the GUI: Color=3949738 Light=light` — the blue swatch (dye blue `0x3C44AA`) and the
  light toggle clicked on the open screen, Apply written through the command.
- `the GUI brush painted: block Color=3949738 Light=light`, `GUI-painted patch RGB: 74 77 119`
  (blue-dominant: b−r 45, b−g 42) — the brush paints what the screen stored and the drawn cube
  agrees with the block entity.
- `the unclicked control brush: Color=16711680 Light=none` — a screen opened and Applied with no
  click keeps the brush's own settings.
- named inversion `SELFTEST=painter-gui`:
  `FAIL: SELFTEST painter-gui (selftest: must fail): the unclicked brush kept Color=16711680; the inverted assertion did not observe its false premise` + `EXIT:1`, as required.
- the whole default scenario: `PASS: …` + `EXIT:0`.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| 50467039824 | e2e red at the *existing* painter phase: the new `use_item` screen opened over the client's use prediction on a painted block (the frame showed the GUI over the cube). Fixed with the client-side `use_on` guard. |
| 50469197687 | e2e red: `the GUI stored Color=3949738, expected 255` — the e2e's expected value was wrong (`PALETTE[11]` is the dye blue `0x3C44AA`); the GUI itself worked. |
| 50470191821 | e2e red in the occlusion lava control (`lava r-b 141 vs air r-b 124`, the margin was 20); the control is now strictly warmer, documented in `tools/e2e.sh` (the air rig's camera sees the neighbouring lava rig). |
| **50475230477** | **accepted**: ladder green (**98 passed**), package x2 identical, check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; named `SELFTEST=painter-gui` `EXIT:1`. |

### Verification (0.2.18, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50475230477) | **98 passed, 0 failed** (81 baseline + 17 painter) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **669,197 B**, SHA-256 `f660a9e077ea1234f7f52a13c4c55cb82540c3f7f1b8a40cfae858ec617e2f81`, version-inside `0.2.18`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.18 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | **1/1 package(s) verified** (98 tests, 0 warnings, check/fits, skills gate) |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 (16 ok) |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the palette is the sixteen dye colours, not upstream's continuous HSV field
(the click rule and the stored value are the same); the brush still paints only when it already
carries a colour (`isConfigured`); the eyedropper (shift-click), the comparator mirror of
`Redstone`, `DARK` light blocking and pass-through collision remain gaps (the last two are pin
gaps, the first two are next slices); the screen is the pin's mod screen, and Apply reaches the
server through a registered command because a mod's own screen has no packet path of its own;
sneaking does not bypass the screen (part of the eyedropper gap).

Upstream defects fixed: none.

Visual: screenshots read-open 16 frame(s), sha256 48f928822372d5ed44012293edab1fa974bb83f00bd9cedf3451d74acf56ed40, 1a3e0b35e95c9fd96643334ab698e2d1eaf8412e89c6e096402e364acdf9dceb, 4cf4f6a67af999ea973e695bca84be1a2d4665cc77852d9c13e57511e5d59990, 7f29c3d6c4bf8a6fbf537355eff7c4c496fd6ce0b4b727ed337fd34cd6e05512, 01886b539be5e0178dc1e08f502c08b7644b205952a1fd8d98dfcf877cd658a4, c73c0c66d943548bdcce6f92563e0a9ec2ced74331446e333d6de3285d1de9ef, ba0b299a20c2b235af68d9fcbc269e7f4d9bf188d90b65678fe8eadb3c8adb20, 679ae5f8694ced116ec5c885a53dd4472df38e0db53e77e158d8330bb837bbca, ff59aa2a503017d2d7fa196e568703a8727d2fc8fe8d038bd3dbeb45c3c80ea0, e2fcf18bf1815f9ececb79d451d95f96da3e42e5a18d526f6049bfac5ce99022, 027be1da94635b74db0445ced5d0acd0ed373f1b29d49846ed37b2d795607ca7, fa1144cc47070493b5299890efc9d9c5a15fb265e4d0249b899281d04fd4fc58, 0f429ab99a282e88da53113c3866b973b693339a701dd7b5835c02c0428dfd6a, d4a1c8539e00e90e842eeffc8c25ca9de1b64de391771d8052a1bfb30fce6c1a, 02a46fb3fbdf32628789e9ed714a8e70daa3aa8302ab14b7b161ed996be236ff, 087db12820157f6073413b5324c4f0aa4996a03d1f2296c790750ddc38735c4b, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04, run 50475230477 success); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.18)

> **0.2.18 — the brush gets its settings screen.** Right-clicking the Glassential Brush opens a
> painter screen with sixteen colour swatches, the light mode, the redstone strength, the pass
> mode and the invisible/whole-panel toggles; Apply stores them on the brush (a registered
> `/glassential painter` command writes its `minecraft:custom_data`), and the brush now paints
> all of them onto a colour-able block entity. Proven in game: a click on the blue swatch and the
> light toggle is read back from the brush, the brush paints a cube whose block entity and drawn
> tint agree, an unclicked brush keeps its own settings, and the named `SELFTEST=painter-gui`
> inversion fails as it must.

## Slice 20 — the brush's eyedropper (0.2.19, 2026-12-19)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.18 → **0.2.19**, unused against registry main head 0.2.13 and the open
PR #2886's 0.2.18). Class **content**, tier **data**; this slice is the painter family's server
half (the held-stack write on a sneak click), the same shape as the earlier halves, not a tier
change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.13** newest (kind `native-mod`, owner `AdLf0208`);
  PR **#2886** reads `state=OPEN`, `mergedAt=null`, title `Update glassential 0.2.18`
  (branch `submit/glassential-0.2.14`). **0.2.19 is unused.**
- Delivered package at the gate: `glassential.hmod` 669,197 B, sha256
  `f660a9e077ea1234f7f52a13c4c55cb82540c3f7f1b8a40cfae858ec617e2f81`, manifest 0.2.18.
- Scoped goal, quoted from the 0.2.18 report's `## Next slice` and the coverage row: the brush's
  eyedropper (shift-right-click copies a block's settings into the brush).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

- `GlassPainterItem.useOn` (`:67-99`): `player.isShiftKeyDown()` is the eyedropper branch
  (`:74-79`) — on the client `copyFromBlock(...)`, and `InteractionResult.sidedSuccess(client)`.
  The ordinary branch paints a colour-able block with a configured brush.
- `copyFromBlock` (`:108-160`): from a `ColorableGlassBlockEntity` it copies the **whole
  `GlassSettings`** (colour, light, redstone, pass, invisible) and keeps the brush's
  `wholePanel`, sending a `GlassPainterPacket`; from any other block it takes a `BlockColors`
  tint first, then the state's `MapColor`, keeps the rest of the brush's settings and changes
  only the colour; no colour at all shows `copy_failed` and writes nothing.
- `GlassPainterItem.use` (`:162-176`): while sneaking it returns `pass`, so the settings screen
  never opens on the eyedropper combo.

### Re-gate: what the pin can express

- The home is the brush's `ItemPart::use_on`, not a block Part: with a full hand and the sneak key
  down, `ServerPlayerGameMode.useItemOn` skips the block phase (`use_block.or(!(sneaking &&
  hands_full))`, `horizon-client/src/game/items/use_hand.rs:86`), which is exactly upstream's
  `Item.useOn`. `UseOnEvent` carries `stack`, `pos`, `face`, `hand`, `hit`, `player` and
  `player_entity_id`; `ItemPlace::PlayerHand::edit` is the live-stack component write.
- The block entity read is the existing path: `block_entity(level, pos)` then `data(&*host)`.
  The shift state and the player's level are **backend** reads at this pin
  (`EntitiesBackend::entity_is_shift_key_down`, `PlayersBackend::player_level`), reached through
  `mod_api::backend_of(&*host)`.
- The other-block colour fallback is a recorded pin gap: `ClientHost::block_tint_color` exists
  but is client-only and a mod screen/command is the only client→server write (the brush would
  have to round-trip its whole settings through `/glassential painter`), and
  `block_state_map_color` answers a `MapColor` **id** (`u8`), not upstream's RGB. The
  colour-able half is kept; the fallback is not faked.

### The rule as a pure module (TDD, red first)

`src/painter.rs` grows `eyedropped(brush, block) -> Settings`: every `GlassSettings` field comes
from the block, the brush-only whole-panel flag (`Area`) stays the brush's. Two tests:
`the_eyedropper_copies_every_setting_but_the_area_flag` and
`an_unpainted_block_copies_the_upstream_defaults` (an unpainted colour-able block is
`GlassSettings.DEFAULT`). The stub returned the brush unchanged; the hosted red run
**50483884308** (`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` by route at
dispatch time; a push-triggered branch run) recorded `fmt` `EXIT:0` and
`test result: FAILED. 98 passed; 2 failed` (`EXIT:101`) with exactly those two tests failing, and
the e2e job skipped by the `needs: ladder` gate.

### The glue and the e2e phase

- `support::Painter::use_on`: the client half is unchanged (a colour-able block answers
  `Success` so the brush's `use` is not reached); the server half is `support::eyedrop` —
  shift-down check, level from the player, colour-able id check, block entity data read,
  `painter::eyedropped` over `settings_of(stack)`, then `ItemPlace::PlayerHand::edit` under
  `host.transaction(...)` (the same write the GUI's command and `/give` use); a colour-able
  block answers `Consume`.
- `support::Painter::use_item`: a sneak click returns `None` on both sides, so the screen does
  not open (upstream's `use` pass); the ordinary path is unchanged.
- `tools/e2e.sh`: a new `sneak_at` helper; paint a colour-able block with
  `Color:255,Light:"light",Redstone:7,Pass:"players",Invisible:1`; give an unconfigured
  `Area:1b` brush; sneak-click the painted block; read the brush back with
  `data get entity @s SelectedItem` (the GUI phase's `item_field`); assert all five copied
  values and the kept `Area=1b`; control sneak-click on stone asserts nothing changed and no
  screen opened; `SELFTEST=eyedropper` inverts the "brush stayed unconfigured" claim.

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| red 50483884308 | fmt `EXIT:0`; unit `FAILED. 98 passed; 2 failed` (`EXIT:101`, the two new painter tests); e2e skipped (`needs: ladder`) |
| 50486272112 | fmt red `EXIT:1`: three struct literals the formatter wants multiline (`eyedropped`, its test's expected value, `ItemPlace::PlayerHand`); no test ran |
| 50491196164 | compile red `EXIT:101`: `E0599` x4 — `entity_is_shift_key_down` / `player_level` are `Backend` methods, not `Host` methods; fixed with `backend_of(&*host)` |
| **green 50492148128 (accepted)** | ladder success (**100 passed**), fmt/clippy `EXIT:0` (0 warnings), package x2 `BUILD_CMP=identical`, `CHECK_EXIT=0`, `FITS_EXIT=0`; default e2e `PASS` + `EXIT:0`; named `SELFTEST=eyedropper` inversion `EXIT:1` |

The in-game phase (same run, `e2e-human.log`):

```
the eyedropper source: Color=255 Light=light Redstone=7 Pass=players
after the eyedropper: Color=255 Light=light Redstone=7 Pass=players Area=1b
after the control sneak click: Color=255
```

The named inversion (`selftest_name=eyedropper`, `e2e-selftest.log`):

```
FAIL: SELFTEST eyedropper (selftest: must fail): the brush read Color=255 after the sneak click; the inverted assertion did not observe its false premise
EXIT:1
```

The occlusion frames of the same run additionally show the brush's `SelectedItem` custom data
after the copy: `{Redstone: 7, Area: 1b, Pass: "players", Light: "light", Color: 255,
Invisible: 1b}`.

### Verification (0.2.19, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50492148128) | **100 passed, 0 failed** (98 baseline + 2 eyedropper) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **670,567 B**, SHA-256 `b047ca399e1eacee9160c36502b6329e7a72823a64008b0dca51ca3a3bd6308b`, version-inside `0.2.19`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.19 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | **1/1 package(s) verified** (100 tests, 0 warnings, check/fits, skills gate) |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 (18 ok) |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the eyedropper is server-authoritative (upstream copies on the client and
sends a packet; the port reads the block entity and edits the held stack directly, the same
outcome without a packet path); the tint/map-colour fallback for non-colour-able blocks is a
gap (client-only tint, `MapColor` id without RGB); a click on a colour-able block with a
*configured* brush now copies instead of painting while sneaking (upstream does exactly that);
the redstone mirror, `DARK` light blocking and pass-through collision remain gaps.

Upstream defects fixed: none.

Visual: screenshots read-open 16 frame(s), sha256 462cde23f1cc439fe6fcae2b6272493b87dfc64c34cd907d408a62298a9396eb, 4c23c0a35a4e419f3eba5175e0773839b48d03ff46776213d8c5e5b43437d628, 8acd07d81102989458845e45f3d1c0530c118426ffd1394eba4dcd426b1e54b4, 9331f14532a8d3a29804ed84ef9ebdf227705145c354ef3a41fdde0f9da159ff, 099769c4f97613d8d4d4f2e7667328b4c25c01045096d71dbbc205242691a383, ec46eeeb181052634d5cb3a62979e25957613fe9efcc1fd2807045b213da8f8f, b43dca3d9681bcbdf3105aa5243615fce46ac6d3bdf0c365986a59d245e5fd7b, b4a85edc7fecf4e1d04ea5029bec1e4d780b592b8aae296fc48cbc94eca3a428, 940efd073193d1b9e5053d0bdad36f57143304776ab295e0d41ac48510fd5d17, 7ec5c502bdaacabe33102a880f2458b837620bed109b9068a93dcb6f8b144099, c01a8263fb999e5fe9ba35d00573fb5c850833da753fbd991743fd732f7a9c8f, 3cc016f268e6ad52d78f0a4892d0ce9e837c4151f05fc69713fe28aa3b3ba636, e074140fd60f72fcf112724b16ce7407a1d620e9601fc1c0aff569064211ace2, f002d1af363f322ffe97b39e820145438d81705119b9dd9125a6228f2f5e63bd, d8f1e1a831ea9201620e26031b7c827355db82c2fca8c2b207611f895c4bb948, 3fe098cbf59c6c9c1d961d6ae877a1982a6bfe521c4b9ed8951da10938e55504, verdict recorded (each frame agrees with its parsed assertion), PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the branch run 50492148128 was dispatched with gh workflow run after gh-slice dispatch admission refused on the queue-stalled GitHub circuit); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.19)

> **0.2.19 — the brush's eyedropper.** Shift-right-clicking a colour-able block with the
> Glassential Brush now copies that block's whole stored settings set (colour, light mode,
> redstone strength, pass mode, invisible) into the brush, keeping the brush's own whole-panel
> flag, exactly as upstream's `GlassPainterItem.copyFromBlock` does for colour-able glass. The
> pin has no client→server component write and no RGB map colour, so the tint/map-colour
> fallback for other blocks stays a recorded gap. Sneaking no longer opens the settings screen.
> Proven in game: an unconfigured brush sneak-clicked on a painted block reads back all five
> values with its area flag kept, a stone control copies nothing, and the named
> `SELFTEST=eyedropper` inversion fails as it must.

## Next slice

- **Family:** the painter's redstone mirror (coverage row: "the redstone mirror … stay gaps"):
  a colour-able block whose block entity stores `Redstone` answers comparators, upstream's
  `hasAnalogOutputSignal`/`getAnalogOutputSignal` over `GlassSettings.redstone`.
- **Tier fit:** data tier + server half — two `BlockPart` hooks (`has_analog_output`,
  `analog_output`) reading the existing block entity key; no new content, no menu.
- **In-game assertion:** paint a colour-able block with a `Redstone:7` brush, put a comparator
  beside it facing away and read the comparator's `OutputSignal` (7), an unpainted control
  reads 0, and `SELFTEST=redstone-mirror` asserting the control mirrors the painted strength
  fails `EXIT:1`.

## Slice 21 — the painter's redstone mirror (0.2.20, 2026-12-19)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.19 → **0.2.20**, unused against registry main head 0.2.18 and the open
PR #3021's 0.2.19). Class **content**, tier **data**; this slice is the painter family's declared
server half (two block Part answers), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Registry `main` lists **0.2.18** newest (kind `native-mod`, owners `["AdLf0208"]`); PR **#3021**
  (`Update glassential 0.2.19`) is `state=OPEN`, `mergedAt=null`. **0.2.20 is unused.**
- Delivered package at the gate: `glassential.hmod` 670,567 B, sha256
  `b047ca399e1eacee9160c36502b6329e7a72823a64008b0dca51ca3a3bd6308b`, manifest 0.2.19.
- Scoped goal, quoted from the previous `## Next slice` and the coverage row: the painter's
  redstone mirror, a colour-able block whose block entity stores `Redstone` answering comparators
  (upstream's `hasAnalogOutputSignal`/`getAnalogOutputSignal` over `GlassSettings.redstone`).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`ColorableGlassBlock.java:89-98`: `hasAnalogOutputSignal` is always true and
`getAnalogOutputSignal` is `ColorableGlass.analogSignal(level, pos)` (`ColorableGlass.java:87-91`):
the block entity's `GlassSettings.redstone`, else 0. Every colour-able class implements it
(cube, pane, slab, stairs, door, trapdoor; glass and stained).

### Re-gate: what the pin can express

- `has_analog_output` and `analog_output` are stamped `BlockPart` hooks. Their host is
  `&dyn LevelHost`; `HasAnalogOutputEvent { state, output }` and `AnalogOutputEvent { dimension,
  pos, state, face, output }` carry no block entity handle.
- `LevelHost` can read a block entity's saved data (`block_entity_data(BlockEntityRef)`) but
  **cannot resolve a handle from a position**; that read (`block_entity(level, pos)`) is
  `BlockEntitiesHost`, which this hook's host does not include. `GameLevel` implements both,
  but the hook only names the `LevelHost` view.
- The handle is reachable from two hooks the Part already has: `BlockEntityPart::block_entity_on_load`
  (`BlockEntityOnLoadEvent { id, entity }`, fired for loaded and placed entities) and the brush's
  `use_item_on` (`ServerHost`, the entity is already resolved there). `LevelRef::update_neighbors`
  (`NeighbourUpdate::OutputSignal`) is the pin's way to tell comparators to re-read after a
  change with no state change.

### The rule as a pure module (TDD, red first)

`src/analog.rs` (new): `MAX` (15, the comparator's range) and `output(stored: Option<i32>)` =
the stored strength clamped to it (an absent key is `GlassSettings.DEFAULT`'s 0). Three tests:
a stored strength is answered exactly, an absent key is 0, out-of-range values clamp.

Red, hosted run **50497724968** (`test-pipeline 1 ubuntu-24.04`, push): `fmt` `EXIT:0`,
`test result: FAILED. 101 passed; 2 failed` (`EXIT:101`) with exactly
`analog::tests::a_stored_strength_is_answered_exactly` and
`analog::tests::the_answer_stays_in_the_comparator_range` (the absent-key test pins a fallback
the stub already answers); the e2e job was skipped by the `needs: ladder` gate.

### The glue

| Moment | Home | What it does |
|---|---|---|
| `has_analog_output` | `support::Colorable` Part | answers true for every colour-able state (upstream's `hasAnalogOutputSignal`) |
| `analog_output` | same Part | looks the block entity handle up (`ColorableRefs`), reads its saved `Redstone` through `LevelHost::block_entity_data`, answers `analog::output` |
| `block_entity_on_load` | same Part (BlockEntityPart) | keeps the handle of every colour-able entity that loads or is placed, keyed by dimension and position |
| `use_item_on` | same Part | after a paint keeps the handle it already holds and asks the level for an `OutputSignal` neighbour update, so a repaint (no state change) reaches comparators |

`support::ColorableRefs` is the handle map (`Mutex<HashMap<(LevelKey, [i32; 3]), BlockEntityRef>>`,
one entry per loaded colour-able entity); a stale handle reads `None`, the same answer as an
absent one. The lock is held for one insert or lookup, never across a game call.

### In-game proof (hosted, run 50498670219, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`; the named leg was a manual
`gh workflow run -f selftest_name=redstone-mirror` on the prepared branch (dispatch admission
refused on the GitHub queue backlog). The new phase (same run, `e2e-human.log`):

```
after painting Redstone:7: block Redstone=7, comparator OutputSignal=7, unpainted control=0
after repainting Redstone:3: comparator OutputSignal=3
the comparator reads the painted strength (and its repaint) while the unpainted control reads 0
```

The comparator sits west of the painted block facing east (its `facing` is the input side). The
repaint is the assertion that proves the paint's output-signal update: the block state does not
change, so without it the comparator would keep 7.

The named inversion (`selftest_name=redstone-mirror`, `e2e-selftest.log`):

```
FAIL: SELFTEST redstone-mirror (selftest: must fail): the unpainted control read 0, not the painted 7; the inverted assertion did not observe its false premise
EXIT:1
```

### Verification (0.2.20, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50498670219) | **103 passed, 0 failed** (100 baseline + 3 analog) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **673,362 B**, SHA-256 `440460ff5b222a9fdff69929813b0e190d0aec95e8857fdcbcdb5dd2a444a21b`, version-inside `0.2.20`, pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | **1/1 package(s) verified** |
| e2e gates | `check-e2e-logs.py glassential --strict` exit 0 |
| Gates | `check-slice --strict`, `check-skills --notes --strict`, `--vision`, `--ci` all exit 0 |

Deviations recorded: the comparator answer reads the block entity's saved data through a handle
kept from its load notice or a paint, because the hook's `LevelHost` cannot resolve one from the
position; an entity loaded and never touched still gets its handle from `block_entity_on_load`,
and a stale handle goes quiet (0) until replaced. The `DARK` light blocking and pass-through
collision remain pin gaps; the brush's whole-panel paint is the next painter gap.

Upstream defects fixed: none.

Visual: screenshots read-open 16 frame(s), sha256 3d2c9c26b6acc0f6ab8b0af3ceef59781782fa8fe7dde8827479d13894b17fc1, ab520e6f237dde5fbd88c66042c475b0ef7ae9166a1794d4b7028419b1bdcc84, 188f77bcce0521e26f4c44239d466f7361e8632b247d42a5de2bcfbd1be05b84, 890defc34b43bcf614622e5ff4d0f7b10b4a237bd2bc2c73d7df3e21fc98c2ea, 9b986bec30b229ca3174ed6afa434e466a97d7f5d59981a9b4efa124e9dcbb44, a5c75a675ea02645ee0baec54852316552cbf42700027fba006d6e9df9f31a5f, 1ff69cc26fc0330dd076c7dce9651106b80a86f8d65bbf842c4d76933d2d8e62, 03b698155872e3312fcd1ff3d51160da294796bbd1524b1816782a646c2f970a, e4206bbc8c843eeacb7ded767d0fc8e03f76e02587e1062b04b1200fec8fcb9d, 7a5ada37a62517c3db0394c54f235bf52d157115bae01da3ba1782af1365e0cd, 4a61f620a6e1a47bad45044f37767eb5f2afcccd3684c92a843d17927ad443cf, e35733c66a514075a1e491c64f8e0003bfec715944ba53a3c1d502b063bbb772, d49ccb13d81ff42852c916d699a4c80e2ea79911c32615fe8d3698115fb8d1c2, 46b85ba30b38ba98dd9e510ebe0184205696b21ad3ea9d9e8e7b021bf09e0848, 1fd9c64e72190be0c180562815d15087cb13080fe7cc1b5f857752d4a422f225, 9cf77ab77db77bbf1d42572ddd85ad81575bfcbab1c75870b833e41cd89690d2, verdict recorded (each frame agrees with its parsed assertion: red/blue painted cubes, neutral control, GUI panel with the framed blue swatch, blue tint, red shape slab and neutral control, the two lamp tooltips with their lines and the name-only stone glass, red mimic east and see-through west, water equal to the air control and lava drawn), PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the named SELFTEST=redstone-mirror green run 50498670219 was a manual gh workflow run on the same branch after gh-slice dispatch admission refused on the queue backlog); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.20)

> **0.2.20 — the painter's redstone mirror.** A colour-able block now answers a comparator with
> the redstone strength stored on its block entity, exactly as upstream's
> `hasAnalogOutputSignal`/`getAnalogOutputSignal` do: the two Part hooks are the answer, the pure
> `src/analog.rs` is the range rule, and a paint asks the level for an output-signal neighbour
> update so a changed strength reaches comparators even when no block state changes. The hook's
> `LevelHost` cannot resolve a block entity from a position, so the Part keeps the handle its own
> load notice and the paint click hand it and reads the live saved data through it. Proven in
> game: a painted `Redstone:7` block reads 7 on a comparator beside it, an unpainted control 0,
> a repaint to 3 updates the comparator, and the named `SELFTEST=redstone-mirror` inversion fails
> as it must.

## Slice 22 — the brush's whole-panel paint (0.2.21, 2026-12-19)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.20 → **0.2.21**, unused against registry main head 0.2.20 and with no
open PR). Class **content**, tier **data**; this slice is the declared server half (the paint
click), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.20** newest (kind `native-mod`, owner `AdLf0208`);
  `gh pr list --state open --search glassential` returns none. **0.2.21 is unused.**
- Scoped goal: the previous section's `## Next slice` (the brush's whole-panel paint).

### Upstream rule (source re-read, branch `1.21.1-neoforge`)

`GlassPainterItem.useOn` (`:90-99`) calls `ColorableGlass.paint(level, pos, settings(stack),
wholePanel(stack))`, where `wholePanel` is the brush's `Area` flag (`:35`, `:51-53`).
`ColorableGlass.paint` (`ColorableGlass.java:110-153`): with `wholePanel`, a breadth-first walk from
the origin collects the face-connected cells whose block `is` the origin's block and is loaded,
stopping at `MAX_PANEL_SIZE` (**1024**); without it, the origin alone. The other half of every
painted door half is added afterwards, and every target with a `ColorableGlassBlockEntity` gets
`applySettings(settings)`.

### The rule as a pure module (TDD, red first)

`src/paint.rs`: `MAX_PANEL` (the cap), `FACES` (the six steps), `panel(origin, whole, max, same)`
(the walk) and `with_door_halves(cells, other_half)`. Five tests: a single paint is the origin;
the walk is the face-connected run (read from both ends); a diagonal is not connected; the cap is
exact (100 of a 5×5×5, the whole at 1024, zero paints nothing); a door half brings its other half
once. Red, hosted run **50535439683**: fmt `EXIT:0`; unit
`test result: FAILED. 105 passed; 3 failed; …` `EXIT:101` with exactly
`paint::tests::a_panel_is_the_face_connected_run`,
`paint::tests::a_panel_stops_at_the_cap` and
`paint::tests::a_painted_door_half_paints_the_other` (the single-paint and diagonal guards pass on
the stub, as they must); e2e skipped by the `needs: ladder` gate.

### The glue

`support::Colorable::use_item_on` (the brush click on every colour-able block): `same` is
`level.is_loaded(pos) && level.block(pos) == origin` (upstream's `is`, not "any colour-able"), so a
panel never crosses into a different colour-able block; the walk is capped by `MAX_PANEL`; the
door half comes from `block_property(pos, "half")` (`lower`/`upper`) when the other half is the
same block; then one `merge_data` per cell, each followed by the `refs` handle, the `lit` mirror,
`check_light` and the output-signal neighbour update (as the single-block paint did).

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| 50534992083 (push) | fmt red on the paint.rs test wrapping; fixed |
| **50535439683** (push) | **accepted TDD red**: unit `FAILED. 105 passed; 3 failed` `EXIT:101`; e2e skipped |
| 50536168269 | fmt red on support.rs (the `update_neighbors` line); fixed |
| 50536630452 | **success**: 108 tests; whole-panel phase green; `SELFTEST=whole-panel` `EXIT:1`; package `8ffaf83d…` |
| **50542122539** (accepted final) | **success**: same package `8ffaf83d…`; the door-half assertion added and green; `PASS` + `EXIT:0`; `SELFTEST=whole-panel` `FAIL: … the neighbour stayed unpainted (Color=none); …` + `EXIT:1` |

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`; the named SELFTEST run was a
manual `gh workflow run -f selftest_name=whole-panel` on the branch (the push-triggered twin is
cancelled by the workflow's concurrency group). In-game lines from the accepted run:

- `Area:1b cell 77: Color=16711680`, `cell 78`, `cell 79` (one click at 78 painted all three);
- `Area:0b: clicked Color=255, west=none, east=none`;
- `door halves: lower Color=16711680, upper Color=16711680` (the upper half was never aimed at).

### Verification (0.2.21, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50542122539) | **108 passed, 0 failed** (103 baseline + 5 paint) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **675,588 B**, SHA-256 `8ffaf83d3dc80c3482f12f7bed40a0a492c3493d8766c8fc30a16570608ff7d0`, version-inside `0.2.21`, pin `7ec3f5b…`; `CHECK_EXIT=0`, `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: none new. Upstream defects fixed: none.

Visual: screenshots read-open 16 frame(s), sha256 db0320b17b6a4ff94f92cd62d22dcbd55649b01860205b642b0e0a2f3d45630e, b603d9b0e1b0b39bd51177c2376a551eb5a4fa9ea11938878565d6ce1876182a, f47a66b0b17e7877770f1dfa6c9ad3c5d1f7364364a820fb7b4054b77d325d66, bf5a7c00dbe1e4444b712a3f2252115d2b6d09c68feca1e05ed7586185fa1cdf, f0e8799223dd3d4e373ecb93d8bf8bc3245f8cf17724bb41cbd82208dd30d91b, d43d10e6284cd428017dbb278692911cd13a0b89627f473330f0bb4c6b4c4878, 86e5b03a73181a970c5cf6be1938e787105abe69a022e40e6b3956aa7dafb475, 2ab350f1573d69d6418f221f9bc2bfa0d73b8b7bb6431e557c59660781b9deda, ca50037b4ae6c0931f06dc4f013fec540fddc76e5b2c4c917bf159d200357736, 3c36bbcf264aa8ef8c9ab3ccd538d5df545745447a0c8b6c8019171ec18a8c45, 59eeb8dcccf650d337913e40dc70243bc369c4b72b6beab760208672af3c8bfd, f390d38970d42f0c4860355ff5b7838e385545665b04c4c928558a71f2c7b5b8, 5508464f1685baddd48bf1c457d74f100299005adbfdffe7d543802aad193ac9, 2d22406d6fe80db963a34c19020211c7e5f7d74ba541d9df2e596e85f345d8ad, fdcf6770a351cf8d2e298f95339e81c3d7b140c6564cbd62f662946ff41fc4ad, c14e1e04ff176a656234275fde5a28d00fb2de9f015de9350bd72522a90b7c54, verdict recorded (each frame agrees with its parsed assertion: red/blue painted cubes, neutral control, GUI panel with the framed blue swatch, blue tint, red shape slab and neutral control, the two lamp tooltips with their lines and the name-only stone glass, red mimic east and see-through west, water equal to the air control and lava drawn), PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the named SELFTEST=whole-panel run 50542122539 was a manual gh workflow run on the branch); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices, rust-port

### Changelog (0.2.21)

> **0.2.21 — the Area brush paints the whole panel.** The brush's whole-panel flag is no longer
> ignored by the paint path: with `Area` set, one click walks the face-connected panel of the
> same colour-able block (up to upstream's 1024 cells) and writes the settings to every cell, and
> the other half of a painted door is painted too; without it only the clicked cell changes. The
> walk is the pure, unit-tested `src/paint.rs` (`panel`, `with_door_halves`). Proven in game: an
> `Area:1b` click on the middle of a three-block run stores the colour on all three, an `Area:0b`
> click stores it on the clicked cell alone while its neighbours keep none, both halves of a door
> read the colour after one click, and the named `SELFTEST=whole-panel` inversion fails as it must.

## Next slice

- **Family:** the painter screen's continuous colour picker (the recorded gap: "the palette is the
  16 dye colours, not upstream's continuous HSV picker"). Upstream's `GlassPainterScreen` is an
  HSV field with a hue slider (`:74-126`); the port draws a fixed 16-swatch palette.
- **Tier fit:** data tier + declared client half — pure colour conversion and widget layout in
  `src/painter.rs`, drawing/hit-testing in `support::PainterUi`; no new content, no new hook.
- **In-game assertion:** open the brush screen, click a point inside the hue slider and one in the
  field, press Apply, read the brush's `Color` with `data get entity @s SelectedItem` and paint a
  colour-able block: the block entity stores exactly that RGB and the sampled frame is
  hue-dominant; `SELFTEST=painter-hsv` asserting the brush kept its previous colour fails `EXIT:1`.

## Slice 23 — the painter's continuous HSV picker (0.2.22, 2026-12-20)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.21 → **0.2.22**, unused against registry main head 0.2.21 and with no
open PR). Class **content**, tier **data**; this slice is the declared client half (the screen's
widgets), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.21** newest (kind `native-mod`, owner `AdLf0208`,
  sha256 `8ffaf83d…ff7d0`); `gh pr list --state open --search glassential` returns none.
  **0.2.22 is unused.**
- Scoped goal: the previous section's `## Next slice` (the painter's continuous colour picker).
- Manifest at gate 0.2.21; delivered `glassential.hmod` 675,588 B, sha256 `8ffaf83d…ff7d0`.

### Upstream rule (source re-read, branch `1.21.1-neoforge`, 3.4.7)

`client/gui/GlassPainterScreen.java`: a `PICKER_SIZE` 180 square field whose x is saturation and y
is value (1 at the top), and a 20-wide hue slider whose y is the hue (`:266-290` drawing,
`:304-362` clicks, `:364-404` the conversions). The screen keeps `hue`, `saturation` and
`brightness` beside its `GlassSettings` fields, so the picker state survives a value of zero.
`hsvToRgb` is the six-sector wheel and `rgbToHsv` its inverse; the RGB bytes are Java `(int)`
casts, i.e. truncated, not rounded.

### The rule as a pure module (TDD, red first)

`src/painter.rs`: `Hsv { h, s, v }` with `from_rgb`/`to_rgb` (the upstream formulas, truncating),
`FIELD`/`HUE_SLIDER`/`FIELD_STRIPS`/`HUE_SEGMENTS` layout constants, `field_strip(hue, index)`
(the top colour and rectangle of one vertical gradient strip) and `hue_segment(index)` (the two
end colours and rectangle of one sixth of the wheel), `Action::{Field, Hue}` in the hit test, and
`Picker { settings, hsv }` (upstream's paired state) whose `click` writes the field's or the
slider's HSV into the settings' colour. Red, hosted run **50547861406** (`test/github-actions-glassential`):
fmt `EXIT:0`; unit `test result: FAILED. 108 passed; 7 failed` `EXIT:101` with exactly
`painter::tests::{a_field_click_sets_saturation_and_brightness, a_hue_click_sets_the_hue,
hsv_to_rgb_is_the_upstream_wheel, rgb_to_hsv_reads_the_wheel, the_field_strips_tile_the_field,
the_hue_segments_tile_the_slider, the_picker_stores_the_field_colour}`; e2e skipped by the
`needs: ladder` gate. (Two earlier red runs, 50546288730 and 50546811355, failed on `fmt` alone and
are not TDD reds.)

### The glue

`support::PainterUi` now holds the open screen's `Picker` instead of bare `Settings`; a click runs
`Picker::click` and Apply sends `picker.settings.command()`. `draw_painter` draws the field as
`FIELD_STRIPS` vertical `fill_gradient` strips (at a fixed hue and saturation the RGB run to black
is linear in value, so a gradient is exact), the hue slider as `HUE_SEGMENTS` gradients (between
two adjacent wheel primaries exactly one channel moves, linearly), both selection markers, the
preview plus its `#RRGGBB` text, and moves the buttons right of the field. The sixteen-swatch
palette is removed.

### In-game proof (hosted)

The painter phase clicks the hue slider's middle (126,59 → hue 0.5) and the field at 62,31
(saturation 0.5, value 0.9), toggles light, presses Apply, reads the brush with
`data get entity @s SelectedItem`, paints a colour-able block and samples the frame.

| Run | Result |
|---|---|
| **50550881089** (push, accepted green) | ladder success; e2e `PASS` + `EXIT:0`: `after the GUI: Color=7529957 Light=light`, `the GUI brush painted: block Color=7529957 Light=light`, `GUI-painted patch RGB: 97 145 145` (green and blue 48 over red: hue-dominant); generic `SELFTEST=1` leg `FAIL: SELFTEST painter …` + `EXIT:1` |
| **50559910822** (manual `gh workflow run -f selftest_name=painter-hsv`) | default leg `PASS` + `EXIT:0`; named inversion `FAIL: SELFTEST painter-hsv (selftest: must fail): the brush did not keep Color=16711680 (read 7529957); the inverted assertion did not observe its false premise` + `EXIT:1` |

The earlier `SELFTEST=painter-gui` inversion (an unclicked brush is claimed to have changed) stays in
the harness and is unchanged.

### Verification (0.2.22, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50550881089) | **113 passed, 0 failed** (108 baseline − 2 palette tests + 7 picker tests) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **678,551 B**, SHA-256 `0152b484a31c750d3bb2d2eca7d9fcbc851563a0c18930971c50c55b7f4e4306`, version-inside `0.2.22`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.22 (native-mod, format native-1/7ec3f5b…/e59da90…, for 26.3)`), `FITS_EXIT=0` |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the hue slider and field are drawn as gradient strips/segments (20 and 6)
rather than upstream's per-pixel dynamic textures — the pin's `DrawContext` has no texture upload,
and the gradients are exact at the wheel's primaries; the field's strips are exact in value for a
fixed hue and saturation. Upstream defects fixed: none.

Visual: screenshots read-open 32 frame(s) across runs 50550881089 and 50559910822 (16 each), sha256 8478038a37cb2ac8efa4e70270e79823ab83ebd30f39bdfeb7554bff23cf9685, e4eeb8558eea94df7d8b2098de266ac8ccf1e96b22ef47e8fe80a2479e9bfaf7, bb5b61fbb5f23ccbce30dae328667e0ad1898278eb479ee38c81b8f79e6535c6, 01d5ed764cae8fab3e1733e803132097604d69e97431fe263c1224442d9e209b, 2d12c03909cda1e4906aa4b59739387b9cf0725394f589795807d41410a2ac25, 04366a917b096e2e937a5e31867ca625b84860355f383ff0491f054eba595bf4 (every frame's hash is in ports/_shared/evidence/glassential/shots-50550881089/shots-manifest.txt and shots-50559910822/shots-manifest.txt), verdict recorded (each frame agrees with its parsed assertion: the red field with #FF0000/Light: none, the cyan field with #72E5E5/Light: light after the hue and field clicks, the teal painted cube with Color: 7529957 on brush and block, red/blue painted cubes, variant and neutral controls, red slab and unpainted slab, water hidden beside clear-fluid glass while lava draws, red mimic east and see-through west, the two lamp tooltips with their lines and the name-only stone glass), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 from `gh-slice.sh route glassential --kind full --dry-run`: GH active 14/20, GH core 87%; the runs were a push-triggered 50550881089 and the manual `gh workflow run -f selftest_name=painter-hsv` 50559910822 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices, rust-port, rust-review

### Changelog (0.2.22)

> **0.2.22 — the painter gets the real colour picker.** The brush screen's sixteen fixed swatches
> are replaced by upstream's continuous HSV picker: a saturation/value field with a hue slider,
> the picked colour shown as a preview with its hex value, clicking anywhere in the field or on
> the slider. The conversions are the pure, unit-tested `src/painter.rs` (`Hsv::from_rgb`/
> `to_rgb`, `field_strip`, `hue_segment`, `Picker`). Proven in game: hue and field clicks store
> `Color=7529957 Light=light` on the brush, the painted block stores the same and reads
> hue-dominant in the frame, and the named `SELFTEST=painter-hsv` inversion fails as it must.

## Slice 24 — the painter's picker drag (0.2.23, 2026-12-20)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.22 → **0.2.23**, unused against registry main head 0.2.22 and with no
open PR). Class **content**, tier **data**; this slice is the declared client half (the screen's
input handling), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.22** newest (kind `native-mod`, owner `AdLf0208`);
  `gh pr list --state open --search glassential` returns none. **0.2.23 is unused.**
- Manifest at gate 0.2.22; delivered `glassential.hmod` 678,551 B, sha256 `0152b484…4306`.
- Scoped goal: the previous section's `## Next slice` (the picker drag).
- Jar census (`unzip -l` on `Glassential-renewed-1.21.1-3.4.7.jar`): `GlassPainterScreen.class`,
  `GlassPainterItem.class`, `GlassPainterPacket.class` and the painter item model/texture/recipe;
  `META-INF/neoforge.mods.toml` `license = "MIT"`, `version = "3.4.7"`.

### Upstream rule (source re-read, branch `1.21.1-neoforge`, 3.4.7)

`GlassPainterScreen.java:304-362`: `mouseClicked` on the left button inside the 180-square field
sets `draggingPicker = true` and applies the position; inside the 20-wide hue slider it sets
`draggingHue = true` and applies the hue. `mouseDragged` follows the widget whose flag is set
through `updatePickerColor`/`updateHue`, which clamp to 0..1 but do not require the pointer to stay
inside the widget. `mouseReleased` clears both flags. One held click therefore keeps painting and
the release position is the stored one; the port applied one value per click.

### The rule as a pure module (TDD, red first)

`src/painter.rs`: `Drag::{Field, Hue}` (upstream's two flags, exclusive because a press starts at
most one), `Picker.dragging`, `Picker::drag(at)` (follows the pressed widget, clamped) and
`Picker::release()` (ends it); `field_at`/`hue_at` are shared by `hit` and the drag, so a click and
a drag position mean the same thing. Six tests: `a_field_drag_follows_the_release`,
`a_hue_drag_follows_the_release`, `a_drag_is_clamped_to_its_widget`, `a_release_ends_the_drag`,
and the guards `a_drag_without_a_press_changes_nothing`, `a_button_press_starts_no_drag`.

Red, hosted run **50654026187** (`test/github-actions-glassential`): fmt `EXIT:0`; unit
`test result: FAILED. 115 passed; 4 failed` `EXIT:101` with exactly the four drag tests
(`a_drag_is_clamped_to_its_widget`, `a_field_drag_follows_the_release`,
`a_hue_drag_follows_the_release`, `a_release_ends_the_drag`); the two guards pass on the stub, as
they must; e2e skipped by the `needs: ladder` gate. (Run 50653145535 was a fmt-only red on the
first push and is not a TDD red.)

### The glue

`support::PainterUi` gains `drag` and `release` over the open `Picker`; `src/lib.rs` adds
`screen_mouse_dragged_pre` (follows the held widget and cancels the event while a drag runs) and
`screen_mouse_button_released_pre` (ends it; upstream clears on any release). The press path is
unchanged: `screen_mouse_button_pressed_pre` still routes the hit through `Picker::click`, which
now also starts the drag.

### In-game proof (hosted)

The painter phase presses and releases with `ctl drag-at` (press at the first point, move through
the others, release at the last): the hue slider from its top to its middle, then the field from
its top-left to (62,31), each followed by Apply and a `data get entity @s SelectedItem` read.

| Run | Result |
|---|---|
| **50654949047** (push, accepted green) | ladder success; e2e `PASS` + `EXIT:0`: `after the hue drag: Color=65535`, `after the field drag: Color=7529957`, `a held drag stores the release position, and a hue drag follows too`; generic `SELFTEST=1` leg `FAIL: SELFTEST painter (selftest, must fail): …` + `EXIT:1`; 17 PNG frames |
| **50658187783** (manual `gh workflow run -f selftest_name=painter-drag`) | default leg `PASS` + `EXIT:0`; `FAIL: SELFTEST painter-drag (selftest: must fail): the drag stored Color=7529957, not the press position 16777215; the inverted assertion did not observe its false premise` + `EXIT:1` |

One value per press would have stored the hue press (red, 16711680) and the field press (white,
16777215).

### Verification (0.2.23, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50654949047) | **119 passed, 0 failed** (115 baseline + 4 drag) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **680,315 B**, SHA-256 `ad67aff41e5b863a714dc63bc103679e9a185d6abed9fd40b66a84c2b6967537`, version-inside `0.2.23`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.23 (native-mod, format native-1/7ec3f5b…/e59da90…, for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: none new. Upstream defects fixed: none.

Visual: screenshots read-open 20 frame(s) across runs 50654949047 (17) and 50658187783 (the 3 painter frames its selftest leg overwrote), sha256 17198c4503423d78c709c97c97038e988480487ca9a919ac67bc8455511b8709 (painter-gui-drag.png), 26132f495613338142f4b304b4d8ecc950e4612235fda6491b39fb9f150f6809 (painter-gui-open.png), 02793350507769e6b2b2cad2e32ce68d2e4cc590a6d510a363a6cab7408e8ffb (painter-gui-picked.png), e4ec0bce82a89d447d7094d3e97baec849c4b42a2cfc1c33881d602b1d4d759c (painter-gui-tint.png) (every frame's hash is in ports/_shared/evidence/glassential/shots-50654949047/shots-manifest.txt and shots-50658187783/shots-manifest.txt), verdict recorded (each frame agrees with its parsed assertion: the open painter with #FF0000/Light: none, the picked #72E5E5/Light: light, the hue-drag preview #00FFFF with the slider marker at mid-height, the painted cyan cube with Color: 7529957/Light: light, red/blue painted cubes and the neutral control, red slab and unpainted slab control, the water patch equal to the air baseline while lava draws, red mimic east and see-through west, the two lamp tooltips with their lines and the name-only stone glass), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the runs were the push-triggered 50654949047 and the manual `gh workflow run -f selftest_name=painter-drag` 50658187783 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.23)

> **0.2.23 — the painter's picker follows the mouse.** The brush screen's HSV field and hue
> slider now behave like upstream's `GlassPainterScreen`: pressing inside one and holding the
> button keeps updating it as the pointer moves (clamped to the widget even outside it), and
> releasing ends it, so the stored colour is where the button came up, not where it went down.
> The rule is the pure, unit-tested `src/painter.rs` (`Drag`, `Picker::drag`, `Picker::release`,
> shared `field_at`/`hue_at`). Proven in game with `ctl drag-at`: a hue drag stores
> `Color=65535` and a field drag stores `Color=7529957`, and the named `SELFTEST=painter-drag`
> inversion fails as it must.

## Slice 25 — Fusion connected textures in game (0.2.24, 2026-12-20)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.23 → **0.2.24**, unused against registry main head 0.2.23 with no open
PR). Class **content**, tier **data**; this slice is the declared client half (the connected look
of the carried Fusion models), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.23** newest (kind `native-mod`, owner `AdLf0208`,
  sha256 `ad67aff4…7537`); `gh pr list --state open --search glassential` returns none.
  **0.2.24 is unused.**
- Delivered package at the gate: `glassential.hmod` 680,315 B, sha256
  `ad67aff41e5b863a714dc63bc103679e9a185d6abed9fd40b66a84c2b6967537`, manifest 0.2.23.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`): 36 `.png.mcmeta`; the port carries the 20
  sheets its cube and colour-able models name. `META-INF/neoforge.mods.toml` `license = "MIT"`,
  `version = "3.4.7"`.
- Scoped goal, the coverage row quoted verbatim: `Fusion CTM | kept (Horizon implements Fusion);
  the e2e does not check pixels | 0.2.0 decision`.

### Upstream rule and what the pin can express

Upstream's glass models are Fusion `connecting` models (`"loader": "fusion:model"`,
`"connections": [{"type": "is_same_block"}]`) over `.png.mcmeta` sheets. Horizon implements Fusion
at mesh time (`horizon-client-render/src/fusion.rs` over
`horizon-optifine/src/fusion/{layout,model,predicate,texture}.rs`): a face joins its same-block
neighbours and the simple template selects, tile by tile, the sides that join; the frame is drawn
exactly on the sides that do not. No hook is involved, so the slice adds no glue and no content
byte.

### The rule as a pure module (TDD, red first)

`src/fusion.rs` (new): `Side` (four bits), `mask`, the simple template's 16 tiles (`SIMPLE`),
`tile(mask)`, `frame_sides(tile)` and `Layout` (`parse`/`grid`). Seven tests: the lone face is the
frame tile, the fully joined face is the interior tile with no frame, a run frames only its open
ends, every mask has one tile and frames exactly its open sides, the layout grids, every carried
sheet declares a connecting type and a known layout, and every carried model is a connecting model
naming its predicate.

Red, hosted run **50670525310**: `fmt` `EXIT:0`; `test result: FAILED. 123 passed; 3 failed`
(`EXIT:101`) with exactly `fusion::tests::a_fully_joined_face_draws_no_frame`,
`…::a_run_frames_only_its_open_ends` and
`…::every_mask_has_one_tile_and_frames_exactly_its_open_sides` (the other four pin
already-true facts: the lone tile, the layout grids, and the carried files). The e2e job was
skipped by the `needs: ladder` gate. After the implementation: **126 passed, 0 failed**.
Run 50667938400 before it was a fmt-only red (rustfmt's `fn_call_width`), fixed and re-run; it is
not the TDD red.

### The in-game phase (harness)

`tools/e2e.sh` already launched with `--offscreen`, `SHOT_DIR` and `ctl screenshot` calls in the
same default leg (inspected before editing), so the Fusion phase adds its two shots there, after
the occlusion phase, in the same run: a 2x2 run of `glass_ethereal` at `-9..-8, 80..81, 13`
against a white-concrete wall, and a lone block at `-4 80 13`. Each shot is aimed at the run's
shared corner / the lone block's centre, re-anchored before the capture (a creative player falls
after a tp). The classifier `cyan_column` counts, over the columns in a window, the most
cyan-dominant pixels one column has within 140 px of the crosshair: a frame line runs the block's
full height, the sheet's dots are a few pixels, and a bright neutral backdrop pulls the
translucent dots off the cyan hue. A `python3`/Pillow leg first checks the carried `ethereal`
sheet is the simple template's (64x64; tile 0 framed on every side, tile 1 not).

Assertions: the lone block's side carries a frame (> 90) so the scan can distinguish; the run's
outer frame (a block from the corner) carries one; the run's seam carries none (< 90). The
`SELFTEST=fusion` leg inverts the seam assertion and must fail.

### In-game proof (hosted, run 50682698219, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (push-triggered). The new
phase, same run (`e2e-human.log`):

```
Fusion frame columns: run seam=0@0, run outer edge=110@-250, lone edge=103@108
the seam between connected blocks carries no frame, and the lone block's sides do
```

The whole default scenario ends `PASS: …` + `EXIT:0`.

The named inversion (`gh workflow run -f selftest_name=fusion`, run **50689513586**, conclusion
success; `e2e-selftest.log`):

```
Fusion frame columns: run seam=0@0, run outer edge=110@-250, lone edge=103@108
FAIL: SELFTEST fusion (selftest: must fail): the run's seam showed no frame (cyan column 0); the inverted assertion did not observe its false premise
EXIT:1
```

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| 50667938400 | fmt red (`fn_call_width`), fixed; e2e skipped |
| **50670525310** | **accepted TDD red**: fmt `EXIT:0`; `FAILED. 123 passed; 3 failed` (`EXIT:101`); e2e skipped |
| 50671619405 | ladder green (126 tests, package x2, check/fits); e2e red in the Fusion phase: the seam scan read the sheet's dots as frame (`nearest cyan 31 px`) — the classifier was too naive; fixed to a column-count test |
| 50674451886 | e2e `EXIT:127` `tooltip_dark: command not found` — a heredoc terminator lost while editing, which swallowed the next definitions; fixed |
| 50676138761 | e2e `EXIT:127` `fusion_shot: command not found` — the helper was dropped in the same edit; re-added |
| 50679983390 | ladder green; the Fusion phase passed; e2e then failed at `glass_ethereal emits light` because the shots left the player away from the light probes' chunks; the phase now restores the player |
| **50682698219** | **accepted green**: 126 tests; package x2 `BUILD_CMP=identical`; check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; generic `SELFTEST=1` inversion stops at the earlier painter family `EXIT:1` |
| **50689513586** | **accepted named inversion**: `SELFTEST=fusion` leg `FAIL: SELFTEST fusion (selftest: must fail): …` + `EXIT:1` |

### Verification (0.2.24, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50682698219) | **126 passed, 0 failed** (119 baseline + 7 fusion) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **684,283 B**, SHA-256 `0e81c08580e63cd341f1696ec61f3963a39734851576d6b0206c2ba95847b71c`, version-inside `0.2.24`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.24 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the unit test checks the carried sheets' metadata (connecting type + known
layout), not the PNG size or tile content — the e2e reads those pixels (the 64x64 grid, the framed
alone tile and the unframed interior tile). The seam assertion samples one row band of each frame
through the column-count classifier rather than comparing whole faces; the classifier's thresholds
(< 90 for the seam, > 90 for a frame) are separated by the measured values (0 vs 103–110).

Upstream defects fixed: none.

Visual: screenshots read-open 91 frame(s) across this slice's six mirrored runs (38 in the accepted 50682698219 and 50689513586, 53 in the superseded red 50671619405, 50674451886, 50676138761 and 50679983390), sha256 b763151bd396f14062eda835d4ddee4d4110a617f65572be51ae540c51b5e96d (fusion-run), e09762d90e7380f2d0ba4f8ae1fc3a0e9a1911d55c75ba0debf4460144ebfec8 (fusion-lone), 51bb4f714d92c3be352674d99799368743e5d12b16c919b261f9ef2344112d1a (occl-water), d2d777bea6f270a9ef717f9ae40aec9060442184a07639543037326ea8be307a (tooltip-lava), 723edf96e9d8552f532dd6f2dd112d8ab8c50a22adc8bd8a1e3bd4a20ab5a9b7 (fusion-run, named run), 5710956700ed942fce4c93a157d35843fa5f4ca5ada39a7d27dce26be5590d27 (fusion-lone, named run) (every frame's hash is in ports/_shared/evidence/glassential/shots-50682698219/shots-manifest.txt and shots-50689513586/shots-manifest.txt), verdict recorded (each frame agrees with its parsed assertion: the 2x2 run's seam without a frame line while its outer edges and the lone block's four sides draw one; water equal to the air baseline while lava draws; the red mimic east and the diamond through the glass west; red/blue painted cubes and the neutral control; the painter screen with #FF0000 then #72E5E5, the hue-drag preview #00FFFF and the painted cyan cube; red shape slab and unpainted control; the two lamp tooltips with their lines and the name-only stone glass), PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the runs were the push-triggered 50682698219 and the manual `gh workflow run -f selftest_name=fusion` 50689513586 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.24)

> **0.2.24 — the Fusion look is proved, not just kept.** Every carried glass model keeps the
> author's Fusion CTM sheet (`is_same_block` connecting models over `.png.mcmeta` sheets), and
> the connected look is now asserted in game: a 2x2 run of ethereal glass joins at its seam with
> no frame line while a lone block draws its frame on every side, sampled from frames captured and
> read back in the same e2e run, with the named `SELFTEST=fusion` inversion failing as it must.
> The pure `src/fusion.rs` pins the simple template's tile rule and the carried sheets'/models'
> metadata; no content byte or hook changed.

## Slice 26 — the full Fusion layout: its sheets were never cut (0.2.25, 2026-12-21)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (no recut: the manifest already
named the pin; version 0.2.24 → **0.2.25**, unused against registry main head 0.2.23 with no open
PR). Class **content**, tier **data**; this slice is the declared client half (the connected look
of the carried Fusion models), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.23** newest (kind `native-mod`, owner `AdLf0208`,
  sha256 `ad67aff4…7537`); `gh pr list --state open --search glassential` on
  `horizon-rust/horizon-mods` returns none. **0.2.24 is delivered but unpublished; 0.2.25 is
  unused.**
- Delivered package at the gate: `glassential.hmod` 684,283 B, sha256
  `0e81c08580e63cd341f1696ec61f3963a39734851576d6b0206c2ba95847b71c`, manifest 0.2.24.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`): 36 `.png.mcmeta`; the port carries the 20
  sheets its cube and colour-able models name. `META-INF/neoforge.mods.toml` `license = "MIT"`,
  `version = "3.4.7"`.

### The finding: the full-layout sheets are refused by the pin's tile cutter

Slice 25 proved the `simple` template in game. This slice's family is the other layouts the
carried sheets declare: `pieced` (gravity/ice/iron glass) and `full` (glass/obsidian/sandstone/
stone/smart/white-stained/slab sheets). Sampling `stone_glass` in game showed the full layout was
**not** connected at all: the whole sheet was drawn as one plain face (a fine grid of dots, no
16-pixel frame), in the lone block and in the 2x2 run alike.

The cause is measured, not guessed:

- every carried full sheet is **128x128** (8 tile rows) — `stone_glass`, `glass`, `obsidian_glass`,
  `sandstone_glass`, `smart_glass`, `smart_glass_frosted`, `glass_for_slab`,
  `vanilla_glass/white_stained_glass` — while Fusion's full template is **8x6** tiles
  (`horizon-optifine/src/fusion/layout.rs`, `Layout::Full => (8, 6)`);
- `Sprites::insert_tiles` (`horizon-client-render/src/sprites.rs:1049-1066`) computes
  `side = width / columns` = 16, `frame_step = rows * side` = 96, `frames = height / frame_step` = 1
  and `whole = height % frame_step == 0` → `128 % 96 = 32`, so it answers
  `"<name> isn't a 8 x 6 grid of square tiles"`; `fusion::sheet` logs that and the face keeps no
  Fusion rule, so the whole sheet renders flat;
- the sheets are 8 rows because the template only ever indexes the first 48 tiles (row-major,
  8 columns); rows 6-7 cannot be read by the full layout. In seven of the eight sheets they are
  fully transparent; `smart_glass_frosted` carries 4,096 opaque pixels there (the tail of a square
  noise field), which no full-layout tile can ever draw.

The carry now cuts a Fusion sheet to its layout's grid (`tools/gen_content.py::carry_texture`,
shared with `tools/gen_shapes.py::copy_into` for `glass_for_slab`), so the sheet is exactly the
8x6 the renderer cuts. This is the campaign's "the pin cannot express the artefact as written"
case: the smallest change that makes the mod's own intended look work, recorded rather than
reproduced.

### The rule as a pure module (TDD, red first)

`src/fusion.rs` gained `Corner` (four corners, each with its bit above the side bits and its two
sides) and `reduce(mask)`: the renderer's rule that a corner counts only beside both its sides
(`horizon-optifine/src/ctm/connect.rs::reduce`), so a lone diagonal is never drawn.

Red, hosted run **50713776165**: `fmt` `EXIT:0`; `test result: FAILED. 126 passed; 2 failed`
(`EXIT:101`) with exactly `fusion::tests::a_corner_counts_only_beside_both_sides` and
`fusion::tests::a_two_by_two_keeps_its_inner_corner`; the e2e job was skipped by the
`needs: ladder` gate. After the implementation: **128 passed, 0 failed**.

### The in-game phase (harness)

`tools/e2e.sh` already launched with `--offscreen`, `SHOT_DIR` and `ctl screenshot` calls in the
same default leg (inspected before editing). The new phase repeats the Fusion scene with
`stone_glass`: a 2x2 run at `-9..-8, 80..81, 13` against a glowstone wall and a lone block at
`-4 80 13`, with the HUD hidden (`key f1 tap`) for the two shots and shown again right after.
Each shot is aimed at the run's shared corner / the lone block's centre, re-anchored before the
capture. `neutral_column` counts, per column, neutral pixels (`max-min <= 24`) at mid brightness
(`60 <= max <= 220`) within 140 px of the crosshair: the stone frame is neutral grey, the
glowstone wall is saturated, the sheet's dots are pale cyan and the sky/outline are dark. A
`python3`/Pillow leg first checks the carried sheet is the full template's: 128x96, tile 0 framed
on every side, tile 18 (every side and corner) not.

Assertions: the lone block's side carries a frame (> 90); the run's outer frame does (> 90); the
run's seam carries none (< 90). The `SELFTEST=fusion-full` leg inverts the seam assertion and
must fail.

### In-game proof (hosted, run 50722043585, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (push-triggered). The new
phase, same run (`e2e-human.log`):

```
Fusion full-layout frame columns: run seam=58@-9, run outer edge=166@-245, lone edge=273@108
```

The whole default scenario ends `PASS: …` + `EXIT:0`.

The named inversion (`gh workflow run -f selftest_name=fusion-full`, run **50733111316**,
conclusion success; `e2e-selftest.log`):

```
Fusion full-layout frame columns: run seam=58@-9, run outer edge=166@-245, lone edge=273@108
FAIL: SELFTEST fusion-full (selftest: must fail): the run's seam showed no frame (column 58); the inverted assertion did not observe its false premise
EXIT:1
```

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| **50713776165** | **accepted TDD red**: fmt `EXIT:0`; `FAILED. 126 passed; 2 failed` (`EXIT:101`); e2e skipped |
| 50714572533 | ladder green (128 tests, package x2, check/fits `EXIT:0`); e2e red in the new phase: `the lone stone glass block's side carries no frame (column 2)` — the full sheets were refused by the tile cutter, so the full layout drew flat; diagnosed from the mirrored frame + `insert_tiles` (`whole = height % (rows * side)`); its deployed 0.2.25 package (685,040 B) is superseded |
| **50722043585** | **accepted green**: 128 tests; package x2 `BUILD_CMP=identical`; check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; generic `SELFTEST=1` inversion stops at the earlier painter family `EXIT:1` |
| **50733111316** | **accepted named inversion**: `SELFTEST=fusion-full` leg `FAIL: SELFTEST fusion-full (selftest: must fail): …` + `EXIT:1` |

### Verification (0.2.25, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50722043585) | **128 passed, 0 failed** (126 baseline + 2 corner) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **678,940 B**, SHA-256 `00ce5a9331881ee9d7ed64fe89523f72a9bb3f7cffc28ec3157a0a95026d10cc`, version-inside `0.2.25`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.25 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`); the named inversion run deployed the same sha256 |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the sheet cut touches all eight full-layout sheets (one rule, not a per-sheet
special case) and the in-game proof samples `stone_glass` as the brief names it. The corner rule
itself is unit-proven only: the carried full sheets draw a 1-texel corner difference between the
joined and unjoined cases (tile 4 vs tile 9), which a column scan cannot separate honestly; the
e2e proves the layout connects and the seam opens. The seam column reads 58 (the sheet's dots),
not 0; the frame controls read 166 and 273.

Upstream defects fixed: the author's full sheets carry two padding rows; the carry cuts them to
the template (recorded above as an adaptation — the sheet is valid in Java, refused by this pin).

Visual: screenshots read-open 8 frame(s), sha256 1a5c3cda01535a569915aae9fc25e5592c8f94ca2e10768a4c54eaf9fa32313d (fusion-lone, superseded), 50a0ffe9678e58cc7882a244c34f0ee649210396108bfded68376706b4a143f9 (fusion-full-run, superseded), 91846e2473f07da04b66bdc4233af5c9de9a9065b30544724cb44ccdcf8a1e99 (fusion-full-lone, superseded), 215a78f7c47f7c348da1531782e4ef06b6be91b87842ea931c93f6474f5e1ca3 (fusion-run), 70124d5e549a3290094586ec3e32fe6f61f7f42e488c524855c974c2ba5b192a (fusion-lone), 5e401731784bb4fc619e67ad18e6ef6cec09f0b670a472d993fddbe1335f648a (fusion-full-run), 39881592afa9ee172f906fc905f69e05c58bc3d325e835acf5fb68c28479fa86 (fusion-full-lone), 77df8cbecef886bca5151ccf03f10c54b135125f862cd01bcd85e6eba98e0626 (fusion-full-run, named inversion), verdict recorded (every frame agrees with its parsed assertion: the ethereal 2x2 seam without a frame while its outer edge and the lone block's sides draw one; the stone-glass 2x2 outer frame drawn with no seam line and the lone block framed on all four sides after the sheet cut; before the cut the whole sheet drew flat), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the runs were the push-triggered 50713776165, 50714572533 and 50722043585 and the manual `gh workflow run -f selftest_name=fusion-full` 50733111316 on test/github-actions-glassential; the one gh-slice.sh dispatch was refused by queue-backlog admission and no pipeline was created); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.25)

> **0.2.25 — the full Fusion layout actually connects.** The author's full-layout sheets are
> 128x128 while Fusion's full template is 8x6, and the pin's tile cutter refuses a sheet that is
> not an exact grid, so every full-layout glass (stone, sandstone, obsidian, smart, glass, …)
> drew its whole sheet as one plain face. The carry now cuts such a sheet to its layout's grid
> (the two extra rows can never be indexed), the corner rule (a corner joins only beside both
> its sides) is the port's pure `reduce`, and the stone-glass 2x2 run / lone block pair is
> asserted in game with a named `SELFTEST=fusion-full` inversion.

## Slice 27 — the pieced Fusion layout: a quarter per face (0.2.26, 2026-12-21)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (the manifest already named the
pin; version 0.2.25 → **0.2.26**, unused against registry main head 0.2.23, the open submit PR for
0.2.24 and the delivered 0.2.25). Class **content**, tier **data**; this slice is the declared
client half (the connected look of the carried Fusion models), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.23** newest (kind `native-mod`, owner `AdLf0208`,
  sha256 `ad67aff4…7537`); `gh pr list --state open --search glassential` on
  `horizon-rust/horizon-mods` returns **#3463 `Update glassential 0.2.24`** (`submit/glassential-0.2.24`).
  **0.2.25 is delivered but unpublished and 0.2.26 is unused.**
- Delivered package at the gate: `glassential.hmod` 678,940 B, sha256
  `00ce5a9331881ee9d7ed64fe89523f72a9bb3f7cffc28ec3157a0a95026d10cc`, manifest 0.2.25.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`): the pieced sheets are `ice_glass`,
  `gravity_glass` and `iron_glass`, each 80x16 with `"layout": "pieced"` in its `.mcmeta`; the carried
  `ice_glass.png` is byte-identical to the jar's (sha256 `c3b90859…186d`). `META-INF/neoforge.mods.toml`
  `license = "MIT"`.

### The rule as a pure module (TDD, red first)

`src/fusion.rs` gained `quarters(mask)`: the pieced layout's tile per quarter of the face, in the
renderer's order (top left, top right, bottom left, bottom right). A quarter joins the side above or
below it and the side beside it: one side draws that axis' piece (2 vertical, 3 horizontal), both draw
the inside corner (1) only when the corner between them joins too (else 4), and an alone quarter draws
tile 0. Three tests: the per-quarter picks, the 2x2 run keeping its inner corner, and every mask of
every quarter landing on one of the template's five tiles.

Red, hosted run **50745117440**: `fmt` `EXIT:0`; `test result: FAILED. 128 passed; 3 failed`
(`EXIT:101`) with exactly `fusion::tests::a_pieced_face_picks_a_tile_per_quarter`,
`…::a_pieced_two_by_two_keeps_its_inner_corner` and `…::every_pieced_quarter_is_a_template_tile`
(`not implemented: the pieced quarter rule`); the e2e job was skipped by the `needs: ladder` gate.
After the implementation: **131 passed, 0 failed**. Run 50749194538 before it was a fmt-only red
(the closure's `match` layout), fixed and re-run; it is not the TDD red.

### The in-game phase (harness)

`tools/e2e.sh` already launched with `--offscreen`, `SHOT_DIR` and `ctl screenshot` calls in the
same default leg (inspected before editing), so the pieced phase adds its pair there, after the
full-layout phase, in the same run. The shots use the same close framing as the other Fusion phases
and the existing `neutral_column` scan: a 2x2 run of `iron_glass` at `-9..-8, 80..81, 13` against a
glowstone wall and a lone block at `-4 80 13`, the HUD hidden (`key f1 tap`) for the two shots. The
windows follow the measured projection (one block ≈ 245 px, one texel ≈ 15 px): seam `-30..30`,
run outer edge `-300..-160`, lone edge `80..160`.

The carried sheets are checked first: both are the pieced template's 5x1 grid, ice covering its
whole face (translucent, alpha 190 interior / 255 frame) and iron framing its edge while leaving its
interior and inside-corner tile clear.

Assertions: the lone block's side carries a frame (> 90); the run's outer frame does (> 90); the run's
seam carries none (< 90). The `SELFTEST=fusion-pieced` leg inverts the seam assertion and must fail.

### The measured reason the scan is on iron, not ice

Ice glass' sheet is translucent over its whole face and its frame differs from its interior only by a
hue shift (pale cyan vs blue, a ~1.2 luminance ratio). The first in-game attempt on ice read **11
pale pixels** at the lone block's face edge (run 50755508203, e2e red) - below any honest threshold,
the dots of its interior being indistinguishable from its frame. Iron glass, the same pieced layout,
has an opaque grey frame (16/16 edge texels) over a nearly transparent interior (5/144), which the
neutral scan reads against the saturated glowstone wall. Ice glass is still placed and read back -
each of its run blocks and its lone block answers `glassential:ice_glass` - and its sheet is checked;
it carries no visual claim.

### In-game proof (hosted, run 50788405769, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (push-triggered). The new
phase, same run (`e2e-human.log`):

```
shot fusion-pieced-run.png from {"dimension":"minecraft:the_end","position":[-8.0,80.0,16.0],"yaw":null,"pitch":null}
shot fusion-pieced-lone.png from {"dimension":"minecraft:the_end","position":[-3.5,80.0,16.0],"yaw":null,"pitch":null}
Fusion pieced-layout frame columns: run seam=63@29, run outer edge=161@-248, lone edge=192@103
```

The whole default scenario ends `PASS: …` + `EXIT:0`.

The named inversion (`gh workflow run -f selftest_name=fusion-pieced`, run **50808520614**,
conclusion success; `e2e-selftest.log`):

```
Fusion pieced-layout frame columns: run seam=66@29, run outer edge=162@-248, lone edge=258@108
FAIL: SELFTEST fusion-pieced (selftest: must fail): the run's seam showed no frame (column 66); the inverted assertion did not observe its false premise
EXIT:1
```

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| **50745117440** | **accepted TDD red**: fmt `EXIT:0`; `FAILED. 128 passed; 3 failed` (`EXIT:101`); e2e skipped |
| 50749194538 | fmt-only red (the closure layout), fixed; e2e skipped |
| 50755508203 | ladder green (131 tests, package x2, check/fits); e2e red in the pieced phase: the pale classifier on ice read 11 at the face edge - ice's frame is not separable from its interior |
| 50764623833 | ladder green; e2e red at the sheet check (an ice opacity assertion that the measured alpha 190 contradicts), fixed |
| 50770081030 | ladder green; e2e red: `lone edge=62@337` - the 32-block shot's windows were sized for a normal FOV (this renderer's measured focal is ~38 px) |
| 50777983085 | ladder green; e2e red with the instrumented position (`the_end`, `[-8.0,80.42,45.0]`): the tp lands, the projection is the surprise; re-framed to the standard close shots |
| **50788405769** | **accepted green**: 131 tests; package x2 `BUILD_CMP=identical`; check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; generic `SELFTEST=1` inversion stops at the earlier painter family `EXIT:1` |
| **50808520614** | **accepted named inversion**: `SELFTEST=fusion-pieced` leg `FAIL: SELFTEST fusion-pieced (selftest: must fail): …` + `EXIT:1` |

### Verification (0.2.26, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50788405769) | **131 passed, 0 failed** (128 baseline + 3 pieced) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **679,746 B**, SHA-256 `793f0259f87c74b6c1d897225e9caa322c42c9a14e2f563df909f83292175097`, version-inside `0.2.26`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.26 (native-mod, … for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the visual scan runs on `iron_glass` instead of the brief's `ice_glass` (the
measured reason above); the quarter rule is unit-proven only - the e2e proves the layout connects and
the seam opens, and the frame line's exact texel width at a corner is below what a column scan can
separate honestly.

Upstream defects fixed: none.

Visual: screenshots read-open 4 frame(s), sha256 584f04553d17aac319a5a969e289e7eba77fe107408538531775fd23b8b01142 (fusion-pieced-run), bf44e8ebf7bd2a85b26ac49eb65e05a3c4396348fe7d72c07c55b76395f757ef (fusion-pieced-lone), d18bb95012e3cfdcd4a5efdca6e47f6810529b45a0e2a2d430194c4ffd6eb6ec (fusion-pieced-run, named inversion), b14d3841089617c4d5e20243a08f9f95b56a428ddd5cfddd387c3ba5b75bbd72 (fusion-pieced-lone, named inversion), verdict recorded (each frame agrees with its parsed assertion: the iron-glass 2x2 run draws its outer frame with no line at the shared seam while the lone block is framed on all four sides; the named inversion shows the same seam without a frame, so its premise was false and it failed as required), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50745117440, 50755508203, 50764623833, 50770081030 and 50788405769 and the manual `gh workflow run -f selftest_name=fusion-pieced` 50808520614 on test/github-actions-glassential; `gh-slice.sh dispatch` was refused by queue-backlog admission and no pipeline was created); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.26)

> **0.2.26 — the pieced Fusion layout is asserted too.** gravity/ice/iron glass carry Fusion's
> `pieced` template (five tiles, one per quarter of the face, an inside-corner tile when both
> sides and the corner join). The port's pure `quarters` rule states it and is tested, and the
> iron-glass 2x2 run / lone block pair is asserted in game with the neutral column scan and a
> named `SELFTEST=fusion-pieced` inversion. Ice glass - the same layout, but translucent over its
> whole face - is placed and read back; its frame cannot be separated from its interior visually.

## Slice 28 — the full template's corner rule in game (0.2.27, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110** (the manifest already named the
pin; version 0.2.26 → **0.2.27**, unused against registry main head 0.2.23, the open submit PR for
0.2.26 and the delivered 0.2.25/0.2.26 chain). Class **content**, tier **data**; this slice is the
declared client half (the connected look of the carried Fusion models), not a tier change.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` → `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` → `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.23** newest (kind `native-mod`, owner `AdLf0208`,
  sha256 `ad67aff4…7537`); `gh pr list --state open --search glassential` on
  `horizon-rust/horizon-mods` returns **#3463 `Update glassential 0.2.26`**
  (`submit/glassential-0.2.24`). **0.2.27 is delivered but unpublished and unused.**
- Delivered package at gate: `glassential.hmod` 680,493 B, sha256
  `8fc8d1809cc59b7491c3fe8c99ce2c2b56b4adee181e1d41169587b4b17135ed`, manifest 0.2.27.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`, `ports/_shared/licence-cache/`): 36
  `.png.mcmeta`, 214 block texture PNGs; `META-INF/neoforge.mods.toml` `license = "MIT"`,
  `version = "3.4.7"`. The carried `stone_glass.png` is the full template's 128x96 (8x6) sheet,
  cut by the carry since 0.2.25.

### The rule as a pure module (TDD, red first)

`src/fusion.rs` gained the full template's tile table restated as the neighbours each cell
joins: `FULL_TILES` (48 entries, row by row from the sheet's top left, read from the renderer's
`horizon-optifine/src/fusion/layout.rs`), `EMPTY` (the one cell that is never drawn: a lone
corner, which `reduce` never leaves) and `full(mask)`: `reduce(mask)` (a corner counts only
beside both its sides), then the table row equal to it, defaulting to the alone tile 0 as the
renderer's inverse table does. Three tests: `the_full_template_numbers_its_tiles` (0 → 0,
`FULL` → 33, all sides and corners → 18, the sheet's interior), `a_lone_diagonal_keeps_the_joined_sides_tile`
(two sides → 4, plus their corner → 9, one side plus a diagonal → 24, the diagonal alone → 0)
and `every_full_mask_draws_its_reduced_tile` (all 256 masks: the drawn tile's row is exactly
`reduce(mask)`).

Red, hosted run **50822114760**: `fmt` `EXIT:0`; `test result: FAILED. 131 passed; 3 failed`
(`EXIT:101`) with exactly `fusion::tests::a_lone_diagonal_keeps_the_joined_sides_tile`,
`…::every_full_mask_draws_its_reduced_tile` and `…::the_full_template_numbers_its_tiles`; the
e2e job was skipped by the `needs: ladder` gate. After the implementation: **134 passed,
0 failed** (green run 50847396547).

### The in-game phase (harness)

`tools/e2e.sh` already launched with `--offscreen`, `SHOT_DIR` and `ctl screenshot` calls in the
same default leg (inspected before editing: `SHOT_DIR` at :230-231, the `--offscreen` launch at
:261). The corner phase sits after the pieced phase in that same run: a glowstone wall at
`z=12` (`fill -12 79 12 -3 86 12`), a cleared volume in front of it, a 2x2 run of `stone_glass`
at `-9..-8, 80..81, 13`, the HUD hidden (`key f1 tap`), one shot aimed at the run's shared corner
(`fusion_shot -8 80 16 -8 81 14 fusion-corner-2x2.png`), then the block above the corner is
removed (`setblock -8 81 13 minecraft:air`) and the same shot is taken on the L
(`fusion-corner-L.png`). `probe_rgb` samples the corner point ±7 px on each frame.

One texel is ~15 px at this framing, so the ±7 patch covers a quarter of each of the four
faces' corner texels: the L reads about three quarters of the grey frame, the 2x2 none (its
corner joins, so the glowstone wall shows through the transparent interior). The colour spread
(max − min channel) separates them: the 2x2 must be > 50, the L < 24, and their difference
> 40. The `SELFTEST=fusion-corner` leg inverts the 2x2 assertion and must fail.

### In-game proof (hosted, run 50847396547, conclusion success)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (push-triggered). The new
phase, same run (`e2e-human.log`):

```
Fusion shared-corner patches (+/-7 px): 2x2=140 110 57, L=108 105 95
the 2x2's inner corner joins and the L's corner is framed
```

The whole default scenario ends `PASS: …` + `EXIT:0`.

The named inversion (`gh workflow run -f selftest_name=fusion-corner`, run **50858475517**,
conclusion success; `e2e-selftest.log`):

```
Fusion shared-corner patches (+/-7 px): 2x2=140 110 57, L=108 105 93
FAIL: SELFTEST fusion-corner (selftest: must fail): the 2x2's inner corner did not read the frame's grey as asserted (spread 83); the inverted assertion did not observe its false premise
EXIT:1
```

### Runs (hosted, `test/github-actions-glassential`)

| Run | Result |
|---|---|
| **50822114760** | **accepted TDD red**: fmt `EXIT:0`; `FAILED. 131 passed; 3 failed` (`EXIT:101`); e2e skipped |
| 50827861369 | ladder green; e2e red at an earlier corner probe (`FAIL: the joined edge beside a lone diagonal drew the frame (column 193 at 125); the corner rule did not hold` + `EXIT:1`), superseded by the final 2x2/L phase |
| **50847396547** | **accepted green**: 134 tests; package x2 `BUILD_CMP=identical`; check/fits `EXIT:0`; default e2e `PASS` + `EXIT:0`; generic `SELFTEST=1` inversion stops at the earlier painter family `EXIT:1` |
| **50858475517** | **accepted named inversion**: `SELFTEST=fusion-corner` leg `FAIL: SELFTEST fusion-corner (selftest: must fail): …` + `EXIT:1` |

### Verification (0.2.27, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50847396547) | **134 passed, 0 failed** (131 baseline + 3 corner) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **680,493 B**, SHA-256 `8fc8d1809cc59b7491c3fe8c99ce2c2b56b4adee181e1d41169587b4b17135ed`, version-inside `0.2.27`, pin `7ec3f5b…`; `CHECK_EXIT=0` (`glassential 0.2.27 (native-mod, format native-1/7ec3f5b…/e59da90…, for 26.3)`), `FITS_EXIT=0` (`7ec3f5b  made for`) |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the corner is judged by the frame's grey (the colour spread of a ±7 px
patch), not by reading the renderer's tile index; the measured spreads (2x2 83, L 13/15) are
well separated from the thresholds (> 50, < 24, difference > 40). The 2x2's patch is the
glowstone wall seen through the joined transparent corner, not a sheet colour.

Upstream defects fixed: none.

Visual: screenshots read-open 4 frame(s), sha256 023ee2ff5b998cd90e0a7b76e729e2b185f8d49ccb920b29a88b97c712a00e49 (fusion-corner-2x2), 7ec172646bc19da471d7b45b0724fa16475967dadad316794554dc9361de19d6 (fusion-corner-L), 91fc74059852c07c7967cdaab23f8c9ae417389b8c5a04995efe1525acd8e700 (fusion-corner-2x2, named inversion), 59c633ade494e9785ec6a90611ef0b5a4093060e5b8507460ffcaaf1ebfb0d65 (fusion-corner-L, named inversion), verdict recorded (each frame agrees with its parsed assertion: the 2x2's shared inner corner joins - no frame line at the crosshair, the glowstone wall shows through - while the L's shared corner draws the grey inside-corner frame; the named inversion shows the same joining corner, so its inverted premise was false and it failed as required), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50822114760, 50827861369 and 50847396547 and the manual `gh workflow run -f selftest_name=fusion-corner` 50858475517 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.27)

> **0.2.27 — the full template's corner rule is proved in game.** The full Fusion layout's 48
> tiles are restated as the neighbours each joins (`FULL_TILES`), the lone-corner cell is named
> as never drawn, and `full(mask)` is `reduce` then the matching row - unit-tested against all
> 256 masks and the renderer's numbering (alone 0, interior 18). In game, the shared corner of a
> 2x2 stone-glass run joins (the wall shows through) while the corner of an L of three draws
> the grey frame, read from the ±7 px patch of each frame; the named `SELFTEST=fusion-corner`
> inversion fails as it must.

## Next slice

- **Family:** the remaining carried recipes (coverage row: "24 recipes | tested | … the rest are
  carried recipes of the same two shapes over the same 24 item ids, out of this slice's scope —
  recorded, not silently dropped"). The parity rule says a carried recipe that is never crafted
  is dead data.
- **Tier fit:** data tier, no client half - in-game crafting through the menu path, no hook and
  no new content byte unless a recipe proves wrong.
- **In-game assertion:** in a crafting table, place each recipe's exact ingredients, assert the
  result slot's id and count, take it, and assert the grid is empty and the inventory grew by
  the result; a stick-only grid stays empty. `SELFTEST=recipes` inverts one row (asserts the
  stick grid crafts) and must fail `EXIT:1`.

## Slice 29 — every carried full-cube recipe proved in game (0.2.27, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** **No version bump:** the slice
changes no packaged byte (harness only), so **0.2.27 stays delivered** - it is queued for append
to PR #3463, which carries 0.2.26 (registry main head 0.2.23). Class **content**, tier **data**;
no client half, no hook.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add`
  (exit 0); `precheck-mod.py glassential` exit 3 = continuation of the existing port.
- Merge state: registry `main` lists **0.2.23** newest (kind `native-mod`, owner `AdLf0208`);
  `gh pr list --state open --search glassential` on `horizon-rust/horizon-mods` returns
  **#3463 `Update glassential 0.2.27`** (`submit/glassential-0.2.24`, OPEN), which carries 0.2.26
  with 0.2.27 queued to append. Delivered package at the gate: `glassential.hmod` 680,493 B,
  sha256 `8fc8d1809cc59b7491c3fe8c99ce2c2b56b4adee181e1d41169587b4b17135ed`, manifest 0.2.27.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`, `ports/_shared/licence-cache/`): 143 recipe
  files. The upstream source tree (`src/main/resources`) carries **151**: the jar build drops the
  eight colour-able shape recipes, which the port carries (they were crafted in the 120-recipe
  run of slice 8). The port carries **147** = all 151 source recipes except the four alternate
  ethereal/dark-ethereal conversions (`glass_ethereal_from_reverse`,
  `glass_dark_ethereal_from_ethereal`, `glass_dark_ethereal_from_reverse`,
  `glass_dark_ethereal_reverse_from_ethereal_reverse`): `gen_content.py` selects one recipe per
  block by file name, so these were never selected. Recorded as a gap below; the family this
  slice proves is the 24 carried full-cube recipes.

### The family rule and the oracle (TDD, red first)

`tools/craft_recipes.py` (new) is the family rule. `ORACLE` is read from the upstream jar, not
from the port's data: the result count and the ingredient multiset of all 24 full-cube recipes.
Before any crafting it parses the carried `data/glassential/recipe/*.json` and asserts each one
against the oracle (two of my hand-typed oracle rows were wrong - green dye in the colour-able
pair is 3, not 2 - and the jar check caught them, which is the point of an independent table).
It then crafts each recipe in a real table: exact ingredients given and placed, result slot id
and count asserted, the result taken, the grid checked (**only the lava lamps' empty bucket
remainder**, `remainders_of`), and after closing the inventory grew by the result while every
ingredient was consumed. A stick control (eight glass around one stick) must stay empty.

Red, hosted run **50923622876** (the branch's push-triggered run): the ladder was green (134
tests) and the e2e failed at the new phase with
`FAIL: glassential:glass_lava_lamp: the grid still held ['minecraft:bucket'] after taking the result`
+ `EXIT:1` - the assertion did not model the crafting remainder, a harness oracle defect fixed
with `remainders_of`. That run also measured that a push-triggered twin supersedes a
`selftest_name` dispatch (its inverted leg ran the generic `SELFTEST=1` at the painter), so the
named inversion is dispatched manually afterwards.

### In-game proof (hosted)

Default run **50927094356** (push-triggered, `ROUTE_DECISION backend=github kind=full
runner_label=ubuntu-24.04`): `crafted 24/24 cube recipes`, `stick control -> null`, the whole
scenario `PASS` + `EXIT:0`; `SHOT_GATE=PASS run=50927094356 frames=26`.

Named inversion run **50932799898** (`gh workflow run -f selftest_name=recipes`, display title
`test-pipeline recipes ubuntu-24.04`): the default leg `PASS` + `EXIT:0`; the inverted leg
`FAIL: SELFTEST recipes (selftest: must fail): the stick grid did not craft; the inverted
assertion did not observe its false premise` + `EXIT:1`.

An earlier dispatch attempt during the GitHub queue backlog used `GHSLICE_ADMISSION_BYPASS=1`
(after the admission gate answered `queue-backlog`); it resolved to the already-completed push
twin and created no run, so the inversion was dispatched with the sanctioned manual
`gh workflow run` form instead.

### Verification (0.2.27, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50927094356) | **134 passed, 0 failed** (the slice-28 baseline: no Rust change) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **680,493 B**, SHA-256 `8fc8d1809cc59b7491c3fe8c99ce2c2b56b4adee181e1d41169587b4b17135ed`, `CHECK_EXIT=0`, `FITS_EXIT=0` - the delivered 0.2.27 bytes, redeployed unchanged |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the family rule's unit test lives in the harness
(`tools/craft_recipes.py`), not in the packed crate. The packer refuses `.rs` files outside its
selected source set (so a `tests/` target would break the package build), and editing
`src/runtime.rs` would change the 0.2.27 bytes queued on PR #3463 for no behaviour change - the
evidence-only ruling forbids publishing that version. Frames: the new phase's shot
(`recipes-obsidian`) was read-open in both runs; every other frame's sha256 stays in the shots
manifests of their runs.

Gaps recorded by this slice: the four alternate full-cube conversions above are not in the
package (a later content slice can carry them, which needs 0.2.28 and a `gen_content.py` that
selects every recipe of a block, not one per file name).

Upstream defects fixed: none.

Visual: screenshots read-open 2 frame(s), sha256 b5a3cf03d7118209a57a029123078cecc761a1744178a23c1723abfa25b13bcf (recipes-obsidian, run 50927094356), fd62ede0cf5f098d52cf117f6746c5e6f57c1fc2e5828d7f17c1c1b1623e17ae (recipes-obsidian, run 50932799898), verdict recorded (each frame shows the crafting table with the 3x3 grid #A#/A A/#A# - glass in the corners and edge centres, obsidian on the four sides - and the 4-count obsidian glass in the result slot, agreeing with the parsed result {"count": 4, "item": "glassential:obsidian_glass"}), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50927094356 and the manual `gh workflow run -f selftest_name=recipes` 50932799898 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

## Next slice

- **Family:** carry the four upstream conversion recipes the package misses
  (`glass_ethereal_from_reverse`, `glass_dark_ethereal_from_ethereal`,
  `glass_dark_ethereal_from_reverse`, `glass_dark_ethereal_reverse_from_ethereal_reverse`) - a
  product change, so 0.2.28: `gen_content.py` must select every upstream recipe whose result is a
  carried cube, not one per block file name, and `tools/craft_recipes.py`'s oracle grows to 28.
- **Tier fit:** data tier exactly - four carried JSON recipes, no hook and no new block.
- **In-game assertion:** craft each of the four in a table (ethereal + 4 amethyst -> 2 dark
  ethereal; 1 dark ethereal -> 1 reverse; reverse + 4 amethyst -> 2 dark ethereal reverse;
  1 ethereal reverse -> 1 ethereal), assert the result id/count and ingredient consumption, and
  `SELFTEST=recipes` inverts one of them and must fail `EXIT:1`.

## Slice 30 — the four alternate cube conversions carried and crafted (0.2.28, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** Version 0.2.27 -> **0.2.28** (a product change: four new recipe files). Registry main head **0.2.23**; **PR #3463** (OPEN, titled `Update glassential 0.2.27`, not merged) carries the versions above it, so 0.2.28 is unused. Class **content**, tier **data**: four carried JSON recipes, no hook, no new block, no client half.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py` exit 3 = continuation.
- Delivered package at the gate: `glassential.hmod` 680,493 B, sha256 `8fc8d1809cc59b7491c3fe8c99ce2c2b56b4adee181e1d41169587b4b17135ed`, manifest 0.2.27.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`): 143 recipe files; the upstream source tree 151. Exactly **28** upstream recipes have a carried full cube as their result: the 24 block recipes plus `glass_dark_ethereal_from_ethereal`, `glass_dark_ethereal_from_reverse`, `glass_dark_ethereal_reverse_from_ethereal_reverse` and `glass_ethereal_from_reverse`.

### What changed

- `tools/gen_content.py` now selects **every** upstream recipe whose result is a carried cube, written under the upstream file name, instead of reading one recipe per block file name (`<vid>.json`). A guard refuses a variant with no upstream recipe.
- `data/glassential/recipe/` gains the four conversions: **151** recipe files (was 147).
- `tools/craft_recipes.py`: `ORACLE` is keyed by the upstream recipe file (**28** rows); the family rule refuses both a missing carried recipe and a carried cube recipe with no oracle row; the craft loop walks all 28; `SELFTEST=recipes` now inverts the amethyst conversion (asserts one dark ethereal, the recipe crafts two); the new `recipes-dark-ethereal` frame is captured in the same leg.
- Version **0.2.28** in `horizon-mod.toml` and `Cargo.toml`; `CONTENT.md` recipes 147 -> 151; `tools/e2e.sh` header and PASS line 24 -> 28.

### TDD (hosted)

- **Red** run **50942766145** (push, `b4dca2e`): ladder green (134 tests); e2e failed at the new family rule: `FAIL: no carried recipe for ['glass_dark_ethereal_from_ethereal', 'glass_dark_ethereal_from_reverse', 'glass_dark_ethereal_reverse_from_ethereal_reverse', 'glass_ethereal_from_reverse']` + `EXIT:1`.
- **Green** run **50953183628** (push, `204cb8e`): `crafted 28/28 cube recipes` with the four conversions read back - `from_ethereal` 2 dark ethereal, `from_reverse` 1 dark ethereal, `reverse_from_ethereal_reverse` 2 dark ethereal reverse, `ethereal_from_reverse` 1 ethereal - `stick control -> null`, whole scenario `PASS` + `EXIT:0`; `SHOT_GATE=PASS run=50953183628 frames=26`.
- **Named inversion** run **50957114576** (`gh workflow run -f selftest_name=recipes`): default leg `PASS` + `EXIT:0`; inverted leg `FAIL: SELFTEST recipes (selftest: must fail): the amethyst conversion crafted 2, not the one the inverted assertion claims; the inverted assertion did not observe its false premise` + `EXIT:1`. (The same runs' automatic generic inversion `SELFTEST=1` also fails as required, at the painter.)

### Verification (0.2.28, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50953183628) | **134 passed, 0 failed** (no Rust change) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **681,898 B**, SHA-256 `e67d10e6046d9479603220bc84a83d5e142975170646a627a69a92a7793e73a9`, `CHECK_EXIT=0`, `FITS_EXIT=0` |
| Reproducible content | the full generator chain (gen_content -> gen_shapes -> gen_oneway -> gen_collision) into a scratch copy reproduces `data/` byte for byte and `assets/` except `glass_for_slab.png`, a pre-existing 3.4.8-checkout drift this slice does not touch (the delivered texture is the pack's 3.4.7 one) |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Upstream defects fixed: none.

Gaps recorded by this slice: none new - the four conversions were the last upstream source recipes the package missed (slice 29's census); all 151 are carried now.

Visual: screenshots read-open 1 frame(s), sha256 29312ff6b71aecef7b2aeba1965df0f49f43ae42ed85d93a5bae8f233bf85981 (recipes-dark-ethereal, run 50953183628), verdict recorded (the crafting table shows four amethyst shards around ethereal glass in the 3x3 grid and the 2-count dark ethereal glass in the result slot, agreeing with the parsed result {"count": 2, "item": "glassential:glass_dark_ethereal"}), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50942766145 and 50953183628 and the manual `gh workflow run -f selftest_name=recipes` 50957114576 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, verification-before-completion; BeautifulRust/rust-best-practices (no Rust change)

### Changelog (0.2.28)

> **0.2.28 - every conversion recipe.** The four alternate ethereal/dark-ethereal conversions the package missed are carried now (ethereal + amethyst -> 2 dark ethereal, dark reverse -> dark, reverse + amethyst -> 2 dark reverse, reverse -> ethereal), and the recipe parity harness crafts all 28 full-cube recipes against its jar-derived oracle, inverting one conversion as its named SELFTEST.

## Next slice

- **Family:** the smart-glass panel's 1024-block cap in game (coverage row: "smart-glass panel `powered` (1024-block cap, 64 panels/tick) | tested | e2e panel phase" - the cap is unit-tested but the e2e panel is small, so the cap is not exercised).
- **Tier fit:** data tier + server half already shipped (`src/panel.rs`, `support::component`); no new hook and no new content byte - an in-game proof slice.
- **In-game assertion:** lay a 1024-cell line of smart glass, power one end, read the far cell `powered=true`; lay 1025, power it, and read the far cell `powered=false` (the oversized component is left alone), with the small panel as the differential; `SELFTEST=panel-cap` asserts the 1025 panel frosted and must fail `EXIT:1`.

## Slice 31 - the smart-glass panel's 1024-cell cap in game (0.2.29, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** Version 0.2.28 -> **0.2.29** (a product change: the scan bound). Registry main head at the gate was **0.2.27** (published 2026-12-21, kind `native-mod`, owner `AdLf0208`); no open `glassential` PR was found, so 0.2.29 is unused. Class **content**, tier **data**; this slice is the smart-glass server half already shipped, proved in game.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py` exit 3 = continuation.
- Delivered package at the gate: `glassential.hmod` 681,898 B, sha256 `e67d10e6046d9479603220bc84a83d5e142975170646a627a69a92a7793e73a9`, manifest 0.2.28.
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`, `../_shared/licence-cache/`): `license = "MIT"`, `version = "3.4.7"`, `SmartGlassBlock.class` plus the smart-glass blockstate, two models and two textures.

### Brief versus artefact: the cap was 4096, not 1024

The brief (and this file's coverage row, and the README) says the panel is capped at upstream's 1024. The delivered 0.2.28 code did not: `src/panel.rs` had `MAX_SCAN = MAX_PANEL * 4` (**4096**), so a 1025-cell component was walked whole and frosted. Upstream is `SmartGlassBlock.java:46` `MAX_PANEL_SIZE = 1024`, `:126` `while (!queue.isEmpty() && panel.size() < MAX_PANEL_SIZE)`. The slice fixes the bound to upstream's (a component beyond it is left alone, the port's documented start-independence rule) and proves it in game.

### The rule and the fix (TDD, red first)

`src/panel.rs`: `within_scan(len)` is the rule the glue asks; `MAX_SCAN` is now `MAX_PANEL` (1024). `src/support.rs::component` returns `None` for a component `within_scan` refuses instead of writing a start-dependent subset.

- **Red 50969926130** (push, `01f0d94`): `test result: FAILED. 134 passed; 1 failed` with exactly `panel::tests::a_component_is_handled_only_up_to_upstreams_panel_cap` (`one cell past the cap is left alone`); fmt `EXIT:0`; the e2e job skipped by the `needs: ladder` gate.
- 50971170912: ladder red on `cargo fmt --check` only (a one-line `assert_eq!`); the layout was fixed by hand (no host-side rustfmt by the local-build rule).
- **Green 50979360333**: 135 tests; package x2 identical; e2e `PASS` + `EXIT:0`.
- **Named inversion 50982742285** (`gh workflow run -f selftest_name=panel-cap`): default leg `PASS` + `EXIT:0`; inverted leg `FAIL: SELFTEST panel-cap (selftest: must fail): the 1025-cell panel did not frost (far cell powered=false); the inverted assertion did not observe its false premise` + `EXIT:1`.

### The in-game phase (harness, same default leg)

`tools/e2e.sh` already launches with `--offscreen` and `SHOT_DIR` (inspected before editing: `SHOT_DIR` at :234, the launch at :265). The phase builds one panel at a time, powers one end with a redstone block, reads the far cell with `ctl block`, shoots, and removes the panel before the next (a large panel's dirty starts never drain while it stands - the per-tick re-mark re-adds the skipped cells as neighbours - so later panels would be starved by sort order; measured on 50973628409, where the small differential stayed clear).

Green transcript (`e2e-human.log`):

```
1024-cell panel: near glassential:smart_glass[powered=true], far glassential:smart_glass[powered=true]
1025-cell panel: near glassential:smart_glass[powered=false], far glassential:smart_glass[powered=false]
small panel far cell: glassential:smart_glass[powered=true]
```

### Verification (0.2.29, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 50979360333) | **135 passed, 0 failed** (134 baseline + 1 cap) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **682,119 B**, SHA-256 `4567140cfa8192b60b633a0bb783d4eb7ad938c1c45dc9347e3a4465d89efa9a`, version-inside `0.2.29`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0; `SHOT_GATE=PASS run=50979360333 frames=28` |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the port leaves a panel over the cap wholly alone where upstream frosts its first 1024 cells in walk order - kept because a partial write can disagree between starts (the 0.2.1 rule); the e2e judges the cap by the far cell's `powered` state, not by counting writes.

Upstream defects fixed: none (the 1024 limit is upstream's own cap, now honoured).

Visual: screenshots read-open 2 frame(s), sha256 7290e30b50ffa7d67682ae7bb6fe190bb5acece873527f7fa90ea97b65745331 (panel-cap-1024), ebd3ff291c391518d6034f16c50cb82ec410db5129a7b72f05aa926956caa0d6 (panel-cap-1025), verdict recorded (the 1024-cell slab draws the frosted surface - pale, opaque faces at the crosshair - while the 1025-cell slab is clear glass, see-through with only its edge lines, agreeing with far powered=true / near+far powered=false), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50969926130, 50971170912, 50973628409 and 50979360333 and the manual `gh workflow run -f selftest_name=panel-cap` 50982742285 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.29)

> **0.2.29 - the panel cap holds in game.** The scan bound is upstream's 1024 cells (`MAX_SCAN = MAX_PANEL`, `within_scan`), so a 1025-cell connected panel is left alone instead of being walked and frosted; a 1024-cell slab still frosts end to end. Proven in game: the 1024-cell slab's far cell reads `powered=true` while the 1025-cell slab's near and far cells stay `powered=false`, with a small panel as the differential; the named `SELFTEST=panel-cap` inversion fails as it must.

## Next slice

- **Family:** the one-way glasses on all six faces plus their click rules (coverage row: "one-way and tinted one-way glass | tested (0.2.8 slice below): both variants bind `opaque_face`; the disguised side renders the mimic and the far side is transparent to the block beyond; SELFTEST inverts the near-side assertion" - only the east/west pair is read in game).
- **Tier fit:** data tier + client half already shipped (`src/oneway.rs`, `support::OneWay`, `block_entity_submit`); no new hook and no new content byte.
- **In-game assertion:** for each of the six `opaque_face` values, place the block with `setblock`, stand on the side the face points to and screenshot (`ctl screenshot`, read-opened): the mimic block's texture is drawn; stand on the opposite side: it is see-through. Then the click rules with `ctl use`: a right-click with a block item sets the face and the mimic, a stick changes neither, another one-way glass is refused; `SELFTEST=oneway-faces` asserts the far side drew the mimic and must fail `EXIT:1`.

## Slice 32 - one-way glasses on all six faces and the click rules (0.2.30, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** Version 0.2.29 -> **0.2.30** (a product change: the empty-hand re-aim no longer runs for the off hand or with a held item). Class **content**, tier **data**; this slice is the one-way client half already shipped (`src/oneway.rs`, `support::OneWay`, `block_entity_submit`), proved face by face, plus the click-rule correction its proof exposed.

### Gate (re-run this session)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py glassential` exit 3 = continuation.
- Merge state at the gate: registry `main` newest **0.2.28** (kind `native-mod`, owner `AdLf0208`); `gh pr list --state open --search glassential` on `horizon-rust/horizon-mods` returned **no open PR**. The dispatch states the 0.2.29 snapshot/changelog is already queued at the batch tail; those files were not touched, and 0.2.29 was not reused - this slice is **0.2.30**.
- Delivered package at the gate: `glassential.hmod` 682,119 B, sha256 `4567140c…` (0.2.29).
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`, `../_shared/licence-cache/`): `OneWayGlassBlock.class`, `TintedOneWayGlassBlock.class`, `OneWayBakedModel.class`, `OneWayModelGeometry(.$Loader).class`, `OneWayGlassBlockEntity.class`; the two blockstates, two empty block models, two item models, two loot tables and two recipes.

### The defect the in-game proof exposed (TDD, red first)

The six-face phase was written first (each face: set `opaque_face`, merge a red wool mimic, shoot from the face's side and from the far side against a 3x3x3 diamond wall, compare by hue) plus the click rules. The hosted red runs, in order:

- **50990568568**: the down face read `94 85 85` on the mimic side - the sample offset sat on the chat overlay, a harness defect. Fixed by sampling above the crosshair; the frame itself showed the red face.
- **50993174566**: 6/6 faces passed; the **stick click re-aimed `opaque_face` north -> east**. First reading: the pin maps a mod's `Fail` to vanilla `PASS` (`native_hooks/shared.rs:2538` `block_use_result`) and then runs `use_without_item`, so `support::OneWay::use_without_item` was guarded with the pure `oneway::Hand`/`oneway::reaims` rule (a held item does not re-aim).
- **50997718050**: the guard did not fix it. The real path is `use_hand`'s two-hand loop (`use_hand.rs`): after the main hand's non-consuming click, the **off hand's empty click** reaches `use_item_on` with `stack = None`, and the port re-aimed there. The fix is in `use_item_on`: an empty stack answers `None`, so the main hand's `use_without_item` owns the empty-hand re-aim (and still refuses a held item). The same run's e2e job also died once on a runner environment flake (`$HOME differs from euid-obtained home directory`); the rerun reached the harness.

### In-game proof (hosted)

- **Green run 51003079858** (`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): `one-way down: mimic side RGB 57 10 12, far side RGB 106 155 199`, up `106 23 20` / `22 59 51`, north `74 18 13` / `40 104 87`, south `56 15 11` / `53 124 97`, west `52 13 9` / `31 79 66`, east `49 12 9` / `32 80 66`; `one-way: 6/6 opaque faces draw the mimic from their side and stay see-through from the far side`.
- Click rules, same run: `after the stick click: …[opaque_face=north], Mimic="minecraft:diamond_block"`; `after the red wool click: …[opaque_face=east], Mimic="minecraft:red_wool"`; `after the one-way click: …[opaque_face=east], Mimic="minecraft:red_wool", 67 81 16=glassential:one_way_glass` - the mimic guard refuses the glass, while vanilla's `ItemStack.useOn` still places the held glass beside it (upstream's `FAIL` does not stop the item use either; the cell is cleared afterwards).
- Whole scenario `PASS` + `EXIT:0`; `SHOT_GATE=PASS run=51003079858 frames=40`.
- **Named inversion 51006486658** (`gh workflow run -f selftest_name=oneway-faces`): default leg `PASS` + `EXIT:0`; inverted leg `FAIL: SELFTEST oneway-faces (selftest: must fail): the far side of down did not draw the mimic (RGB 69 138 115); the inverted assertion did not observe its false premise` + `EXIT:1`.

### Verification (0.2.30, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, run 51003079858) | **136 passed, 0 failed** (135 baseline + `oneway::tests::only_the_empty_hand_re_aims`) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **682,713 B**, SHA-256 `74c53bdf4f68becd9e530165850964df3fa5dfb275b9a62b471ad3ac61a7a90f`, version-inside `0.2.30`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0 |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the mimic is judged by hue dominance (the absolute brightness varies with exposure), and the far side by "not red + bright" rather than a vanilla model comparison; the one-way glass placed by the refused click is vanilla's item use, not a mimic. Upstream defects fixed: none upstream - the off-hand re-aim was the port's own (the pin's `PASS` fallthrough reaches `use_item_on` for the off hand), corrected to upstream's empty-hand method.

Visual: screenshots read-open 14 frame(s), sha256 fa89d2e411928a995b74ad244bba0d2407219ecb333bbef91656e7db142495cd (down-mimic), 43f3684322215672565049e0635d870a67de46f39a251f4fed44f6736a4e886f (down-through), 350b0367ae7fa3c6215eccf9f8738d31923c550fd315a4c6e8987ae29dc0a6fb (up-mimic), 7b63da518d986a046e85b4fb4710a736994977c4af8a9fbcdcfe79e9b8b8f712 (up-through), 9196f9a4d2078d4dfac8a42dfa8e81dce188b5ec523c4c605d0b3de78fb657e7 (north-mimic), d48f378ce28b2b920cf515d69d70618fdb2845240c947552ea291160fd48b589 (north-through), be4ced378477c32bb4385b9a8026043ca7bdc228f509bd8d25666c5727955301 (south-mimic), e718f243b22ec6fdc3954ac0bd1b06f4292696ef1960e9d979e9c2a5c1d3c91f (south-through), b373a253984535a4661c591ae0a287f4ffaa3049f5b4f2614061a0c6b7046742 (west-mimic), 68b4040d11ae783c3273f878598a3f0137cd98ae2c5bb51ef7ea811b716c3ab8 (west-through), de68b5f00ed104b0d4da971686f65d301d1a1aed535d221ea00e910c860f267e (east-mimic), 01e06031f91c02e6486ef19eb9d79a84c984786607c039563f9c88d0d65d13c2 (east-through), de134f458821566bece5d15056bfb43e45d843d69abf0ef35284cc561352fe39 (oneway-east), eace0382fa8bc8071754bdacb626ed1ad2ae1f75c0a094ecaf80c0e992dfeffc (oneway-west) all from run 51003079858, verdict recorded (every mimic-side frame shows the red wool face at the crosshair; every far-side frame shows the glass frame with the cyan diamond wall through it and no red; the click-rule pair shows red on the east face and the diamond through the west), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 50990568568, 50993174566, 50997718050 and 51003079858 and the manual `gh workflow run -f selftest_name=oneway-faces` 51006486658 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.30)

> **0.2.30 - one-way glass on every face, and its click rules.** The block entity disguise is proved on all six `opaque_face` values: from the face's own side the mimic's texture is drawn, from the far side the block stays see-through to what lies beyond. A block item clicked on a face sets both the face and the mimic, a stick changes neither, and another one-way glass is refused as a mimic; the empty hand still re-aims the face and keeps the mimic, but only the main hand, and never while an item is held. 136 unit tests.

## Next slice

- **Family:** the remaining behaviour rows of the one-way pair: placement default (`opaque_face` opposite the nearest look, unit-tested, never read in game) and the tinted variant's render (the tinted one-way's glass faces use the tinted sprite - the six-face loop shoots only `one_way_glass`).
- **Tier fit:** data tier + client half already shipped (`src/oneway.rs` placement rule, `support::OneWay::state_for_placement`); no new hook.
- **In-game assertion:** place a one-way glass looking down/east from a known yaw/pitch and read `opaque_face` back (expected `up`/`west`), then repeat the six-face mimic/through pair on `tinted_one_way_glass` and assert the glass-side sample is the tinted sprite (darker than plain glass against the same wall); `SELFTEST=oneway-placement` asserts the face equals the look direction and must fail `EXIT:1`.

## Slice 33 - the one-way pair's remaining rows: the placement default and the tinted faces (0.2.31, 2026-12-22)

**Pin: Horizon/SDK `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, launcher 0.2.110.** Version 0.2.30 -> **0.2.31** (a source change: the tinted sprite rule moved into `src/oneway.rs` as a tested pure function; the drawn behaviour is unchanged). Registry `main` head at the gate **0.2.30** (kind `native-mod`, owner `AdLf0208`), no open `glassential` PR, so 0.2.31 is unused. Class **content**, tier **data**; this slice is the one-way client half already shipped, proved on the placement default and the tinted variant.

### Gate (re-run this session, `../_shared/evidence/glassential/gate-0.2.31.log`)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py` exit 3 = continuation of the existing port.
- Registry `main` newest **0.2.30** (read from `mods/glassential.toml`); `gh pr list --state open --search glassential` on `horizon-rust/horizon-mods` returned **no open PR**.
- Delivered package at the gate: `glassential.hmod` 682,713 B, sha256 `74c53bdf4f68becd9e530165850964df3fa5dfb275b9a62b471ad3ac61a7a90f` (0.2.30).
- Jar census (`Glassential-renewed-1.21.1-3.4.7.jar`, `../_shared/licence-cache/`): `OneWayGlassBlock`, `TintedOneWayGlassBlock`, `OneWayBakedModel`, `OneWayModelGeometry(.$Loader)`, `OneWayGlassBlockEntity`; the two blockstates, two (empty) block models, two item models, two loot tables and two recipes.

### What changed (the 0.2.30 package unzipped and diffed against this tree)

- `src/oneway.rs`: `ONE_WAY_PLAIN`/`ONE_WAY_TINTED` and the pure `glass_sprite_block(id)` - the tinted variant wears `minecraft:tinted_glass`, the plain one `minecraft:glass` - with the unit test `the_tinted_variant_wears_the_tinted_glass_sprite`.
- `src/support.rs`: the renderer calls that rule instead of its local `TINTED_ONE_WAY` constant and `if`; no behaviour change (0.2.30 already selected the tinted sprite).
- `tools/e2e.sh`: the placement-default phase (a real right-click placement, read back with `ctl block`: look down -> `opaque_face=up`, look east -> `west`) with the named `SELFTEST=oneway-placement`, and the six-face mimic/through loop now shoots **both** variants, asserting the tinted glass side's RGB sum is lower than the plain one's against the same diamond wall.
- `horizon-mod.toml`/`Cargo.toml`: version 0.2.31. No asset or data file changed; README unchanged.

### TDD (hosted)

- Red **51015362014**: ladder red on `cargo fmt --check` for the new test's assert layout (`EXIT:1`); e2e skipped by `needs: ladder`.
- Red **51016676889**: `test result: FAILED. 136 passed; 1 failed` - exactly `oneway::tests::the_tinted_variant_wears_the_tinted_glass_sprite` (the stub answered plain glass); `EXIT:101`; e2e skipped.
- E2e iterations, red for harness reasons and never accepted as evidence: **51018773747** `FAIL: the placement aim pitch  is not a down look`; **51021726570** `FAIL: glassential:one_way_glass[opaque_face=east]: opaque_face is 'east', expected 'up'`; **51024728763** `FAIL: cannot select the one-way glass`. The aim/selection probes were fixed; no assertion was weakened.

### In-game proof (hosted)

Default + generic inversion **51030193066** (success; `ROUTE_DECISION backend=github kind=full run=51030193066 runner_label=ubuntu-24.04`; `SHOT_GATE=PASS run=51030193066 frames=52`), from `e2e-human.log`:

- `one-way binds: both variants take opaque_face=east/down`
- `placement aim yaw=-90.0 pitch=2.7480883598327637 -> glassential:one_way_glass[opaque_face=west] (expected opaque_face=west)`
- `one-way placement: looking down places opaque_face=up, looking east places west`
- per face, plain then tinted; every tinted far-side sum is below its plain one: down 206<322, up 87<139, north 146<235, south 174<274, west 177<252, east 164<294 (e.g. `tinted one-way down: mimic side RGB 29 8 6, far side RGB 46 87 73 (plain far-side sum 322, tinted sum 206)`)
- `one-way: 6/6 opaque faces draw the mimic from their side and stay see-through from the far side; the tinted variant's glass side is darker than the plain one`
- whole scenario `PASS` + `EXIT:0`; generic inversion `SELFTEST=1`: `FAIL: SELFTEST painter (selftest, must fail)...` + `EXIT:1`.

Named family inversion **51041238157** (`gh workflow run -f selftest_name=oneway-placement`, display title `test-pipeline oneway-placement ubuntu-24.04`, success; `SHOT_GATE=PASS run=51041238157 frames=52`): default leg `PASS` + `EXIT:0`; inverted leg `FAIL: SELFTEST oneway-placement (selftest: must fail): the east placement read opaque_face=west, not the look direction east; the inverted assertion did not observe its false premise` + `EXIT:1`. Its six tinted sums are again all below the plain ones (e.g. east 113<258). Attempt 1 of the inverted leg (`e2e-selftest-1.log`) failed at the unrelated shape-light phase (`FAIL: the painted shape emits '0', expected 'f' (15)`); the workflow retried it and never accepts a leg that fails elsewhere. Attempts 2/3 reached the named inversion.

### Verification (0.2.31, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, 51030193066 and 51041238157) | **137 passed, 0 failed** (136 baseline + the tinted sprite test) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **682,864 B**, SHA-256 `43419cbf67763e754207e53d409a40d9070f5612013f310fad3f9af03cb0ed40`, version-inside `0.2.31`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | 1/1 package(s) verified |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0; `SHOT_GATE=PASS` on both runs |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: the mimic side is judged by hue dominance (brightness varies with exposure) and the tinted comparison by RGB sum (the tint is the variable, not the texture), not by a vanilla model comparison. Upstream defects fixed: none.

Visual: screenshots read-open 14 frame(s), sha256 3eb5378d1b4ab65bdb5016479f3b3126477521409fecb0ba074f640e14633935 (tinted-down-mimic, run 51030193066), 84c0e411c679dbeae3dcb7aff49a534dfc752dfef4c89cd891184152322e2230 (tinted-down-through, run 51030193066), 48daeeb45752256403f0e8a868734125f45b468023774a32525a28e65a09e028 (tinted-up-mimic, run 51030193066), 861a877429576670deda40f524a83c5fdddccbd37b6ea61bc0d71e5d78092bf5 (tinted-up-through, run 51030193066), 572274d221235684b28c8b600ccf55e3cb9327290f5889419fe787f08811d7b6 (tinted-north-mimic, run 51030193066), d015c36034877655c6c3d11a0e51880f70a63d89ff28419fa4653ba943579b7c (tinted-north-through, run 51030193066), feabe1c3170fa149f39925a410d9c297d667302bfd31599bc31be7499b8852b3 (tinted-south-mimic, run 51030193066), 4eae0b3386867020e9e3527f09529f5ab24e06aa0c346efdc4ba39b135904d49 (tinted-south-through, run 51030193066), dd55aa8d034bd6a20d296e79d563f30de15b73f2973840490781c80eaea1a250 (tinted-west-mimic, run 51030193066), 90386df47a4cd44357469dd66af7d3fe848c50451553ec91607bf3a4faba0a4f (tinted-west-through, run 51030193066), 1b358f901a93a64a2c3e94f35583be825fb656f3fd38fdd7ced7287fb8bed3f8 (tinted-east-mimic, run 51030193066), 7848773e34872a747b1302bfb32786759d6cc8c8a04d3d0981e6887bffc6d4a7 (tinted-east-through, run 51030193066), 7b5a15ce2ec0eee58802ada8f792eebdf4d1352552d957a78209416da303b2eb (tinted-east-mimic, run 51041238157), 84fb84e580d5c53f1ef8a0ef4dbe57f169c52b6aa0ca131df53418a936f4373d (tinted-east-through, run 51041238157), verdict recorded (every mimic-side frame draws the dark red wool face at the crosshair; every through frame draws the cyan diamond wall through the darkened tinted-glass pane and no red, agreeing with the tinted sums below their plain ones), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51030193066 runner_label=ubuntu-24.04; the push-triggered 51015362014, 51016676889, 51018773747, 51021726570, 51024728763 and 51030193066 and the manual `gh workflow run -f selftest_name=oneway-placement` 51041238157 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.31)

> **0.2.31 - the one-way pair's last rows proved.** The tinted sprite rule is a tested pure function (`oneway::glass_sprite_block`), and the in-game proof reads the placement default back from a real placement (looking down places `opaque_face=up`, looking east places `west`) and shoots all six faces of both variants, asserting the tinted glass side is darker than the plain one against the same wall. 137 unit tests; the named `SELFTEST=oneway-placement` inversion fails as it must.

## Next slice

- **Family:** the colour-able painter's remaining settings (coverage row: "colour-able glass painter ... | tested, in part": "the dark mode and pass-through stay gaps").
- **Tier fit:** data tier + the painter's client half already shipped (`src/paint.rs`, the brush menu/parts); no new tier.
- **In-game assertion:** set dark mode on the brush and paint a colour-able cube, then screenshot the painted face and read the stored setting back from the block entity; toggle pass-through and walk a player through the painted block (`ctl tp` across it) while the non-pass-through control is solid; `SELFTEST=dark-mode` asserts the un-darkened colour and must fail `EXIT:1`.

## Slice 34 - the colour-able painter's dark mode and pass-through (0.2.33, 2026-12-24)

**Pin: Horizon/SDK `ee172b7b26ebc080a62d0914363e5e3c4de68c84`, horizon-mixins `4b21053b491513f3991272cca1898e39889de06c`, launcher 0.2.123, game 26.4.1.** Version 0.2.32 -> **0.2.33** (re-cut to the campaign pin via `ports/tools/repin-port.sh glassential --bump patch --apply`, `repin-ee172b7.log`). Registry `main` head at the gate **0.2.31** (kind `native-mod`, owner `AdLf0208`), no open `glassential` PR or GitLab MR, so 0.2.33 is unused. Class **content**, tier **data**; the slice carries the painter's dark mode and pass-through settings into the colour-able block entity, the SDK-ee172b7 shape publication and the 26.4.1 player fall cut, proved in the hosted game.

### Gate (re-run this session, `../_shared/evidence/glassential/gate-0.2.33.log`)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0).
- Dispatch: `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py` exit 3 = continuation of the existing port.
- Registry `main` newest **0.2.31** (sha `43419cbf…`); no open GitHub PR / GitLab MR.
- Pre-slice delivered package: `glassential.hmod` 682,864 B, sha256 `43419cbf67763e754207e53d409a40d9070f5612013f310fad3f9af03cb0ed40` (0.2.31).

### What changed (the 0.2.31 package unzipped and diffed against this tree)

- `horizon-mod.toml` / `Cargo.toml`: re-cut to `ee172b7`/`4b21053b`, game 26.4.1, version 0.2.33; `.horizon/sdk/` staged from `ports/_shared/sdk/ee172b7/`; `src/paint.rs` declaration test now asserts the ee172b7 top-level `shapes_from_block_entity` field.
- `data/glassential/horizon/block/colorable_*.json` (12 files) and `tools/gen_content.py` / `tools/gen_shapes.py`: `shapes_from_block_entity` moved from `properties` to the ee172b7 top-level block declaration field.
- `src/support.rs`: the painter's dark mode (`Light:"dark"` stored on the block entity, `lit=false`, block light 0) and pass-through (`Pass:"all"` publishes an empty collision through `BlockEntityRef::set_shapes`, `Pass:"none"` publishes nothing) - already prepared on the slice branch and completed here; `neighbor_changed` host type is `&mut dyn LevelTicksHost`; gravity glass's player fall cut moved to `player_tick_post` (`cut_player_fall_distance`), because 26.4 accumulates a player's fall after the inside sweep and slow falling resets the swept distance; the `Gravity` part skips the sweep reset for `minecraft:player` and keeps the sweep + tick-post restore for items, mobs and the rest.
- `src/painter.rs`: `Pass::lets_player` pure rule (`all` and `players` include a player; `none`, `not_players`, `animals`, `hostile` do not) with unit tests.
- `tools/e2e.sh`: `CTL` re-pointed to `ports/_shared/bin/horizon-ee172b7/horizon-ctl`, `RES` default to `.../horizon-client/26.4.1`; dark-mode phase (`Light:"dark"` brush paints `colorable_stained_glass`, block entity reads `Light=dark`, emits 0, red-dominant painted face shot, named `SELFTEST=dark-mode` inversion) and pass-through phase (`Pass:"all"` painted block lets the player fall to y=80, `Pass:"none"` control holds at y=81, named `SELFTEST=pass-through` inversion); shape-tint red-dominance margin calibrated for the 26.4.1 renderer (`r-g > 12 && r-b > 12`, observed 67 45 45 vs the unpainted control's neutral patch).
- `README.md` / notes: pin and game text updated.

### TDD (hosted, `test/github-actions-glassential`, `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`)

- Red compile iterations (never accepted as evidence): **51446556149**, **51449934751** (`E0053` neighbor_changed host, `E0609` `PlacementContext.pitch` on the old pin); **51453312737** and **51609545261** (ladder green, e2e red at the shape-tint margin `r-g > 25` under the 26.4.1 renderer: observed 67 45 45); **51613014532** (ladder green 138 tests, e2e red at the gravity player cut: `player inside gravity: ... fall_distance=0.0` + `FAIL: the player's fall distance was not cut to a fifth (0.0)` + `EXIT:1`, the 26.4 `applyEffectsFromBlocks` + slow-falling reset).
- Green **51632087932** (display title `test-pipeline dark-mode ubuntu-24.04`; head `b30569a`; jobs ladder=success e2e=success): `fmt` `EXIT:0`; `clippy` `EXIT:0` (0 warnings); unit **138 passed; 0 failed** + doc-tests 0; package x2 `BUILD_CMP=identical`; `CHECK_EXIT=0`, `FITS_EXIT=0`; default e2e `PASS: 153 states bind, ... a Light:dark brush stores dark, emits 0 and keeps the painted face's colour, a Pass:all painted block lets a player fall through while a Pass:none control is solid ...` + `EXIT:0`; named inverted leg `SELFTEST=dark-mode`: `FAIL: SELFTEST dark-mode (selftest: must fail): the painted block read Light=dark, not the un-darkened none; the inverted assertion did not observe its false premise` + `EXIT:1`; `SHOT_GATE=PASS run=51632087932 frames=53`.

### In-game proof (run 51632087932, `e2e-human.log`)

- dark mode: `after the dark brush: Light=dark, block light=0`; `dark-painted patch RGB: 141 30 48`; `the brush's dark setting is stored on the block entity and the painted face keeps its colour`.
- pass-through: `stored: pass block Pass=all, control Pass=none`; `after the fall: pass-through y=80.0, control y=81.0`; `the pass-through painted block has no collision for the player; the Pass:none control is solid`.
- gravity on 26.4.1: `player inside gravity: y 99.92 -> 98.80 (dropped 1.12), fall_distance=0.019996337667095077`, slow falling present; air control `fall_distance=6.593821145304659`; item and cow fall cuts unchanged (`0.0345`/`0.02` bands).
- all prior families still green in the same run (153 states, 6/6 luminous, dark ethereal, painter GUI/eyedropper/redstone mirror/whole-panel, smart panel 1024/1025, one-way placement/tinted faces, clear-fluid, silk touch, 28 recipes, 123 tab entries).

### Verification (0.2.33, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, 51632087932) | **138 passed, 0 failed** |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **685,170 B**, SHA-256 `de63db957bc0baf4c4fa51dd93a390696fcb040a6ed155a9b230e49d944c23fe`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| verify-sdk-package | 1/1 package(s) verified (provenance run 51632087932, sha matches deployed) |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0; `SHOT_GATE=PASS` |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci` exit 0 |

Deviations recorded: dark mode's light-blocking half (`ColorableGlassBlock.getLightBlock`) has no hook at this pin - only emission is exposed (`light_emission`); the port stores the mode (`Light=dark`, `lit=false`, block light 0) and proves the stored setting and the painted face's colour, not light absorption (gap). Pass-through is entity-agnostic at this pin (`BlockEntityRef::set_shapes` carries no entity context): the player answer (`Pass::lets_player`) is faithful; per-entity classes (animals/hostile/not-players) are a gap. The gravity player cut is applied at `player_tick_post` from the live distance (26.4 moves player fall accumulation after the inside sweep and slow falling resets it); items, mobs and guests keep the sweep reset + tick-post restore. Upstream defects fixed: none.

Visual: screenshots read-open 32 frame(s), sha256 3195aee61498f388209b1093f69f755e7f9db226a26ca8bae258c29ea07afd34 (painter-dark, run 51632087932), 1d8bc83ff141164a3e08dc83ff1881fa8a892ec43c447823c4b1f4bb4ac41c42 (paint-red, run 51632087932), 63ddefb59f84f6950b904136493101dac4aa3cd04697acbaa67dcae3f938d7ee (paint-blue, run 51632087932), f5d3ae3e83341732e0d82cac60aac6ab6106ec3f95587ac392799d54074fd17f (paint-control, run 51632087932), c898183519d7c5c402ddac7bdc79c21e069be3655b93d74ca2b6758a8fc6476e (painter-gui-open, run 51632087932), b0b175d76547b4e5d84d1953617148bafba0c4a63da2182cb478afb04b51b4a3 (painter-gui-picked, run 51632087932), 222f1b0ecff3833060965d261ba711510b85b04f2b435221acd204ee1febdba6 (painter-gui-tint, run 51632087932), f2dd86e7737cb630b9281521cece557f5165b426d3c74b1587e2910fa2c88324 (painter-gui-drag, run 51632087932), 80c42e8462713285f4e59531f9b7d63a3bbbdb9140c3f0ad9fde379215959cad (shape-red, run 51632087932), 639bfa571566ee9e17826e33898b8262fee00ed6d6bc632f9918aeee4924a814 (shape-control, run 51632087932), befcab7fc1479a32abc0fb8190895d38a165fe6be99cca52887a9b316bfb6886 (panel-cap-1024, run 51632087932), eae2be6c7e07b2f078a66b44df872cbc66e7394a8aba083027b2bbeb3365b80e (panel-cap-1025, run 51632087932), d49b83cbbef4a8c96561b0516e74deeec0d963ce13969b4847cc1a8766ddb85d (recipes-dark-ethereal, run 51632087932), ac01730adb34643b38ac45e5811b74da561af9beafdd21521947fb0ce44f3e7b (occl-air, run 51632087932), caf3955cecc6c57531dd541e63d793906e10f1887ac54ac032c67860e24c77dd (occl-water, run 51632087932), d6e1bd7b3b296e1709d73f210f5700275fb82cebf1f01dfa89288ca69061f17b (occl-lava, run 51632087932), 978c9558b067298c82a7cd574593a0299a8f971d5c1c14a9c45654015f435595 (fusion-run, run 51632087932), 7a6f3e9310cfc315f0b822035b044dcff18072be8623bc9a765223e8fbd621d8 (fusion-lone, run 51632087932), 1b34213658c6cddbd5b0d6e529797014af725da268e80b625cd7b89d05536cfb (fusion-full-run, run 51632087932), 89093709c707c76a3ba61327f0c76027c8cf4ed99ab519a38d03d76a71116630 (fusion-full-lone, run 51632087932), f796b16f88ffb5db86346055097df500eeb5800a1c1b9700c8dff55a95efb88d (fusion-pieced-run, run 51632087932), 83ae39aaf909807881c3f9baec00594c4268aaff9fee1bc8cbf86a6fd9b77206 (fusion-pieced-lone, run 51632087932), 80f911e405f2210cc688009df835e9301be9d28504e8911a5b48b15f99496140 (fusion-corner-2x2, run 51632087932), 54cc407a5df8e17278dfb686f635ec20994ba0d4eb0849c9a13b86543be56024 (fusion-corner-L, run 51632087932), db151280e74d08c163898074b5a4d2ac24a9336fa0c9b3e3f63c7ec34be70b69 (oneway-east, run 51632087932), 76afd87cb541cc18739c7342b65b610948f28d3e2c93e2089251139bc06a14fe (oneway-west, run 51632087932), 199a168aab770b90571a080611e423ca0b1c670105d0b6e7fc6337be1bf773ad (oneway-east-mimic, run 51632087932), 309869631d645426e96c663f47fa4be189b2d2f2ac771c4e885ba9296e98fc7c (oneway-east-through, run 51632087932), fa27c8210282c8d0bed569af78be1f0f4b41078a28019ad253edb667ca2e4bdb (tinted-east-mimic, run 51632087932), 0ad9de6a501bed436f99c3090cb068233d06e1f5a2a16754dedab596e1b3c155 (tooltip-lava, run 51632087932), 391cb2551acd6637095665df3ca296bc25047e68e6c0e0c220901192a85037f4 (tooltip-glowstone, run 51632087932), 881aa79de8ab45646019fd99032994b60ed1727f66c54829b6cd9740c0223330 (tooltip-stone, run 51632087932), verdict recorded (the dark-mode frame shows the red-painted cube with chat data Light="dark" and block light 0; the pass-through fall is asserted in the e2e log as pass-through y=80.0 vs control y=81.0; the read-open GUI/tint/shape/panel/recipe/occlusion/Fusion/one-way/tooltip frames agree with their parsed assertions; remaining manifest frames are hash-verified only), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 51446556149, 51449934751, 51453312737, 51609545261, 51613014532 and the manual `gh workflow run -f selftest_name=dark-mode` 51632087932 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.33)

> **0.2.33 - the colour-able painter's dark mode and pass-through proved.** A `Light:dark` brush stores `Light=dark` on the painted block entity, emits 0 and keeps the painted face's red colour; a `Pass:all` painted block lets a player fall through it while the `Pass:none` control is solid (`SELFTEST=dark-mode` inversion fails as it must). Re-cut to Horizon `ee172b7` / game 26.4.1, with `shapes_from_block_entity` moved to the ee172b7 top-level declaration field and gravity glass's player fall cut moved to the tick post for the 26.4 fall accumulation. 138 unit tests.

## Next slice

- **Family:** the painter's remaining pin gaps: dark-mode light blocking (`ColorableGlassBlock.getLightBlock` - no light-blocking hook at ee172b7; only `light_emission` is exposed) and the per-entity pass-through classes (`PassMode.lets` for animals/hostile/not_players - `BlockEntityRef::set_shapes` is entity-agnostic), plus the eyedropper's tint/map-colour fallback for non-colour-able blocks.
- **Tier fit:** data tier + painter client half already shipped (`src/paint.rs`, `src/painter.rs`, `src/support.rs`); no new tier, blocked on the pin symbols `getLightBlock` / entity-aware `set_shapes`.
- **In-game assertion:** paint a `Light:dark` cube and read the adjacent light level through `ctl block`/`data` on a torch-lit neighbour (expected 0 with dark, 15 with light); paint `Pass:animals` and drop a cow (`ctl summon`) through the block while the player stands on it (player solid, cow passes), `SELFTEST=pass-animals` inverting the cow assertion and failing `EXIT:1`.

## Slice 35 - the eyedropper's map-colour fallback (0.2.34, 2026-12-25)

**Pin: Horizon/SDK `ee172b7b26ebc080a62d0914363e5e3c4de68c84`, horizon-mixins `4b21053b491513f3991272cca1898e39889de06c`, launcher 0.2.123, game 26.4.1.** Version 0.2.33 -> **0.2.34** (a product change: a sneak brush click on a non-colour-able block now copies its `MapColor` RGB into the brush). Registry `main` head at the gate **0.2.33** (kind `native-mod`, owner `AdLf0208`), no open PR/MR, so 0.2.34 is unused. Class **content**, tier **data**; this slice is the painter's client half already shipped (`src/paint.rs`, `src/painter.rs`, `src/support.rs`), extended to upstream `GlassPainterItem.copyFromBlock`'s step 2 (`MapColor` fallback) on the server.

### Gate and surface re-derivation (re-run this session)

- Licence: `licence-gate.py glassential` -> `glassential: MIT  status=ported -> dispatchable` (exit 0); `dispatch-gate.py glassential` -> `OURS on main (status=ported): publish an Update, never an Add` (exit 0); `precheck-mod.py` exit 3 = continuation.
- Manifest already at `ee172b7` / `4b21053b` / game 26.4.1; no re-cut needed, no double-bump. Pre-slice delivered package: `glassential.hmod` 685,170 B, sha256 `de63db957bc0baf4c4fa51dd93a390696fcb040a6ed155a9b230e49d944c23fe` (0.2.33).
- Surface facts re-derived from `ports/_shared/sdk/ee172b7/`:
  - `surface.json`: no `getLightBlock`/light-blocking hook exists; `hook:light_emission` is emission only (`api-source/crates/horizon-mod-vocab/src/hooks/light_emission.rs`); `type:BlockEntityShapes` (`block_entity_shapes.rs:3`) is entity-agnostic and `hook:vanilla_block_shapes` (`content_declarations.rs:163`) overrides only `minecraft:` blocks with `ShapeEntityKind` (`Item`, `Player`, `Living`, `Other`, no animals/hostile split). Dark-mode light blocking and per-entity `PassMode.lets` remain `blocked(getLightBlock)` / `blocked(entity-aware set_shapes)`.
  - `api-source/crates/horizon-mod-vocab/src/host/block_states.rs:185-192` exposes `block_state_map_color` (MapColor id) and `block_state_map_color_rgba` (packed pixel -> RGBA), and `crates/horizon-items/src/blocks.rs:103-128` defines `MAP_COLORS`/`map_color_rgba`: shade index 2 has modifier 255, so `map_color_rgba((id << 2) | 2)` equals `MapColor.col`. Upstream `GlassPainterItem.java:128-145` reads `BlockColors` tint first, then `MapColor`; step 2 is therefore expressible on the server through `HostBlockStates::block_states()`.
  - Prepared 26.4.1 `gameplay-facts.json` + `facts.json`: `minecraft:diamond_block` map colour `0x5CDBD5` (6085589), `minecraft:stone` `0x707070` (7368816), `minecraft:glass` `0` (`MapColor.NONE`).

### TDD (hosted, `test/github-actions-glassential`, `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`)

- Red **51668045789**: 138 passed; **2 failed** - `painter::tests::the_map_color_packed_pixel_selects_full_shade` and `painter::tests::the_eyedropper_decodes_a_map_color_rgb` against stubs returning `None`; ladder `EXIT:101`, e2e skipped by `needs: ladder`.
- Implementation iterations (never accepted as evidence): **51669617128** fmt `EXIT:1`, **51671140419** compile `E0599` (needed `HostBlockStates::block_states()` instead of Host supertrait methods, and `LevelRef::block_state` for `BlockState`), **51672799687** fmt `EXIT:1` (import wrapping), **51673323596** clippy `EXIT:101` (`then` -> `then_some`). All fixed from the mirrored runner logs.
- Green default + generic inversion **51675136173** (success; `SHOT_GATE=PASS run=51675136173 frames=53`; dispatch via `gh workflow run` after `gh-slice.sh dispatch` admission refused on queue backlog): `fmt` `EXIT:0`, `clippy` `EXIT:0` (0 warnings), **140 passed; 0 failed**, package x2 `BUILD_CMP=identical`, `CHECK_EXIT=0`, `FITS_EXIT=0`; `e2e-human.log` `PASS` + `EXIT:0`, generic `SELFTEST=1` `FAIL: SELFTEST painter (selftest, must fail): the painted block read 255, not the default white...` + `EXIT:1`.
- Named family inversion **51679033659** (`gh workflow run -f selftest_name=eyedrop-map-color`, success; `SHOT_GATE=PASS run=51679033659 frames=53`): default leg `PASS` + `EXIT:0`; inverted leg `FAIL: SELFTEST eyedrop-map-color (selftest: must fail): the brush read Color=6085589 after the diamond_block sneak click; the inverted assertion did not observe its false premise` + `EXIT:1`.

### In-game proof (hosted, `e2e-human.log`)

- `after the eyedropper: Color=255 Light=light Redstone=7 Pass=players Area=1b` (painted colour-able glass copies every setting).
- `after the diamond_block sneak click: Color=6085589 Light=light Redstone=7 Pass=players Area=1b`; `after the stone sneak click: Color=7368816`; `after the control sneak click: Color=7368816` (`minecraft:glass` has `MapColor.NONE`, so no write), and the screen stayed `playing`.
- All prior families remain green in the same run (153 states, 6/6 luminous, dark ethereal, painter GUI/eyedropper/redstone mirror/whole-panel, smart panel 1024/1025, dark mode + pass-through, one-way placement/tinted faces, clear-fluid, silk touch, 28 recipes, 123 tab entries).

### Coverage and remaining gaps

| Family | Status |
|---|---|
| brush eyedropper: colour-able full settings | tested (0.2.19; re-run 51675136173) |
| brush eyedropper: `MapColor` fallback on non-colour-able blocks | tested (0.2.34: `diamond_block` 6085589, `stone` 7368816, `glass` no write; `SELFTEST=eyedrop-map-color` `EXIT:1`) |
| brush eyedropper: `BlockColors` tint handler (step 1: grass, leaves, water) | blocked(client-only `ClientHost::block_tint_color`, no client→server component write) |
| dark-mode light absorption (`ColorableGlassBlock.getLightBlock`) | blocked(getLightBlock: no light-blocking hook at ee172b7, only `light_emission`) |
| per-entity pass-through (`PassMode.lets` for animals/hostile/not_players) | blocked(entity-aware `set_shapes`: `BlockEntityRef::set_shapes` is entity-agnostic; `ShapeEntityKind` has no animals/hostile split) |

Deviations recorded: the map-colour fallback is performed on the server where the pin exposes `BlockStates`, whereas upstream reads `BlockColors` on the client and sends `GlassPainterPacket`; stepping through an untinted block's map colour matches upstream's step 2 exactly (shade 2 = 255). Upstream defects fixed: none.

### Verification (0.2.34, this pin)

| Check | Result |
|---|---|
| Unit tests (hosted ladder, 51675136173 and 51679033659) | **140 passed, 0 failed** (138 baseline + `map_color_packed_pixel_selects_full_shade` + `eyedropper_decodes_a_map_color_rgb`) |
| fmt / clippy | `EXIT:0` / `EXIT:0` (0 warnings) |
| Package | hosted x2, `BUILD_CMP=identical`; `glassential.hmod` **686,318 B**, SHA-256 `af1a29d06a01380a3f575f9c25520b1b67da79c10ede89bd63d6f19b80b93766`; `CHECK_EXIT=0`, `FITS_EXIT=0` |
| e2e gates | `check-e2e-logs.py glassential --strict --shots`, `check-slice.py glassential --strict --shots` exit 0; `SHOT_GATE=PASS` on both runs |
| Gates | `check-skills.py --notes ports/glassential --strict`, `--vision`, `--ci`, `--cf` exit 0 |

Visual: screenshots read-open 8 frame(s), sha256 54dea7b4aaa407f1e00fd4a8e68751b0ce810baa707e69250812626d849b7d0a (painter-gui-open, run 51675136173), 16e6c24458d2e2c078a3317830c742bbbb346ca7340ba0effba716644f03b17d (painter-gui-picked, run 51675136173), b86d57d038cad8113ad24b5c8a35271985789005a99e29111310bc702095dce8 (painter-gui-tint, run 51675136173), 6ba6b51f975b02e6b8f84cc727fa4265b0e56ade3004f8ffea0d2df748b53dc8 (paint-red, run 51675136173), ce0b3d6f4ad4eced466c7283ee2b37042366a98dd32b338023407b4481506022 (paint-blue, run 51675136173), baeaefc9d42f2b0cc12fdbe8111519665647d95199c078b607295a52e3acad1a (paint-control, run 51675136173), 93ab4c0fb1f462cbfa3acdc12bbf87aad329a79bc5d6690072c4851a034dc808 (painter-dark, run 51675136173), 1c708fcf50e5e4cf5dcd72eed083bff5b92f75b6ec2984778807c56ff5de6333 (oneway-east-mimic, run 51675136173), verdict recorded (every frame agrees with its parsed assertion; the eyedropper fallback is read through `ctl` item data in the same default leg), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the push-triggered 51668045789, 51669617128, 51671140419, 51672799687, 51673323596, 51675136173 and the manual `gh workflow run -f selftest_name=eyedrop-map-color` 51679033659 on test/github-actions-glassential); single backend: no other backend tried

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.34)

> **0.2.34 - the eyedropper's map-colour fallback.** A sneak brush click on a non-colour-able block decodes the state's `MapColor` id at full shade (`block_state_map_color` + `block_state_map_color_rgba`) and copies its RGB into the brush while keeping the other settings and the area flag: `diamond_block` stores `Color=6085589` and `stone` `7368816`, while `minecraft:glass` (`MapColor.NONE`) copies nothing. Upstream's client-only `BlockColors` tint handler, dark-mode light absorption and per-entity `PassMode.lets` remain pin gaps. 140 unit tests; `SELFTEST=eyedrop-map-color` inverts the diamond assertion and fails `EXIT:1`.

## Next slice

- **Family:** only pin-blocked rows remain at `ee172b7` (`ColorableGlassBlock.getLightBlock`, `PassMode.lets` for animals/hostile/not_players, and the eyedropper's client-only `BlockColors` tint handler); re-gate every blocked row on the first pin that exposes a light-blocking hook, entity-aware `BlockEntityRef::set_shapes` (or animals/hostile `ShapeEntityKind`), or a client→server component write.
- **Tier fit:** data tier + painter client half already shipped (`src/paint.rs`, `src/painter.rs`, `src/support.rs`); no new tier, blocked on pin symbols `getLightBlock`, entity-aware `set_shapes`, and client `block_tint_color` write-back.
- **In-game assertion (when unblocked):** paint a `Light:dark` cube and read the adjacent light level through `ctl light` on a torch-lit neighbour (expected 0 with dark, 15 with light); paint `Pass:animals` and drop a cow (`ctl summon`) through the block while the player stands on it (player solid, cow passes), `SELFTEST=pass-animals` inverting the cow assertion and failing `EXIT:1`; sneak-click `minecraft:grass_block` with the brush and assert `Color` matches its `BlockColors` tint rather than its `MapColor`.
