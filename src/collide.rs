//! Per-entity collision of the carried glass family: the pure rule that decides it.
//!
//! Several carried blocks copy an upstream class whose `getCollisionShape` answers per
//! entity: the ethereal glasses let players through and stop everything else, their
//! reverse twins the other way round, ghostly glass lets every entity through, the fake
//! clear-fluid glass lets only players through, and gravity glass lets every entity
//! through while keeping its full outline. Horizon's content schema expresses that as
//! `collision_context_shapes` on the block declaration, keyed by `ShapeEntityKind`
//! (`item`, `player`, `living`, `other`): an omitted class keeps the ordinary shape.
//!
//! This module is that rule without the game: [`Kind`] names an entity class, [`Rule`]
//! answers which classes pass, and [`RULES`] maps every carried block id to its rule.

/// One entity class, as the content schema's `ShapeEntityKind` names it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Kind {
    /// A dropped item.
    Item,
    /// A player.
    Player,
    /// A non-player living entity.
    Living,
    /// Anything else carrying an entity context.
    Other,
}

impl Kind {
    /// The four classes, in the schema's own order.
    pub const ALL: [Self; 4] = [Self::Item, Self::Player, Self::Living, Self::Other];

    /// The declaration key the content schema uses for this class.
    pub const fn key(self) -> &'static str {
        match self {
            Self::Item => "item",
            Self::Player => "player",
            Self::Living => "living",
            Self::Other => "other",
        }
    }
}

/// Which entity classes a block's collision lets pass.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Rule {
    /// Only players pass; every other entity collides (upstream's ethereal glass and the
    /// fake clear-fluid glass).
    PlayersPass,
    /// Every entity but a player passes (upstream's reversed ethereal glass).
    NonPlayersPass,
    /// Every entity passes, while the block's ordinary shape stays for queries without
    /// an entity (upstream's ghostly glass and gravity glass).
    AllPass,
}

impl Rule {
    /// Whether this rule lets `kind` pass through the block.
    pub const fn passes(self, kind: Kind) -> bool {
        match self {
            Self::PlayersPass => matches!(kind, Kind::Player),
            Self::NonPlayersPass => !matches!(kind, Kind::Player),
            Self::AllPass => true,
        }
    }
}

/// The carried blocks with a per-entity collision, and upstream's rule for each.
pub const RULES: [(&str, Rule); 22] = [
    // Cubes.
    ("glass_dark_ethereal", Rule::PlayersPass),
    ("glass_dark_ethereal_reverse", Rule::NonPlayersPass),
    ("glass_ethereal", Rule::PlayersPass),
    ("glass_ethereal_reverse", Rule::NonPlayersPass),
    ("glass_ghostly", Rule::AllPass),
    ("clear_fluid_fake_glass", Rule::PlayersPass),
    ("gravity_glass", Rule::AllPass),
    // Panes.
    ("glass_dark_ethereal_pane", Rule::PlayersPass),
    ("glass_dark_ethereal_reverse_pane", Rule::NonPlayersPass),
    ("glass_ethereal_pane", Rule::PlayersPass),
    ("glass_ethereal_reverse_pane", Rule::NonPlayersPass),
    ("glass_ghostly_pane", Rule::AllPass),
    // Doors.
    ("dark_ethereal_door", Rule::PlayersPass),
    ("dark_ethereal_reverse_door", Rule::NonPlayersPass),
    ("ethereal_door", Rule::PlayersPass),
    ("ethereal_reverse_door", Rule::NonPlayersPass),
    ("ghostly_door", Rule::AllPass),
    // Trapdoors.
    ("dark_ethereal_trapdoor", Rule::PlayersPass),
    ("dark_ethereal_reverse_trapdoor", Rule::NonPlayersPass),
    ("ethereal_trapdoor", Rule::PlayersPass),
    ("ethereal_reverse_trapdoor", Rule::NonPlayersPass),
    ("ghostly_trapdoor", Rule::AllPass),
];

