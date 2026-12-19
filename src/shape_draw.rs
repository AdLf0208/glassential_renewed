//! Which of a colour-able shape's models a block state draws.
//!
//! The ten non-cube colour-able shapes keep their colour in the shared
//! `colorable_glass` block entity. The pin's block tint source cannot read a
//! block entity (`BlockAndTintGetter` has none), so the block entity renderer
//! draws their own models with the stored colour as the tint
//! (`BlockEntityDrawContext::model`). [`crate::shape_models`] is the generated
//! table: every model the carried blockstates name, with its blockstate turns
//! and UV lock, and the parts each state selects. This module is the pure
//! rule that picks them, tested against a literal reading of the same JSONs.

use crate::shape_models::SHAPES;

/// A property of a block state string (`id[a=b,c=d]`), without allocating.
///
/// The state strings the game hands out list every property of the state, in
/// a fixed order; a blockstate's conditions name only the ones its selection
/// reads, so a lookup by name is exactly the Java `getValue` test.
pub fn property<'a>(state: &'a str, name: &str) -> Option<&'a str> {
    let inside = &state[state.find('[')? + 1..];
    let inside = inside.strip_suffix(']').unwrap_or(inside);
    inside.split(',').find_map(|pair| {
        let (key, value) = pair.split_once('=')?;
        (key == name).then_some(value)
    })
}

/// The form indexes a state draws, in blockstate file order (an empty answer
/// when the block has no table).
pub fn forms_for(block: &str, state: &str) -> Vec<usize> {
    let Some(shape) = SHAPES.iter().find(|shape| shape.block == block) else {
        return Vec::new();
    };
    let mut forms = Vec::new();
    for part in shape.parts {
        if part
            .when
            .iter()
            .all(|(key, value)| property(state, key) == Some(*value))
        {
            forms.push(part.form);
        }
    }
    forms
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::paint::{COLORABLE, TINTED_CUBES};
    use crate::shape_models::{EXPECTED, FORMS};

    /// The descriptor the generated expectation uses: the model, its quarter
    /// turns and its UV lock.
    fn drawn(form: usize) -> String {
        let form = &FORMS[form];
        let [x, y, z] = form.turns;
        format!(
            "{}@{x},{y},{z}{}",
            form.model,
            if form.uvlock { "+uv" } else { "" }
        )
    }

    /// The matcher selects exactly what a literal reading of each blockstate
    /// selects, for every state the ten blockstates distinguish.
    #[test]
    fn the_matcher_selects_every_blockstate_state() {
        for &(state, want) in EXPECTED {
            let (block, _) = state
                .split_once('[')
                .expect("the expectation names a block");
            let got: Vec<String> = forms_for(block, state).into_iter().map(drawn).collect();
            assert_eq!(got.join(","), *want, "{state}");
        }
    }

    /// A property the blockstate does not name (waterlogged, lit, powered) is
    /// not part of the selection.
    #[test]
    fn a_property_the_blockstate_ignores_does_not_change_the_selection() {
        let block = "glassential:colorable_glass_pane";
        let dry = forms_for(
            block,
            "glassential:colorable_glass_pane[east=false,north=true,south=false,waterlogged=false,west=false]",
        );
        let wet = forms_for(
            block,
            "glassential:colorable_glass_pane[east=false,north=true,south=false,waterlogged=true,west=false]",
        );
        assert!(!dry.is_empty(), "the pane draws its post and sides");
        assert_eq!(dry, wet, "waterlogged is not part of the model selection");
        let slab = forms_for(
            "glassential:colorable_glass_slab",
            "glassential:colorable_glass_slab[lit=false,type=bottom,waterlogged=false]",
        );
        assert_eq!(slab.len(), 1, "a slab state draws exactly one model");
    }

    /// Every table is one of the twelve carried colour-able blocks and none is
    /// one of the two cubes (those draw with `draw.cube`).
    #[test]
    fn every_table_is_a_colour_able_shape() {
        for shape in SHAPES {
            assert!(
                COLORABLE.contains(&shape.block),
                "{} is not carried",
                shape.block
            );
            assert!(
                !TINTED_CUBES.contains(&shape.block),
                "{} is a cube",
                shape.block
            );
            assert!(!shape.parts.is_empty(), "{} has no parts", shape.block);
        }
        for id in COLORABLE {
            if !TINTED_CUBES.contains(&id) {
                assert!(
                    SHAPES.iter().any(|shape| shape.block == id),
                    "{id} has no model table"
                );
            }
        }
        assert_eq!(SHAPES.len(), COLORABLE.len() - TINTED_CUBES.len());
    }

    /// Every form is registered once, in the mod's namespace, and a plain form
    /// resolves its own model id.
    #[test]
    fn form_ids_are_unique_and_namespaced() {
        let mut seen = std::collections::HashSet::new();
        for form in FORMS {
            assert!(
                form.id.starts_with("glassential:"),
                "{} is outside the mod",
                form.id
            );
            assert!(seen.insert(form.id), "{} is registered twice", form.id);
            if form.turns == [0, 0, 0] && !form.uvlock {
                assert_eq!(form.id, form.model, "a plain form resolves its model id");
            }
        }
    }

    /// A block with no table (another mod's glass) selects nothing.
    #[test]
    fn an_unknown_block_selects_nothing() {
        assert!(forms_for("minecraft:glass", "minecraft:glass[]").is_empty());
        assert!(forms_for("glassential:glass_ethereal", "glassential:glass_ethereal[]").is_empty());
    }
}
