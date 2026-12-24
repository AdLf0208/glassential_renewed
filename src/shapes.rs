//! The shape registry, pure: the panes, slabs, doors and trapdoors this port
//! carries, their vanilla templates and tabs.
//!
//! Upstream registers the functional shapes in `GlassentialBlocks.java`
//! (panes :306-326, slabs :332-348, doors :214-232/:334-342/:377, trapdoors
//! :260-276/:336-344/:398). The wood-glass and dyed door/trapdoor sets are a
//! later slice (same templates, separate parity batch). Each declaration in
//! `data/glassential/horizon/block/` copies its template's class and states;
//! this table is the pure model the declaration tests pin.

/// Which creative tab a shape's item sits in (upstream `isSimpleBlock`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Tab {
    /// `glassential:glassential_tab` (the functional tab).
    Functional,
    /// `glassential:glassential_tab_misc` (the blocks tab).
    Blocks,
}

/// One carried shape and the vanilla template whose class it copies.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Shape {
    /// `<mod id>:<path>`.
    pub id: &'static str,
    /// The vanilla block whose behaviour and states it copies.
    pub template: &'static str,
    /// Its creative tab.
    pub tab: Tab,
}

/// The landed shapes, in upstream registration order.
pub const SHAPES: [Shape; 96] = [
    // Panes (`GlassentialBlocks.java:306-326`).
    Shape {
        id: "glassential:glass_dark_ethereal_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_dark_ethereal_reverse_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_ethereal_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_ethereal_reverse_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_redstone_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_redstone_tinted_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_ghostly_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_light_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_light_tinted_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_glass_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_stained_glass_pane",
        template: "minecraft:glass_pane",
        tab: Tab::Functional,
    },
    // Slabs (`GlassentialBlocks.java:332-348`).
    Shape {
        id: "glassential:colorable_glass_slab",
        template: "minecraft:stone_slab",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_stained_glass_slab",
        template: "minecraft:stone_slab",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:glass_slab",
        template: "minecraft:stone_slab",
        tab: Tab::Blocks,
    },
    // Doors (`GlassentialBlocks.java:214-232`, `:334-342`, `:377`).
    Shape {
        id: "glassential:glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:dark_ethereal_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:dark_ethereal_reverse_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ethereal_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ethereal_reverse_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:light_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:redstone_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ghostly_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:obsidian_door",
        template: "minecraft:iron_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_stained_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:tinted_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    // Trapdoors (`GlassentialBlocks.java:260-276`, `:336-344`, `:398`).
    Shape {
        id: "glassential:glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:dark_ethereal_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:dark_ethereal_reverse_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ethereal_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ethereal_reverse_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:redstone_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:ghostly_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:light_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:obsidian_trapdoor",
        template: "minecraft:iron_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_stained_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:tinted_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:oak_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:spruce_glass_door",
        template: "minecraft:spruce_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:birch_glass_door",
        template: "minecraft:birch_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:acacia_glass_door",
        template: "minecraft:acacia_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:jungle_glass_door",
        template: "minecraft:jungle_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:dark_oak_glass_door",
        template: "minecraft:dark_oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:crimson_glass_door",
        template: "minecraft:crimson_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:warped_glass_door",
        template: "minecraft:warped_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:iron_glass_door",
        template: "minecraft:iron_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:mangrove_glass_door",
        template: "minecraft:mangrove_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:bamboo_glass_door",
        template: "minecraft:bamboo_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:cherry_glass_door",
        template: "minecraft:cherry_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:oak_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:spruce_glass_trapdoor",
        template: "minecraft:spruce_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:birch_glass_trapdoor",
        template: "minecraft:birch_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:acacia_glass_trapdoor",
        template: "minecraft:acacia_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:jungle_glass_trapdoor",
        template: "minecraft:jungle_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:dark_oak_glass_trapdoor",
        template: "minecraft:dark_oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:crimson_glass_trapdoor",
        template: "minecraft:crimson_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:warped_glass_trapdoor",
        template: "minecraft:warped_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:iron_glass_trapdoor",
        template: "minecraft:iron_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:mangrove_glass_trapdoor",
        template: "minecraft:mangrove_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:bamboo_glass_trapdoor",
        template: "minecraft:bamboo_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:cherry_glass_trapdoor",
        template: "minecraft:cherry_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:black_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:blue_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:brown_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:cyan_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:gray_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:green_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:light_blue_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:light_gray_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:lime_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:magenta_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:orange_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:pink_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:purple_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:red_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:white_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:yellow_glass_door",
        template: "minecraft:oak_door",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:black_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:blue_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:brown_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:cyan_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:gray_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:green_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:light_blue_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:light_gray_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:lime_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:magenta_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:orange_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:pink_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:purple_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:red_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:white_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:yellow_glass_trapdoor",
        template: "minecraft:oak_trapdoor",
        tab: Tab::Blocks,
    },
    Shape {
        id: "glassential:colorable_glass_stairs",
        template: "minecraft:oak_stairs",
        tab: Tab::Functional,
    },
    Shape {
        id: "glassential:colorable_stained_glass_stairs",
        template: "minecraft:oak_stairs",
        tab: Tab::Functional,
    },
];

/// The state property names each shape family declares (template states):
/// panes connect by face and can be waterlogged; doors stand in two halves.
pub const PANE_STATES: [&str; 5] = ["north", "south", "east", "west", "waterlogged"];
/// Door states (`half` lower/upper is placement-made by the engine).
pub const DOOR_STATES: [&str; 5] = ["facing", "half", "hinge", "open", "powered"];
/// Trapdoor states.
pub const TRAPDOOR_STATES: [&str; 5] = ["facing", "open", "half", "powered", "waterlogged"];
/// Slab states.
pub const SLAB_STATES: [&str; 2] = ["type", "waterlogged"];
/// Stair states.
pub const STAIR_STATES: [&str; 4] = ["facing", "half", "shape", "waterlogged"];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ninety_six_shapes_are_carried() {
        assert_eq!(SHAPES.len(), 96);
    }

    #[test]
    fn the_two_colorable_stairs_copy_the_stair_class() {
        for id in [
            "glassential:colorable_glass_stairs",
            "glassential:colorable_stained_glass_stairs",
        ] {
            let stair = SHAPES
                .iter()
                .find(|s| s.id == id)
                .unwrap_or_else(|| panic!("missing {id}"));
            assert_eq!(stair.template, "minecraft:oak_stairs", "{id}");
            assert_eq!(stair.tab, Tab::Functional, "{id}");
        }
    }

    #[test]
    fn every_wood_has_a_glass_door_and_trapdoor_on_its_own_template() {
        for wood in [
            "oak", "spruce", "birch", "acacia", "jungle", "dark_oak", "crimson", "warped", "iron",
            "mangrove", "bamboo", "cherry",
        ] {
            let door = SHAPES
                .iter()
                .find(|s| s.id == format!("glassential:{wood}_glass_door"))
                .unwrap_or_else(|| panic!("missing {wood} glass door"));
            assert_eq!(
                door.template,
                format!("minecraft:{wood}_door"),
                "{wood} door"
            );
            let trap = SHAPES
                .iter()
                .find(|s| s.id == format!("glassential:{wood}_glass_trapdoor"))
                .unwrap_or_else(|| panic!("missing {wood} glass trapdoor"));
            assert_eq!(
                trap.template,
                format!("minecraft:{wood}_trapdoor"),
                "{wood} trapdoor"
            );
        }
    }

    #[test]
    fn every_dye_colour_has_a_door_and_trapdoor_on_the_oak_templates() {
        for colour in [
            "black",
            "blue",
            "brown",
            "cyan",
            "gray",
            "green",
            "light_blue",
            "light_gray",
            "lime",
            "magenta",
            "orange",
            "pink",
            "purple",
            "red",
            "white",
            "yellow",
        ] {
            for suffix in ["door", "trapdoor"] {
                let shape = SHAPES
                    .iter()
                    .find(|s| s.id == format!("glassential:{colour}_glass_{suffix}"))
                    .unwrap_or_else(|| panic!("missing {colour} glass {suffix}"));
                assert_eq!(
                    shape.template,
                    format!("minecraft:oak_{suffix}"),
                    "{colour} {suffix}"
                );
            }
        }
    }

    #[test]
    fn every_shape_id_is_namespaced_unique_and_classed() {
        let mut seen = std::collections::HashSet::new();
        for shape in SHAPES {
            assert!(shape.id.starts_with("glassential:"), "{}", shape.id);
            assert!(seen.insert(shape.id), "{} listed twice", shape.id);
            let template = shape.template;
            assert!(
                template == "minecraft:glass_pane"
                    || template == "minecraft:stone_slab"
                    || template.ends_with("_door")
                    || template.ends_with("_trapdoor")
                    || template.ends_with("_stairs"),
                "{} has unexpected template {template}",
                shape.id
            );
        }
    }

    #[test]
    fn the_pane_family_is_the_eleven_registered_panes() {
        let panes: Vec<&str> = SHAPES
            .iter()
            .filter(|s| s.template.ends_with("glass_pane"))
            .map(|s| s.id)
            .collect();
        assert_eq!(panes.len(), 11, "{panes:?}");
    }

    #[test]
    fn the_slab_family_is_glass_and_the_two_colorable_slabs() {
        let slabs: Vec<&str> = SHAPES
            .iter()
            .filter(|s| s.template == "minecraft:stone_slab")
            .map(|s| s.id)
            .collect();
        assert_eq!(
            slabs,
            vec![
                "glassential:colorable_glass_slab",
                "glassential:colorable_stained_glass_slab",
                "glassential:glass_slab",
            ]
        );
    }

    #[test]
    fn only_the_obsidian_pair_and_iron_wood_copy_the_iron_templates() {
        let iron: Vec<&str> = SHAPES
            .iter()
            .filter(|s| s.template.contains("iron"))
            .map(|s| s.id)
            .collect();
        assert_eq!(
            iron,
            vec![
                "glassential:obsidian_door",
                "glassential:obsidian_trapdoor",
                "glassential:iron_glass_door",
                "glassential:iron_glass_trapdoor",
            ]
        );
    }

    #[test]
    fn state_property_names_match_the_templates() {
        assert_eq!(
            PANE_STATES,
            ["north", "south", "east", "west", "waterlogged"]
        );
        assert_eq!(DOOR_STATES, ["facing", "half", "hinge", "open", "powered"]);
        assert_eq!(
            TRAPDOOR_STATES,
            ["facing", "open", "half", "powered", "waterlogged"]
        );
        assert_eq!(SLAB_STATES, ["type", "waterlogged"]);
        assert_eq!(STAIR_STATES, ["facing", "half", "shape", "waterlogged"]);
    }

    #[test]
    fn every_shape_declaration_names_its_template() {
        let declarations: [(&str, &str); 96] = [
            (
                "glass_dark_ethereal_pane",
                include_str!("../data/glassential/horizon/block/glass_dark_ethereal_pane.json"),
            ),
            (
                "glass_dark_ethereal_reverse_pane",
                include_str!(
                    "../data/glassential/horizon/block/glass_dark_ethereal_reverse_pane.json"
                ),
            ),
            (
                "glass_ethereal_pane",
                include_str!("../data/glassential/horizon/block/glass_ethereal_pane.json"),
            ),
            (
                "glass_ethereal_reverse_pane",
                include_str!("../data/glassential/horizon/block/glass_ethereal_reverse_pane.json"),
            ),
            (
                "glass_redstone_pane",
                include_str!("../data/glassential/horizon/block/glass_redstone_pane.json"),
            ),
            (
                "glass_redstone_tinted_pane",
                include_str!("../data/glassential/horizon/block/glass_redstone_tinted_pane.json"),
            ),
            (
                "glass_ghostly_pane",
                include_str!("../data/glassential/horizon/block/glass_ghostly_pane.json"),
            ),
            (
                "glass_light_pane",
                include_str!("../data/glassential/horizon/block/glass_light_pane.json"),
            ),
            (
                "glass_light_tinted_pane",
                include_str!("../data/glassential/horizon/block/glass_light_tinted_pane.json"),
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
                "colorable_glass_slab",
                include_str!("../data/glassential/horizon/block/colorable_glass_slab.json"),
            ),
            (
                "colorable_stained_glass_slab",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass_slab.json"),
            ),
            (
                "glass_slab",
                include_str!("../data/glassential/horizon/block/glass_slab.json"),
            ),
            (
                "glass_door",
                include_str!("../data/glassential/horizon/block/glass_door.json"),
            ),
            (
                "dark_ethereal_door",
                include_str!("../data/glassential/horizon/block/dark_ethereal_door.json"),
            ),
            (
                "dark_ethereal_reverse_door",
                include_str!("../data/glassential/horizon/block/dark_ethereal_reverse_door.json"),
            ),
            (
                "ethereal_door",
                include_str!("../data/glassential/horizon/block/ethereal_door.json"),
            ),
            (
                "ethereal_reverse_door",
                include_str!("../data/glassential/horizon/block/ethereal_reverse_door.json"),
            ),
            (
                "light_door",
                include_str!("../data/glassential/horizon/block/light_door.json"),
            ),
            (
                "redstone_door",
                include_str!("../data/glassential/horizon/block/redstone_door.json"),
            ),
            (
                "ghostly_door",
                include_str!("../data/glassential/horizon/block/ghostly_door.json"),
            ),
            (
                "obsidian_door",
                include_str!("../data/glassential/horizon/block/obsidian_door.json"),
            ),
            (
                "colorable_glass_door",
                include_str!("../data/glassential/horizon/block/colorable_glass_door.json"),
            ),
            (
                "colorable_stained_glass_door",
                include_str!("../data/glassential/horizon/block/colorable_stained_glass_door.json"),
            ),
            (
                "tinted_glass_door",
                include_str!("../data/glassential/horizon/block/tinted_glass_door.json"),
            ),
            (
                "glass_trapdoor",
                include_str!("../data/glassential/horizon/block/glass_trapdoor.json"),
            ),
            (
                "dark_ethereal_trapdoor",
                include_str!("../data/glassential/horizon/block/dark_ethereal_trapdoor.json"),
            ),
            (
                "dark_ethereal_reverse_trapdoor",
                include_str!(
                    "../data/glassential/horizon/block/dark_ethereal_reverse_trapdoor.json"
                ),
            ),
            (
                "ethereal_trapdoor",
                include_str!("../data/glassential/horizon/block/ethereal_trapdoor.json"),
            ),
            (
                "ethereal_reverse_trapdoor",
                include_str!("../data/glassential/horizon/block/ethereal_reverse_trapdoor.json"),
            ),
            (
                "redstone_trapdoor",
                include_str!("../data/glassential/horizon/block/redstone_trapdoor.json"),
            ),
            (
                "ghostly_trapdoor",
                include_str!("../data/glassential/horizon/block/ghostly_trapdoor.json"),
            ),
            (
                "light_trapdoor",
                include_str!("../data/glassential/horizon/block/light_trapdoor.json"),
            ),
            (
                "obsidian_trapdoor",
                include_str!("../data/glassential/horizon/block/obsidian_trapdoor.json"),
            ),
            (
                "colorable_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/colorable_glass_trapdoor.json"),
            ),
            (
                "colorable_stained_glass_trapdoor",
                include_str!(
                    "../data/glassential/horizon/block/colorable_stained_glass_trapdoor.json"
                ),
            ),
            (
                "tinted_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/tinted_glass_trapdoor.json"),
            ),
            (
                "oak_glass_door",
                include_str!("../data/glassential/horizon/block/oak_glass_door.json"),
            ),
            (
                "spruce_glass_door",
                include_str!("../data/glassential/horizon/block/spruce_glass_door.json"),
            ),
            (
                "birch_glass_door",
                include_str!("../data/glassential/horizon/block/birch_glass_door.json"),
            ),
            (
                "acacia_glass_door",
                include_str!("../data/glassential/horizon/block/acacia_glass_door.json"),
            ),
            (
                "jungle_glass_door",
                include_str!("../data/glassential/horizon/block/jungle_glass_door.json"),
            ),
            (
                "dark_oak_glass_door",
                include_str!("../data/glassential/horizon/block/dark_oak_glass_door.json"),
            ),
            (
                "crimson_glass_door",
                include_str!("../data/glassential/horizon/block/crimson_glass_door.json"),
            ),
            (
                "warped_glass_door",
                include_str!("../data/glassential/horizon/block/warped_glass_door.json"),
            ),
            (
                "iron_glass_door",
                include_str!("../data/glassential/horizon/block/iron_glass_door.json"),
            ),
            (
                "mangrove_glass_door",
                include_str!("../data/glassential/horizon/block/mangrove_glass_door.json"),
            ),
            (
                "bamboo_glass_door",
                include_str!("../data/glassential/horizon/block/bamboo_glass_door.json"),
            ),
            (
                "cherry_glass_door",
                include_str!("../data/glassential/horizon/block/cherry_glass_door.json"),
            ),
            (
                "oak_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/oak_glass_trapdoor.json"),
            ),
            (
                "spruce_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/spruce_glass_trapdoor.json"),
            ),
            (
                "birch_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/birch_glass_trapdoor.json"),
            ),
            (
                "acacia_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/acacia_glass_trapdoor.json"),
            ),
            (
                "jungle_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/jungle_glass_trapdoor.json"),
            ),
            (
                "dark_oak_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/dark_oak_glass_trapdoor.json"),
            ),
            (
                "crimson_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/crimson_glass_trapdoor.json"),
            ),
            (
                "warped_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/warped_glass_trapdoor.json"),
            ),
            (
                "iron_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/iron_glass_trapdoor.json"),
            ),
            (
                "mangrove_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/mangrove_glass_trapdoor.json"),
            ),
            (
                "bamboo_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/bamboo_glass_trapdoor.json"),
            ),
            (
                "cherry_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/cherry_glass_trapdoor.json"),
            ),
            (
                "black_glass_door",
                include_str!("../data/glassential/horizon/block/black_glass_door.json"),
            ),
            (
                "blue_glass_door",
                include_str!("../data/glassential/horizon/block/blue_glass_door.json"),
            ),
            (
                "brown_glass_door",
                include_str!("../data/glassential/horizon/block/brown_glass_door.json"),
            ),
            (
                "cyan_glass_door",
                include_str!("../data/glassential/horizon/block/cyan_glass_door.json"),
            ),
            (
                "gray_glass_door",
                include_str!("../data/glassential/horizon/block/gray_glass_door.json"),
            ),
            (
                "green_glass_door",
                include_str!("../data/glassential/horizon/block/green_glass_door.json"),
            ),
            (
                "light_blue_glass_door",
                include_str!("../data/glassential/horizon/block/light_blue_glass_door.json"),
            ),
            (
                "light_gray_glass_door",
                include_str!("../data/glassential/horizon/block/light_gray_glass_door.json"),
            ),
            (
                "lime_glass_door",
                include_str!("../data/glassential/horizon/block/lime_glass_door.json"),
            ),
            (
                "magenta_glass_door",
                include_str!("../data/glassential/horizon/block/magenta_glass_door.json"),
            ),
            (
                "orange_glass_door",
                include_str!("../data/glassential/horizon/block/orange_glass_door.json"),
            ),
            (
                "pink_glass_door",
                include_str!("../data/glassential/horizon/block/pink_glass_door.json"),
            ),
            (
                "purple_glass_door",
                include_str!("../data/glassential/horizon/block/purple_glass_door.json"),
            ),
            (
                "red_glass_door",
                include_str!("../data/glassential/horizon/block/red_glass_door.json"),
            ),
            (
                "white_glass_door",
                include_str!("../data/glassential/horizon/block/white_glass_door.json"),
            ),
            (
                "yellow_glass_door",
                include_str!("../data/glassential/horizon/block/yellow_glass_door.json"),
            ),
            (
                "black_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/black_glass_trapdoor.json"),
            ),
            (
                "blue_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/blue_glass_trapdoor.json"),
            ),
            (
                "brown_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/brown_glass_trapdoor.json"),
            ),
            (
                "cyan_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/cyan_glass_trapdoor.json"),
            ),
            (
                "gray_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/gray_glass_trapdoor.json"),
            ),
            (
                "green_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/green_glass_trapdoor.json"),
            ),
            (
                "light_blue_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/light_blue_glass_trapdoor.json"),
            ),
            (
                "light_gray_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/light_gray_glass_trapdoor.json"),
            ),
            (
                "lime_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/lime_glass_trapdoor.json"),
            ),
            (
                "magenta_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/magenta_glass_trapdoor.json"),
            ),
            (
                "orange_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/orange_glass_trapdoor.json"),
            ),
            (
                "pink_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/pink_glass_trapdoor.json"),
            ),
            (
                "purple_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/purple_glass_trapdoor.json"),
            ),
            (
                "red_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/red_glass_trapdoor.json"),
            ),
            (
                "white_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/white_glass_trapdoor.json"),
            ),
            (
                "yellow_glass_trapdoor",
                include_str!("../data/glassential/horizon/block/yellow_glass_trapdoor.json"),
            ),
            (
                "colorable_glass_stairs",
                include_str!("../data/glassential/horizon/block/colorable_glass_stairs.json"),
            ),
            (
                "colorable_stained_glass_stairs",
                include_str!(
                    "../data/glassential/horizon/block/colorable_stained_glass_stairs.json"
                ),
            ),
        ];
        for shape in SHAPES {
            let (_, text) = declarations
                .iter()
                .find(|(id, _)| shape.id == format!("glassential:{id}"))
                .unwrap_or_else(|| panic!("no declaration pinned for {}", shape.id));
            assert!(
                text.contains(&format!("\"template\": \"{}\"", shape.template)),
                "{} declaration does not name template {}: {text}",
                shape.id,
                shape.template
            );
        }
    }
}