/// The rule for a carried block id (the declaration's file name), if it has one.
pub fn rule(id: &str) -> Option<Rule> {
    RULES
        .iter()
        .find(|(name, _)| *name == id)
        .map(|(_, rule)| *rule)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Every carried declaration with a per-entity collision, by its file name.
    const DECLARATIONS: [(&str, &str); 22] = [
        (
            "glass_dark_ethereal",
            include_str!("../data/glassential/horizon/block/glass_dark_ethereal.json"),
        ),
        (
            "glass_dark_ethereal_reverse",
            include_str!("../data/glassential/horizon/block/glass_dark_ethereal_reverse.json"),
        ),
        (
            "glass_ethereal",
            include_str!("../data/glassential/horizon/block/glass_ethereal.json"),
        ),
        (
            "glass_ethereal_reverse",
            include_str!("../data/glassential/horizon/block/glass_ethereal_reverse.json"),
        ),
        (
            "glass_ghostly",
            include_str!("../data/glassential/horizon/block/glass_ghostly.json"),
        ),
        (
            "clear_fluid_fake_glass",
            include_str!("../data/glassential/horizon/block/clear_fluid_fake_glass.json"),
        ),
        (
            "gravity_glass",
            include_str!("../data/glassential/horizon/block/gravity_glass.json"),
        ),
        (
            "glass_dark_ethereal_pane",
            include_str!("../data/glassential/horizon/block/glass_dark_ethereal_pane.json"),
        ),
        (
            "glass_dark_ethereal_reverse_pane",
            include_str!("../data/glassential/horizon/block/glass_dark_ethereal_reverse_pane.json"),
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
            "glass_ghostly_pane",
            include_str!("../data/glassential/horizon/block/glass_ghostly_pane.json"),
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
            "ghostly_door",
            include_str!("../data/glassential/horizon/block/ghostly_door.json"),
        ),
        (
            "dark_ethereal_trapdoor",
            include_str!("../data/glassential/horizon/block/dark_ethereal_trapdoor.json"),
        ),
        (
            "dark_ethereal_reverse_trapdoor",
            include_str!("../data/glassential/horizon/block/dark_ethereal_reverse_trapdoor.json"),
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
            "ghostly_trapdoor",
            include_str!("../data/glassential/horizon/block/ghostly_trapdoor.json"),
        ),
    ];

    /// `PlayersPass` is upstream's `(entity is Player) == false`: a player passes and every
    /// other class collides.
    #[test]
    fn players_pass_keeps_a_player_and_stops_the_rest() {
        for kind in Kind::ALL {
            assert_eq!(
                Rule::PlayersPass.passes(kind),
                kind == Kind::Player,
                "PlayersPass for {kind:?}"
            );
        }
    }

    /// `NonPlayersPass` is upstream's `(entity is Player) == true`: every class but a
    /// player passes.
    #[test]
    fn non_players_pass_stops_only_a_player() {
        for kind in Kind::ALL {
            assert_eq!(
                Rule::NonPlayersPass.passes(kind),
                kind != Kind::Player,
                "NonPlayersPass for {kind:?}"
            );
        }
    }

    /// `AllPass` is upstream's `!(context has an entity)`: every entity class passes.
    #[test]
    fn all_pass_lets_every_entity_through() {
        for kind in Kind::ALL {
            assert!(Rule::AllPass.passes(kind), "AllPass for {kind:?}");
        }
    }

    /// The upstream classes behind each carried block, read from the 1.21.1 registration:
    /// ethereal and fake glass let players pass, reverse lets non-players pass, ghostly and
    /// gravity let everyone pass.
    #[test]
    fn the_carried_family_has_its_upstream_rule() {
        for (id, want) in [
            ("glass_dark_ethereal", Rule::PlayersPass),
            ("glass_dark_ethereal_reverse", Rule::NonPlayersPass),
            ("glass_ethereal", Rule::PlayersPass),
            ("glass_ethereal_reverse", Rule::NonPlayersPass),
            ("glass_ghostly", Rule::AllPass),
            ("clear_fluid_fake_glass", Rule::PlayersPass),
            ("gravity_glass", Rule::AllPass),
        ] {
            assert_eq!(rule(id), Some(want), "rule for {id}");
        }
    }

    /// The two tables name the same blocks: a declaration without a rule would ship a
    /// collision nobody asserted, and a rule without a declaration would be dead.
    #[test]
    fn the_declaration_table_and_the_rule_table_name_the_same_blocks() {
        for (id, _) in DECLARATIONS {
            assert!(rule(id).is_some(), "{id}: declared but no rule");
        }
        for (id, _) in RULES {
            assert!(
                DECLARATIONS.iter().any(|(name, _)| *name == id),
                "{id}: rule but no declaration"
            );
        }
    }

    /// A declaration must record exactly the classes its rule passes: the content schema
    /// keeps the ordinary shape for an omitted class, so a missing key silently makes a
    /// passing class solid and an extra key silently makes a colliding class pass.
    #[test]
    fn every_declaration_records_the_classes_its_rule_passes() {
        for (id, declaration) in DECLARATIONS {
            let rule = rule(id).unwrap_or_else(|| panic!("{id}: no rule"));
            assert!(
                declaration.contains("\"collision_context_shapes\": {"),
                "{id}: no collision_context_shapes"
            );
            for kind in Kind::ALL {
                let recorded = format!("\"{}\": {{\n      \"default\": []\n    }}", kind.key());
                let found = declaration.contains(&recorded);
                assert_eq!(
                    found,
                    rule.passes(kind),
                    "{id}: class {} recorded={found} but the rule says passes={}",
                    kind.key(),
                    rule.passes(kind)
                );
            }
        }
    }
}
