//! Gravity glass's fall rule, pure: the downward clamp, the fall-distance cut and
//! slow falling.
//!
//! Upstream (`GravityGlassBlock.java:27-73`, registered only for `gravity_glass` in
//! `GlassentialBlocks.java:184`): `entityInside` runs on the server. A downward motion
//! below [`MAX_DOWNWARD_SPEED`] is clamped to it (the horizontal motion is kept), a
//! positive fall distance is multiplied by [`FALL_DISTANCE_FACTOR`], and a
//! `LivingEntity` is given [`SLOW_FALLING_TICKS`] ticks of slow falling.
//!
//! The block's collision is empty for every entity class (declared in 0.2.9; the rule
//! is [`crate::collide`]), so an entity really passes through the block and the rule
//! re-applies on every tick it is inside. This module is the rule without the game;
//! `support::Gravity` queues its answers as the pin's inside-block writes.

/// Upstream's `MAX_DOWNWARD_SPEED`: the fastest an entity may fall inside.
pub const MAX_DOWNWARD_SPEED: f64 = -0.10;

/// Upstream's `FALL_DISTANCE_FACTOR`: what a positive fall distance keeps.
pub const FALL_DISTANCE_FACTOR: f64 = 0.2;

/// Upstream's `SLOW_FALLING_TICKS`: the duration added on each tick inside.
pub const SLOW_FALLING_TICKS: i32 = 6;

/// The effect upstream grants a living entity.
pub const SLOW_FALLING: &str = "minecraft:slow_falling";

/// The movement the block leaves an entity with: its own horizontal motion and its
/// downward speed clamped to [`MAX_DOWNWARD_SPEED`].
///
/// `None` when the downward speed is already at or above the cap (nothing to write).
pub fn clamped_velocity(velocity: [f64; 3]) -> Option<[f64; 3]> {
    (velocity[1] < MAX_DOWNWARD_SPEED).then_some([velocity[0], MAX_DOWNWARD_SPEED, velocity[2]])
}

/// The fall distance the block leaves: upstream's `distance * 0.2` for a positive
/// distance, `None` when no distance has fallen.
///
/// The pin's inside-block write vocabulary has a fall reset only (`EntityWrite::
/// ResetFallDistance`, no setter), so the sweep resets the field and carries the
/// exact fifth to the entity's tick post, where `EntityRef::set_fall_distance`
/// writes it for mobs, players and guests (the targets its host accepts). See
/// `support::Gravity`.
pub fn fall_distance_cut(distance: f64) -> Option<f64> {
    (distance > 0.0).then_some(distance * FALL_DISTANCE_FACTOR)
}

/// The fall distance the cut settles at when one tick inside adds `per_tick_fall`:
/// the fixed point of upstream's recurrence `d' = (d + fall) * 0.2`, i.e.
/// `fall * 0.2 / 0.8`. The in-game assertion's band is derived from this.
pub fn settled_fall_distance(per_tick_fall: f64) -> f64 {
    per_tick_fall * FALL_DISTANCE_FACTOR / (1.0 - FALL_DISTANCE_FACTOR)
}

/// The command that writes a fall cut on an entity the host's fall-distance setter
/// refuses: `data merge entity @s {fall_distance:<distance>d}`.
///
/// The saved field is `fall_distance` (the item entity's own NBT reads and writes
/// it), and a merged tag is reloaded through that same save/load, so the entity
/// keeps the cut exactly as the setter would have written it. `@s` is the entity
/// the command runs as.
pub fn fall_restore_command(distance: f64) -> String {
    format!("data merge entity @s {{fall_distance:{distance}d}}")
}

