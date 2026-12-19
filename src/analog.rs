//! The painter's redstone mirror: the comparator strength a colour-able block answers.
//!
//! Upstream's `ColorableGlass` answers `hasAnalogOutputSignal` true and
//! `getAnalogOutputSignal` from the block entity's `GlassSettings.redstone`
//! (`ColorableGlass.java:89-97`, `ColorableGlass.analogSignal`), so a comparator beside
//! a painted block reads the strength the brush stored. The pin asks a block's Part for
//! the same two answers (`has_analog_output`, `analog_output`); this module is the pure
//! half: what a stored value means.

/// The strongest comparator signal: a vanilla comparator's output is 0 to 15.
pub const MAX: i32 = 15;

/// The comparator signal a stored `GlassSettings.redstone` answers.
///
/// An absent key is `GlassSettings.DEFAULT`'s redstone (0), and the answer stays in the
/// comparator's range whatever a hand-edited block entity holds.
pub fn output(stored: Option<i32>) -> i32 {
    stored.unwrap_or(0).clamp(0, MAX)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The stored strength is the signal, exactly.
    #[test]
    fn a_stored_strength_is_answered_exactly() {
        for level in 0..=MAX {
            assert_eq!(output(Some(level)), level, "stored {level}");
        }
    }

    /// An unpainted block has no key: upstream's `analogSignal` reads 0.
    #[test]
    fn an_absent_key_answers_zero() {
        assert_eq!(output(None), 0);
    }

    /// The game clamps a comparator signal, so the answer is in range for any stored value.
    #[test]
    fn the_answer_stays_in_the_comparator_range() {
        assert_eq!(output(Some(99)), MAX);
        assert_eq!(output(Some(-4)), 0);
    }
}
