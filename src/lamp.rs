//! The lava-lamp rule, pure: which blocks burn, who burns, and when the bubble
//! column comes.
//!
//! Upstream (`CustomGlassBlock.java:63-92` and its tinted twin, registered only
//! for `glass_lava_lamp`/`glass_lava_lamp_tinted` in `GlassentialBlocks.java`):
//! `stepOn` hurts a living entity for 1.0 with the `hotFloor` damage source
//! unless it is stepping carefully (sneaking); a neighbour update from above
//! with water schedules a tick 20 ticks out, and that tick replaces water above
//! the lamp with a downward bubble column. The glowstone lamps are a different
//! class upstream (`TooltipGlassBlock`) and burn nobody.

/// The two lava lamps: the only carried blocks with the hot step.
pub const LAVA_LAMPS: [&str; 2] = [
    "glassential:glass_lava_lamp",
    "glassential:glass_lava_lamp_tinted",
];

/// The damage source upstream's `stepOn` names (`level.damageSources().hotFloor()`).
pub const DAMAGE_TYPE: &str = "minecraft:hot_floor";

/// Upstream's step damage amount.
pub const DAMAGE_AMOUNT: f32 = 1.0;

/// Upstream schedules the bubble-column tick 20 ticks out (`scheduleTick(pos, this, 20)`).
pub const BUBBLE_DELAY_TICKS: i32 = 20;

/// Whether `id` is one of the two burning lamps.
pub fn is_lava_lamp(id: &str) -> bool {
    LAVA_LAMPS.contains(&id)
}

/// Whether a stepping entity takes the burn: living, and not stepping carefully.
pub fn should_hurt(living: bool, stepping_carefully: bool) -> bool {
    living && !stepping_carefully
}

/// Whether a neighbour change schedules the bubble tick: the change is from
/// above (`direction_is_up`) and the new neighbour is water.
pub fn schedule_bubble(direction_is_up: bool, neighbour_is_water: bool) -> bool {
    direction_is_up && neighbour_is_water
}

/// Whether the scheduled tick turns the cell above into a bubble column: it
/// still holds water when the tick comes due.
pub fn bubble_column_due(above_is_water: bool) -> bool {
    above_is_water
}

/// One drain's stepping entities, each once, in first-seen order: `stepOn`
/// fires per tick per entity, and a drain must not hurt the same entity twice
/// for the records it already holds.
pub fn dedup_entities(entities: &[i32]) -> Vec<i32> {
    let mut seen = std::collections::HashSet::new();
    let mut out = Vec::new();
    for entity in entities {
        if seen.insert(*entity) {
            out.push(*entity);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_two_lava_lamps_burn() {
        assert!(is_lava_lamp("glassential:glass_lava_lamp"));
        assert!(is_lava_lamp("glassential:glass_lava_lamp_tinted"));
        // The glowstone lamps are TooltipGlassBlock upstream: light, no burn.
        assert!(!is_lava_lamp("glassential:glass_glowstone_lamp"));
        assert!(!is_lava_lamp("glassential:glass_glowstone_lamp_tinted"));
        assert!(!is_lava_lamp("glassential:glass_light"));
        assert!(!is_lava_lamp("minecraft:magma_block"));
    }

    #[test]
    fn a_living_entity_burns_unless_it_steps_carefully() {
        assert!(should_hurt(true, false));
        assert!(!should_hurt(true, true), "sneaking steps off free");
        assert!(!should_hurt(false, false), "items and the like do not burn");
        assert!(!should_hurt(false, true));
    }

    #[test]
    fn the_bubble_tick_is_scheduled_only_for_water_from_above() {
        assert!(schedule_bubble(true, true));
        assert!(!schedule_bubble(false, true), "water beside, not above");
        assert!(!schedule_bubble(true, false), "air above schedules nothing");
        assert_eq!(BUBBLE_DELAY_TICKS, 20);
    }

    #[test]
    fn the_bubble_column_replaces_only_water_still_above() {
        assert!(bubble_column_due(true));
        assert!(!bubble_column_due(false));
    }

    #[test]
    fn a_drain_hurts_each_entity_once() {
        assert_eq!(dedup_entities(&[7, 7, 9, 7, 9]), vec![7, 9]);
        assert!(dedup_entities(&[]).is_empty());
    }

    #[test]
    fn the_burn_is_hot_floor_one_point_zero() {
        assert_eq!(DAMAGE_TYPE, "minecraft:hot_floor");
        assert_eq!(DAMAGE_AMOUNT, 1.0);
    }
}
