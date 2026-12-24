//! The colour-able painter: the pure rule shared by the brush and the renderer.
//!
//! Upstream keeps one `ColorableGlassBlockEntity` on the twelve colour-able
//! blocks (`ColorableGlassBlock.java`, the pane/slab/stairs/door/trapdoor
//! twins) and stores a `GlassSettings` record on it
//! (`blocks/entity/GlassSettings.java`): an RGB `color`, a light mode, a
//! redstone strength, a pass-through mode and an invisible flag. The
//! `glass_painter` brush carries the same record in its
//! `minecraft:custom_data` component (`GlassPainterItem.settings`) and
//! `ColorableGlass.paint` writes it onto every painted block entity.
//!
//! This slice carries the **colour** half: the brush's stored colour, the
//! block entity's saved `Color`, and the tint the client multiplies the two
//! full-cube colour-able glasses by. The other settings (light, redstone,
//! pass-through, invisible) and the GUI that configures the brush stay
//! recorded gaps; the pure rules here are what both halves agree on.

/// The saved key of the colour on a colour-able block entity and on the
/// brush (`GlassSettings.COLOR`, written by `GlassSettings::save`).
pub const COLOR: &str = "Color";

/// The colour a block renders with when none is stored: `GlassSettings.DEFAULT`'s
/// white, which multiplies a texture unchanged.
pub const DEFAULT: u32 = 0xFF_FFFF;

/// The RGB mask: `GlassSettings`' compact constructor keeps the low 24 bits
/// (`color &= 0xFFFFFF`).
pub const MASK: u32 = 0xFF_FFFF;

/// The twelve blocks the colour-able block entity is attached to, as upstream
/// registers them on one `COLORABLE_GLASS` block entity type
/// (`GlassentialBlockEntities.java:34-50`).
pub const COLORABLE: [&str; 12] = [
    "glassential:colorable_glass",
    "glassential:colorable_stained_glass",
    "glassential:colorable_glass_pane",
    "glassential:colorable_stained_glass_pane",
    "glassential:colorable_glass_stairs",
    "glassential:colorable_glass_slab",
    "glassential:colorable_glass_door",
    "glassential:colorable_glass_trapdoor",
    "glassential:colorable_stained_glass_stairs",
    "glassential:colorable_stained_glass_slab",
    "glassential:colorable_stained_glass_door",
    "glassential:colorable_stained_glass_trapdoor",
];

/// The two full cubes, the blocks whose whole model the block entity renderer
/// draws (so it can wear the stored tint); the ten shapes keep their static
/// model.
pub const TINTED_CUBES: [&str; 2] = [
    "glassential:colorable_glass",
    "glassential:colorable_stained_glass",
];

/// Whether `block_id` is one of the twelve carried colour-able blocks.
pub fn is_colorable(block_id: &str) -> bool {
    COLORABLE.contains(&block_id)
}

/// Whether `block_id` is one of the two full cubes the tinted block entity
/// renderer draws.
pub fn is_tinted_cube(block_id: &str) -> bool {
    TINTED_CUBES.contains(&block_id)
}

/// Upstream's `ColorableGlass.MAX_PANEL_SIZE`: the most cells one whole-panel
/// click walks.
pub const MAX_PANEL: usize = 1024;

/// The six face steps of the panel walk, in the order it visits them.
const FACES: [[i32; 3]; 6] = [
    [0, -1, 0],
    [0, 1, 0],
    [0, 0, -1],
    [0, 0, 1],
    [-1, 0, 0],
    [1, 0, 0],
];

/// The cells one paint click covers: `origin` alone, or with `whole` the
/// face-connected panel of cells `same` accepts, at most `max` of them
/// (upstream's `ColorableGlass.paint` walk, `:114-131`).
///
/// `same` is asked per cell in walk order and is the caller's block test (its
/// `getBlockState(pos).is(block)`, plus `Level.isLoaded`); a cell it refuses
/// ends that branch of the walk. The order is breadth-first from the origin, so
/// the origin is always first and the result is deterministic.
pub fn panel(
    origin: [i32; 3],
    whole: bool,
    max: usize,
    mut same: impl FnMut([i32; 3]) -> bool,
) -> Vec<[i32; 3]> {
    if !whole {
        return vec![origin];
    }
    let mut targets = Vec::new();
    let mut queue = std::collections::VecDeque::from([origin]);
    let mut visited = std::collections::HashSet::from([origin]);
    while let Some(pos) = queue.pop_front() {
        if targets.len() >= max {
            break;
        }
        if !same(pos) {
            continue;
        }
        targets.push(pos);
        for face in FACES {
            let next = [pos[0] + face[0], pos[1] + face[1], pos[2] + face[2]];
            if visited.insert(next) {
                queue.push_back(next);
            }
        }
    }
    targets
}

