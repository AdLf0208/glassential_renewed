//! The colour-able painter's light half: the `Light` setting and the light it answers.
//!
//! Upstream stores the setting on the same `GlassSettings` record as the colour
//! (`ColorableGlassBlockEntity`), as one of `LightMode`'s lowercase names
//! (`none`, `light`, `dark`; `GlassSettings.LightMode`), and mirrors it into the
//! `lit`/`dark` block-state properties. `ColorableGlass.lightLevel` is 15 for
//! `LIT`, and `ColorableGlassBlock.getLightEmission` also answers 15 when the
//! block entity still holds `LIGHT` (blocks painted before the state was kept
//! in sync). At this pin the emission is answered by the `light_emission` Part
//! hook for a block declaring `dynamic_light`, so this module is the rule it
//! reads: the stored name, the mode it means, and the level it emits.
//!
//! `DARK` blocks light upstream (`getLightBlock` 15). That is not what
//! `light_emission` decides (it replaces a cell's emission) and content 0.2 has
//! no per-position light-blocking declaration, so `DARK` is stored and read
//! back but emits nothing; recorded as a gap in `notes.md`.

/// The saved key of the light mode on a colour-able block entity and on the
/// brush (`GlassSettings.LIGHT`).
pub const LIGHT: &str = "Light";

/// What a `LIGHT` cell emits (`ColorableGlass.lightLevel`: `LIT ? 15 : 0`).
pub const LIGHT_LEVEL: u8 = 15;

/// Upstream's `GlassSettings.LightMode`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    /// No light change: the cell keeps the state's own emission.
    None,
    /// Emits [`LIGHT_LEVEL`].
    Light,
    /// Blocks light upstream; emits nothing through `light_emission`.
    Dark,
}

impl Mode {
    /// The mode a stored name means; an absent or unknown name is `None`
    /// (`LightMode.byName` falls back to `NONE`).
    pub fn parse(stored: Option<&str>) -> Self {
        match stored {
            Some("light") => Self::Light,
            Some("dark") => Self::Dark,
            _ => Self::None,
        }
    }

    /// The name the mode is saved as (`LightMode.serializedName`, lowercase).
    pub fn name(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::Light => "light",
            Self::Dark => "dark",
        }
    }

    /// The emission this mode answers through `light_emission`: the level for
    /// `Light`, nothing for the others (their cell keeps the state's light).
    pub fn emission(self) -> Option<u8> {
        match self {
            Self::Light => Some(LIGHT_LEVEL),
            Self::None | Self::Dark => None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The saved names are upstream's lowercase serialized names, and an
    /// absent or unknown value means no light change (as `byName` falls back).
    #[test]
    fn a_stored_mode_parses_by_its_saved_name() {
        assert_eq!(Mode::parse(Some("light")), Mode::Light);
        assert_eq!(Mode::parse(Some("dark")), Mode::Dark);
        assert_eq!(Mode::parse(Some("none")), Mode::None);
        assert_eq!(Mode::parse(None), Mode::None);
        assert_eq!(
            Mode::parse(Some("LIGHT")),
            Mode::None,
            "the names are lowercase; an unknown one is none"
        );
    }

    /// Every mode round-trips through the name it is saved as.
    #[test]
    fn the_saved_names_round_trip() {
        for mode in [Mode::None, Mode::Light, Mode::Dark] {
            assert_eq!(Mode::parse(Some(mode.name())), mode, "{mode:?}");
        }
        assert_eq!(Mode::Light.name(), "light");
    }

    /// Exactly the light mode emits, at the state's own level rule: 15.
    #[test]
    fn only_the_light_mode_emits() {
        assert_eq!(Mode::Light.emission(), Some(LIGHT_LEVEL));
        assert_eq!(LIGHT_LEVEL, 15);
        assert_eq!(Mode::None.emission(), None, "no change: the state's light");
        assert_eq!(
            Mode::Dark.emission(),
            None,
            "dark blocks light, it does not emit"
        );
    }

    /// The twelve colour-able declarations and their carried JSON text.
    fn declarations() -> [(&'static str, &'static str); 12] {
        [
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
        ]
    }

    /// Every colour-able declaration asks the `light_emission` Part: the
    /// `dynamic_light` property is what makes the light engine ask a block's
    /// parts at all (`content_declarations.rs`), so a regenerated declaration
    /// that lost it fails here instead of silently going dark.
    #[test]
    fn every_carried_colourable_declaration_declares_dynamic_light() {
        for (name, text) in declarations() {
            assert!(
                crate::paint::is_colorable(&format!("glassential:{name}")),
                "{name} is not a colour-able block"
            );
            assert!(
                text.contains("\"dynamic_light\": true"),
                "{name} does not declare dynamic_light: {text}"
            );
        }
    }

    /// Every colour-able declaration carries upstream's `lit` boolean state
    /// property: `ColorableGlass.addProperties` adds it to every colour-able
    /// class (cube, pane, slab, stairs, door, trapdoor), and the light engine
    /// re-asks a block's parts only when its state changes. A block that stores
    /// the light mode but cannot mirror it into a state property keeps the
    /// stale answer `check_light` alone never refreshes (the 0.2.16 measured
    /// gap on the ten shapes).
    #[test]
    fn every_carried_colourable_declaration_mirrors_its_light_into_a_lit_state() {
        for (name, text) in declarations() {
            assert!(
                text.contains("\"lit\""),
                "{name} declares no lit state property: {text}"
            );
        }
    }
}
