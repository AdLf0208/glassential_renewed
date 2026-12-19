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
        }
    }
}
