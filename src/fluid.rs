//! The clear-fluid glasses' fluid-face occlusion: the pure rule that decides it.
//!
//! Upstream's `ClearFluidGlassBlock`/`ClearFluidFakeGlassBlock` answer a
//! `getOcclusionShape` with a 0.01-thick plate on every side whose neighbour
//! fluid is in `#glassential:clear_fluid_glass_fluids`
//! (`ClearFluidGlassBlock.java:129-146`), a tag its datagen fills with
//! `#minecraft:water` (`GlassentialFluid.java:23`). The plate is what stops the
//! fluid's face toward the glass from drawing.
//!
//! The pin asks a block Part once per state, fluid and direction
//! (`should_hide_adjacent_fluid_face`) and folds the answers into a per-state+
//! fluid bitmask the mesher reads. Upstream's plate toward a side exists exactly
//! when a tagged fluid is on that side, and the question is asked only at a face
//! a fluid draws toward the block, so the whole decision is [`hides_face`]: the
//! fluid is in the tag. Neither the glass's six booleans nor the direction
//! changes it.

/// The fluid tag the two clear-fluid glasses hide faces of
/// (`GlassentialTags.Fluids.CLEAR_FLUID_GLASS_FLUIDS_TAG`, `GlassentialTags.java:60`).
pub const CLEAR_FLUID_TAG: &str = "glassential:clear_fluid_glass_fluids";

/// The tag's only member: `#minecraft:water` (`GlassentialFluid.java:23`).
pub const WATER: &str = "minecraft:water";

/// Whether a clear-fluid glass hides the face `fluid` draws toward it.
///
/// Every water state, a source or a flowing one, has the same fluid id, so the
/// test is on the id and not on the amount.
pub fn hides_face(fluid: &str) -> bool {
    fluid == WATER
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The tagged fluid is hidden; an untagged one is not, whatever its name looks like.
    #[test]
    fn only_the_tagged_fluid_is_hidden() {
        assert!(hides_face(WATER), "water, the tag's member");
        assert!(!hides_face("minecraft:lava"), "lava is not in the tag");
        assert!(
            !hides_face("horizon:water"),
            "another namespace's water is not"
        );
        assert!(!hides_face(""), "the empty fluid draws no face to hide");
    }

    /// The carried tag is what the rule assumes: it names `#minecraft:water`.
    #[test]
    fn the_carried_tag_names_water() {
        let tag = include_str!("../data/glassential/tags/fluid/clear_fluid_glass_fluids.json");
        assert!(
            tag.contains("\"#minecraft:water\""),
            "the fluid tag no longer names #minecraft:water: {tag}"
        );
        assert_eq!(WATER, "minecraft:water", "the rule hides the tag's member");
    }
}
