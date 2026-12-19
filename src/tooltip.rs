//! The item tooltip lines, pure: which carried item shows which upstream
//! `appendHoverText` lines, in which shade.
//!
//! Upstream adds its lines in each block class's `appendHoverText`
//! (`GlassentialBlocks.java:149-211` registrations; lang texts in
//! `en_us.json:124-144`). The three `SimpleGlassBlock` glasses (stone,
//! sandstone, iron) add none. This module is the whole mapping; the client
//! glue in `support` only renders it.

/// The shade upstream styles a line with (`ChatFormatting`): gray for most,
/// dark gray for smart glass' hint, red for the redstone glasses.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Shade {
    /// `ChatFormatting.GRAY`
    Gray,
    /// `ChatFormatting.DARK_GRAY`
    DarkGray,
    /// `ChatFormatting.RED`
    Red,
}

impl Shade {
    /// The `rgba` pack the tooltip lines carry (`0xFF` over the vanilla RGB).
    pub const fn rgba(self) -> u32 {
        match self {
            Shade::Gray => 0xFFAA_AAAA,
            Shade::DarkGray => 0xFF55_5555,
            Shade::Red => 0xFFFF_5555,
        }
    }
}

/// One tooltip line: a lang key and its shade.
pub type Line = (&'static str, Shade);

/// The carried item ids, in upstream registration order (the 24 cubes, then the
/// one-way pair the renderer slice lands).
pub const ITEMS: [&str; 26] = [
    "glassential:glass_dark_ethereal",
    "glassential:glass_dark_ethereal_reverse",
    "glassential:glass_ethereal",
    "glassential:glass_ethereal_reverse",
    "glassential:glass_ghostly",
    "glassential:colorable_glass",
    "glassential:colorable_stained_glass",
    "glassential:glass_light",
    "glassential:glass_light_tinted",
    "glassential:glass_redstone",
    "glassential:glass_redstone_tinted",
    "glassential:smart_glass",
    "glassential:obsidian_glass",
    "glassential:stone_glass",
    "glassential:sandstone_glass",
    "glassential:ice_glass",
    "glassential:iron_glass",
    "glassential:gravity_glass",
    "glassential:clear_fluid_glass",
    "glassential:clear_fluid_fake_glass",
    "glassential:glass_lava_lamp",
    "glassential:glass_lava_lamp_tinted",
    "glassential:glass_glowstone_lamp",
    "glassential:glass_glowstone_lamp_tinted",
    "glassential:one_way_glass",
    "glassential:tinted_one_way_glass",
];

/// The tooltip lines `item_id` shows, in upstream order; empty for the
/// plain glasses and for anything unknown.
pub fn lines_for(item_id: &str) -> Vec<Line> {
    use Shade::{DarkGray, Gray, Red};
    match item_id {
        "glassential:glass_dark_ethereal" | "glassential:glass_dark_ethereal_reverse" => {
            vec![("tooltip.glassential.dark", Gray)]
        }
        "glassential:glass_ethereal" => vec![("tooltip.glassential.ethereal", Gray)],
        "glassential:glass_ethereal_reverse" => {
            vec![("tooltip.glassential.ethereal_reverse", Gray)]
        }
        "glassential:glass_ghostly" => vec![("tooltip.glassential.ghostly", Gray)],
        "glassential:colorable_glass" | "glassential:colorable_stained_glass" => {
            vec![("tooltip.glassential.colorable", Gray)]
        }
        "glassential:glass_light"
        | "glassential:glass_light_tinted"
        | "glassential:glass_glowstone_lamp"
        | "glassential:glass_glowstone_lamp_tinted" => vec![("tooltip.glassential.light", Gray)],
        "glassential:glass_redstone" | "glassential:glass_redstone_tinted" => {
            vec![("tooltip.glassential.redstone", Red)]
        }
        "glassential:smart_glass" => vec![
            ("tooltip.glassential.smart", Gray),
            ("tooltip.glassential.smart.panel", Gray),
            ("tooltip.glassential.smart.hint", DarkGray),
        ],
        "glassential:obsidian_glass" => vec![("tooltip.glassential.protected", Gray)],
        "glassential:ice_glass" => vec![("tooltip.glassential.ice", Gray)],
        "glassential:gravity_glass" => vec![("tooltip.glassential.gravity", Gray)],
        "glassential:clear_fluid_glass" => vec![("tooltip.glassential.clear_fluid", Gray)],
        "glassential:clear_fluid_fake_glass" => vec![
            ("tooltip.glassential.clear_fluid", Gray),
            ("tooltip.glassential.ethereal", Gray),
        ],
        "glassential:glass_lava_lamp" | "glassential:glass_lava_lamp_tinted" => {
            vec![("tooltip.glassential.lava_lamp", Gray)]
        }
        "glassential:one_way_glass" | "glassential:tinted_one_way_glass" => vec![
            ("tooltip.glassential.one_way", Gray),
            ("tooltip.glassential.one_way.hint", Gray),
        ],
        _ => Vec::new(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn keys(item: &str) -> Vec<&'static str> {
        lines_for(item).iter().map(|(key, _)| *key).collect()
    }

    #[test]
    fn the_lava_lamps_show_the_burn_line() {
        for id in [
            "glassential:glass_lava_lamp",
            "glassential:glass_lava_lamp_tinted",
        ] {
            assert_eq!(
                lines_for(id),
                vec![("tooltip.glassential.lava_lamp", Shade::Gray)],
                "{id}"
            );
        }
    }

    #[test]
    fn the_glowstone_lamps_show_the_light_line_not_the_burn() {
        for id in [
            "glassential:glass_glowstone_lamp",
            "glassential:glass_glowstone_lamp_tinted",
            "glassential:glass_light",
            "glassential:glass_light_tinted",
        ] {
            assert_eq!(keys(id), vec!["tooltip.glassential.light"], "{id}");
        }
    }

    #[test]
    fn the_plain_glasses_show_no_lines() {
        for id in [
            "glassential:stone_glass",
            "glassential:sandstone_glass",
            "glassential:iron_glass",
            "glassential:not_a_glass",
            "minecraft:stone",
        ] {
            assert!(
                lines_for(id).is_empty(),
                "{id} should have no tooltip lines"
            );
        }
    }

    #[test]
    fn smart_glass_shows_its_three_lines_in_order_and_shade() {
        assert_eq!(
            lines_for("glassential:smart_glass"),
            vec![
                ("tooltip.glassential.smart", Shade::Gray),
                ("tooltip.glassential.smart.panel", Shade::Gray),
                ("tooltip.glassential.smart.hint", Shade::DarkGray),
            ]
        );
    }

    #[test]
    fn the_redstone_glasses_show_the_red_line() {
        for id in [
            "glassential:glass_redstone",
            "glassential:glass_redstone_tinted",
        ] {
            assert_eq!(
                lines_for(id),
                vec![("tooltip.glassential.redstone", Shade::Red)],
                "{id}"
            );
        }
    }

    #[test]
    fn the_collision_glasses_show_their_own_lines() {
        assert_eq!(
            keys("glassential:glass_dark_ethereal"),
            vec!["tooltip.glassential.dark"]
        );
        assert_eq!(
            keys("glassential:glass_dark_ethereal_reverse"),
            vec!["tooltip.glassential.dark"]
        );
        assert_eq!(
            keys("glassential:glass_ethereal"),
            vec!["tooltip.glassential.ethereal"]
        );
        assert_eq!(
            keys("glassential:glass_ethereal_reverse"),
            vec!["tooltip.glassential.ethereal_reverse"]
        );
        assert_eq!(
            keys("glassential:glass_ghostly"),
            vec!["tooltip.glassential.ghostly"]
        );
        assert_eq!(
            keys("glassential:gravity_glass"),
            vec!["tooltip.glassential.gravity"]
        );
    }

    #[test]
    fn the_rest_show_their_class_lines() {
        assert_eq!(
            keys("glassential:colorable_glass"),
            vec!["tooltip.glassential.colorable"]
        );
        assert_eq!(
            keys("glassential:colorable_stained_glass"),
            vec!["tooltip.glassential.colorable"]
        );
        assert_eq!(
            keys("glassential:obsidian_glass"),
            vec!["tooltip.glassential.protected"]
        );
        assert_eq!(
            keys("glassential:ice_glass"),
            vec!["tooltip.glassential.ice"]
        );
        assert_eq!(
            keys("glassential:clear_fluid_glass"),
            vec!["tooltip.glassential.clear_fluid"]
        );
        assert_eq!(
            keys("glassential:clear_fluid_fake_glass"),
            vec![
                "tooltip.glassential.clear_fluid",
                "tooltip.glassential.ethereal"
            ]
        );
        assert_eq!(
            keys("glassential:one_way_glass"),
            vec![
                "tooltip.glassential.one_way",
                "tooltip.glassential.one_way.hint"
            ]
        );
    }

    #[test]
    fn every_carried_item_is_known_exactly_once() {
        assert_eq!(ITEMS.len(), 26);
        let mut seen = std::collections::HashSet::new();
        for id in ITEMS {
            assert!(seen.insert(id), "{id} listed twice");
        }
    }

    #[test]
    fn shades_pack_as_opaque_rgba() {
        assert_eq!(Shade::Gray.rgba(), 0xFFAA_AAAA);
        assert_eq!(Shade::DarkGray.rgba(), 0xFF55_5555);
        assert_eq!(Shade::Red.rgba(), 0xFFFF_5555);
    }
}