/// Adds the other half of every painted door `other_half` names, after the walk
/// (upstream `ColorableGlass.paint`, `:133-141`): a door is two blocks, and the
/// set may exceed the panel cap by one per painted door half. Each cell is
/// painted once.
pub fn with_door_halves(
    cells: &[[i32; 3]],
    mut other_half: impl FnMut([i32; 3]) -> Option<[i32; 3]>,
) -> Vec<[i32; 3]> {
    let mut all = cells.to_vec();
    for pos in cells {
        let Some(other) = other_half(*pos) else {
            continue;
        };
        if !all.contains(&other) {
            all.push(other);
        }
    }
    all
}

/// The colour a brush paints with: its stored colour masked to RGB, or `None`
/// when it has none.
///
/// Upstream's `GlassPainterItem.isConfigured` is exactly "the tag has a
/// `Color`", and `useOn` answers `PASS` without one, so an unconfigured brush
/// paints nothing. `None` is that case; a stored value is masked as
/// `GlassSettings` masks it.
pub fn brush_colour(stored: Option<u32>) -> Option<u32> {
    stored.map(|colour| colour & MASK)
}

/// The colour the client multiplies a tinted face by: the stored colour, or
/// [`DEFAULT`] (white, no change) when none is stored.
pub fn tint(stored: Option<u32>) -> u32 {
    stored.map_or(DEFAULT, |colour| colour & MASK)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A one-block paint covers the origin alone, whatever the panel rule says.
    #[test]
    fn a_single_paint_covers_only_the_origin() {
        assert_eq!(
            panel([3, 4, 5], false, MAX_PANEL, |_| true),
            vec![[3, 4, 5]],
            "Area:0b is one cell even in an endless accepted region"
        );
    }

    /// The whole-panel walk is the face-connected run of accepted cells, from
    /// whichever cell it starts.
    #[test]
    fn a_panel_is_the_face_connected_run() {
        let line = |pos: [i32; 3]| matches!(pos, [0, 0, 0] | [1, 0, 0] | [2, 0, 0]);
        assert_eq!(
            panel([0, 0, 0], true, MAX_PANEL, line),
            vec![[0, 0, 0], [1, 0, 0], [2, 0, 0]],
            "the run is walked from its first cell"
        );
        assert_eq!(
            panel([2, 0, 0], true, MAX_PANEL, line),
            vec![[2, 0, 0], [1, 0, 0], [0, 0, 0]],
            "the same run from its other end"
        );
        // A refused cell separates two runs: the walk does not cross it.
        let two_runs = |pos: [i32; 3]| pos == [0, 0, 0] || pos == [2, 0, 0];
        assert_eq!(panel([0, 0, 0], true, MAX_PANEL, two_runs), vec![[0, 0, 0]]);
    }

    /// Only faces connect: a diagonal neighbour of the origin is not in its panel.
    #[test]
    fn a_diagonal_neighbour_does_not_connect() {
        let diagonal = |pos: [i32; 3]| pos == [0, 0, 0] || pos == [1, 1, 1];
        assert_eq!(panel([0, 0, 0], true, MAX_PANEL, diagonal), vec![[0, 0, 0]]);
    }

    /// The walk stops at the cap, with every cell once; a cap above the region
    /// takes it whole.
    #[test]
    fn a_panel_stops_at_the_cap() {
        let cube = |pos: [i32; 3]| pos.iter().all(|axis| (0..5).contains(axis));
        let capped = panel([0, 0, 0], true, 100, cube);
        assert_eq!(capped.len(), 100, "exactly the cap");
        let unique: std::collections::HashSet<[i32; 3]> = capped.iter().copied().collect();
        assert_eq!(unique.len(), 100, "every cell once");
        assert_eq!(
            panel([0, 0, 0], true, MAX_PANEL, cube).len(),
            125,
            "the whole 5x5x5"
        );
        assert_eq!(
            panel([0, 0, 0], true, 0, cube),
            Vec::<[i32; 3]>::new(),
            "a zero cap paints nothing"
        );
    }

    /// The other half of a painted door is painted too, once, after the walk.
    #[test]
    fn a_painted_door_half_paints_the_other() {
        let other = |pos: [i32; 3]| match pos {
            [0, 0, 0] => Some([0, 1, 0]),
            [0, 1, 0] => Some([0, 0, 0]),
            _ => None,
        };
        assert_eq!(
            with_door_halves(&[[0, 0, 0]], other),
            vec![[0, 0, 0], [0, 1, 0]],
            "the other half follows the painted one"
        );
        assert_eq!(
            with_door_halves(&[[0, 0, 0], [0, 1, 0]], other),
            vec![[0, 0, 0], [0, 1, 0]],
            "both halves walked: no duplicate"
        );
        assert_eq!(
            with_door_halves(&[[0, 0, 0], [5, 5, 5]], other),
            vec![[0, 0, 0], [5, 5, 5], [0, 1, 0]],
            "non-door cells are unchanged"
        );
    }

    /// The render tint of an unpainted block is white: the texture unchanged.
    #[test]
    fn the_default_tint_is_white() {
        assert_eq!(tint(None), DEFAULT, "no stored colour renders as white");
        assert_eq!(DEFAULT, 0xFF_FFFF);
    }

    /// A stored colour reaches the renderer and the brush masked to 24 bits,
    /// as `GlassSettings` masks it.
    #[test]
    fn a_stored_colour_is_masked_to_rgb() {
        assert_eq!(
            tint(Some(0x1FF_1234)),
            0xFF_1234,
            "the alpha byte is dropped"
        );
        assert_eq!(brush_colour(Some(0x1FF_1234)), Some(0xFF_1234));
        assert_eq!(tint(Some(0xFF_0000)), 0xFF_0000, "red passes unchanged");
    }

    /// An unconfigured brush paints nothing (upstream `isConfigured` / `PASS`).
    #[test]
    fn an_unconfigured_brush_paints_nothing() {
        assert_eq!(brush_colour(None), None);
        assert_eq!(
            brush_colour(Some(0)),
            Some(0),
            "black is a configured colour"
        );
    }

    /// The family is exactly the twelve carried blocks, and nothing else.
    #[test]
    fn only_the_twelve_declared_blocks_are_colorable() {
        for id in COLORABLE {
            assert!(is_colorable(id), "{id} is carried");
        }
        assert!(
            !is_colorable("glassential:glass_ethereal"),
            "not colour-able"
        );
        assert!(!is_colorable("minecraft:glass"), "another mod's block");
        assert!(!is_colorable(""), "the empty id");
    }

    /// The renderer draws exactly the two cubes; the shapes keep their model.
    #[test]
    fn the_two_cubes_draw_through_the_block_entity() {
        assert!(is_tinted_cube("glassential:colorable_glass"));
        assert!(is_tinted_cube("glassential:colorable_stained_glass"));
        assert!(!is_tinted_cube("glassential:colorable_glass_stairs"));
        assert!(!is_tinted_cube("glassential:colorable_glass_pane"));
        assert!(!is_tinted_cube("minecraft:glass"));
    }

    /// Every carried declaration is a colour-able block and declares the
    /// `lit` state property upstream mirrors a glowing setting into
    /// (`ColorableGlass.addProperties` adds it to every colour-able class).
    #[test]
    fn the_declarations_are_the_carried_colorable_blocks() {
        let declarations: [(&str, &str); 12] = [
            (
                "colorable_glass",
                include_str!("../data/glassential/horizon/block/colorable_glass.json"),
            ),
            (
                "colorable_stained_glass",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass.json"),
            ),
            (
                "colorable_glass_pane",
                include_str!("../data/glassential/horizon/block/colorable_glass_pane.json"),
            ),
            (
                "colorable_stained_glass_pane",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass_pane.json"),
            ),
            (
                "colorable_glass_stairs",
                include_str!("../data/glassential/horizon/block/colorable_glass_stairs.json"),
            ),
            (
                "colorable_glass_slab",
                include_str!("../data/glassential/horizon/block/colorable_glass_slab.json"),
            ),
            (
                "colorable_glass_door",
                include_str!("../data/glassential/horizon/block/colorable_glass_door.json"),
            ),
            (
                "colorable_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/colorable_glass_trapdoor.json"),
            ),
            (
                "colorable_stained_glass_stairs",
                include_str!(
                    "../data/glassential/horizon/block/colorable_stained_glass_stairs.json"
                ),
            ),
            (
                "colorable_stained_glass_slab",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass_slab.json"),
            ),
            (
                "colorable_stained_glass_door",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass_door.json"),
            ),
            (
                "colorable_stained_glass_trapdoor",
                include_str!(
                    "../data/glassential/horizon/block/colorable_stained_glass_trapdoor.json"
                ),
            ),
        ];
        for (name, text) in declarations {
            assert!(
                is_colorable(&format!("glassential:{name}")),
                "{name} is not in COLORABLE"
            );
            assert!(
                text.contains("\"template\""),
                "{name} is not a template declaration: {text}"
            );
            assert!(
                text.contains("\"lit\""),
                "{name} no longer declares the lit property: {text}"
            );
            assert!(
                text.contains("\n  \"shapes_from_block_entity\": true"),
                "{name} does not declare top-level shapes_from_block_entity: {text}"
            );
        }
    }
}