/// Whether an entity of this class gets slow falling: upstream's
/// `entity instanceof LivingEntity`.
pub fn gets_slow_falling(living: bool) -> bool {
    living
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The four constants are upstream's, not tuned ones.
    #[test]
    fn the_constants_are_upstreams() {
        assert_eq!(MAX_DOWNWARD_SPEED, -0.10);
        assert_eq!(FALL_DISTANCE_FACTOR, 0.2);
        assert_eq!(SLOW_FALLING_TICKS, 6);
        assert_eq!(SLOW_FALLING, "minecraft:slow_falling");
    }

    /// A downward motion below the cap is clamped, and x/z are the entity's own.
    #[test]
    fn a_faster_fall_is_clamped_and_keeps_the_horizontal_motion() {
        assert_eq!(
            clamped_velocity([0.3, -0.5, -0.2]),
            Some([0.3, MAX_DOWNWARD_SPEED, -0.2])
        );
        assert_eq!(
            clamped_velocity([0.0, -0.101, 0.0]),
            Some([0.0, MAX_DOWNWARD_SPEED, 0.0])
        );
    }

    /// At the cap, above it, or moving upward: nothing is written.
    #[test]
    fn a_fall_at_or_above_the_cap_is_left_alone() {
        assert_eq!(clamped_velocity([0.1, -0.10, 0.1]), None);
        assert_eq!(clamped_velocity([0.0, -0.02, 0.0]), None);
        assert_eq!(clamped_velocity([0.0, 0.4, 0.0]), None, "an upward motion");
    }

    /// A positive fall distance keeps a fifth; zero or negative has none to cut.
    #[test]
    fn a_positive_fall_distance_keeps_a_fifth() {
        assert_eq!(fall_distance_cut(10.0), Some(2.0));
        assert_eq!(fall_distance_cut(0.5), Some(0.1));
        assert_eq!(fall_distance_cut(0.0), None);
        assert_eq!(fall_distance_cut(-1.0), None, "nothing has fallen");
    }

    /// The per-tick cut converges to the recurrence's fixed point (the e2e band).
    #[test]
    fn the_cut_settles_at_the_recurrences_fixed_point() {
        for fall in [0.138, 0.178] {
            let mut d = 0.0;
            for _ in 0..100 {
                d = (d + fall) * FALL_DISTANCE_FACTOR;
            }
            let settled = settled_fall_distance(fall);
            assert!(
                (d - settled).abs() < 1e-12,
                "fall {fall}: iterated {d}, closed form {settled}"
            );
            assert!(settled > 0.0, "the cut never settles at zero (a reset)");
        }
    }

    /// The restore command names the saved field and its value parses back to the
    /// exact cut: the command path loses nothing the setter would have kept.
    #[test]
    fn the_restore_command_writes_the_cut_as_the_saved_double() {
        for distance in [0.25, 0.020000000298023224, 0.1, 1e-7, 5.0] {
            let line = fall_restore_command(distance);
            let Some(value) = line
                .strip_prefix("data merge entity @s {fall_distance:")
                .and_then(|rest| rest.strip_suffix("d}"))
            else {
                panic!("not a fall-distance merge: {line}");
            };
            let parsed: f64 = value.parse().expect("the value is an SNBT double");
            assert_eq!(parsed, distance, "the command loses the cut: {line}");
        }
    }

    /// Slow falling is for a living entity only (upstream's `instanceof`).
    #[test]
    fn only_a_living_entity_gets_slow_falling() {
        assert!(gets_slow_falling(true));
        assert!(!gets_slow_falling(false), "an item takes no effect");
    }

    /// The carried declaration passes every entity class: empty collision is what
    /// lets an entity be inside the block at all, so the rule above can reach it.
    #[test]
    fn the_declaration_lets_every_class_through() {
        let declaration = include_str!("../data/glassential/horizon/block/gravity_glass.json");
        for class in ["item", "player", "living", "other"] {
            let recorded = format!("\"{class}\": {{\n      \"default\": []\n    }}");
            assert!(
                declaration.contains(&recorded),
                "gravity_glass: class {class} does not pass"
            );
        }
    }
}
