//! Glassential Renewed for Horizon — the one `impl Hooks` at the crate root.
//!
//! The 24 full-cube glasses are **content**: their declarations, blockstates, models,
//! textures, item definitions, loot, recipes, tags, tabs and lang live in `data/` and
//! `assets/` inside this same `.hmod`, exactly as the retired content package carried them.
//!
//! [`runtime`] is the port's pure registry model, byte-identical to the retired bundle's
//! `runtime.rs` and exercised by `cargo test` without the game. The code this package adds on
//! top of the content is the server half the mod's own behaviour needs, in [`support`]:
//!
//! | Moment | Where | What it does |
//! |---|---|---|
//! | `is_signal_source`, `block_signal` | [`support::Redstone`] Part | the two redstone glasses answer as sources and give 15 on every face |
//! | `neighbor_changed` | [`support::Smart`] Part | a smart pane took a neighbour update, so its panel may need rebuilding |
//! | `state_for_placement`, `update_shape` | [`support::Connected`] Part | a clear-fluid glass takes the six face booleans of its own kind, at placement and on every neighbour change |
//! | `should_hide_adjacent_fluid_face` | [`support::FluidMask`] Part | a water face beside a clear-fluid glass is not drawn, as upstream's occlusion shape |
//! | `update_shape`, `tick_block` | [`support::Lamp`] Part | water above a lava lamp becomes a downward bubble column |
//! | `entity_inside` | [`support::Gravity`] Part | an entity inside gravity glass is clamped; its fall cut, the effect and the synced player clamp follow at the tick posts |
//! | [`Hooks::entity_tick_listened`], [`Hooks::entity_tick_post`] | this module | a living entity standing on a lava lamp burns unless it steps carefully |
//! | `ItemPart::tooltip` | [`support::Tips`] Part | each carried item shows its upstream hover lines |
//! | `block_entity_submit` | [`support::Colorable`] Part | a colour-able block draws its own model with the stored colour |
//! | `has_analog_output`, `analog_output` | [`support::Colorable`] Part | a colour-able block answers a comparator with its stored redstone strength |
//! | `standalone_models`, `model_baking_completed` | this module | the ten colour-able shapes' models are declared and resolved once per resource load |
//! | [`Hooks::block_changed`] | this module | a smart pane was placed or removed |
//! | [`Hooks::level_tick_post`] | this module | rebuild every marked smart-glass panel of the level that just ticked |

use std::sync::Arc;

use mod_api::{
    BlockChangedEvent, ClientHost, ClientTickPreEvent, Command, EntityTickListenedEvent,
    EntityTickPostEvent, HostSide, Identifier, LevelHost, LevelTickPostEvent,
    ModelBakingCompletedEvent, PlayerTickPostEvent, RegisterCommandsEvent, Registrar,
    RegistrationContext, RunModCommandEvent, ScreenMouseButtonPressedPreEvent,
    ScreenMouseButtonReleasedPreEvent, ScreenMouseDraggedPreEvent, ScreenRenderPostEvent,
    ServerHost, StandaloneModelForm, StandaloneModelsEvent,
};

pub mod analog;
pub mod collide;
pub mod connect;
pub mod fluid;
pub mod fusion;
pub mod gravity;
pub mod lamp;
pub mod light;
pub mod oneway;
pub mod paint;
pub mod painter;
pub mod panel;
pub mod runtime;
pub mod shape_draw;
pub mod shape_models;
pub mod shapes;
mod support;
pub mod tooltip;

use support::Dirty;

/// The mod instance the generated `hooks()` boxes once for the session.
///
/// The dirty cells sit behind an `Arc` because the smart-glass `BlockPart` outlives
/// `register` and cannot borrow the session instance, so it holds its own handle to the same
/// set instead of a second copy. `Hooks` is `Send + Sync`, and [`Dirty`] is a `Mutex`, so the
/// state is shared safely across the window and server threads.
///
/// [`support::FallCuts`] is shared the same way: the gravity Part queues the swept fall cut
/// during `entity_inside`, and the tick-post hooks consume it for the same entity.
#[derive(Default)]
struct Mod {
    dirty: Arc<Dirty>,
    cuts: Arc<support::FallCuts>,
    models: Arc<support::ShapeModels>,
    painter: Arc<support::PainterUi>,
    refs: Arc<support::ColorableRefs>,
}

#[mod_api::horizon_mod]
impl mod_api::Hooks for Mod {
    /// Attach the two block Parts: the redstone glasses answer redstone, and smart glass is
    /// told about its neighbour updates.
    fn register(&self, r: &mut dyn Registrar, _cx: &RegistrationContext) {
        support::declare(
            r,
            &self.dirty,
            &self.cuts,
            &self.models,
            &self.painter,
            &self.refs,
        );
    }

    /// The painter screen: drawn over the game's screen while it is open.
    fn screen_render_post(&self, host: &dyn ClientHost, event: &mut ScreenRenderPostEvent<'_>) {
        support::draw_painter(host, event, &self.painter);
    }

    /// A click on the painter screen: a control under it is taken, the rest is
    /// left to the screen.
    fn screen_mouse_button_pressed_pre(
        &self,
        host: &dyn ClientHost,
        event: &mut ScreenMouseButtonPressedPreEvent<'_>,
    ) -> mod_api::Flow {
        if host.mod_screen() != Some(painter::SCREEN) || event.button != 0 {
            return mod_api::Flow::Continue;
        }
        if self.painter.click(event.screen.mouse) {
            mod_api::Flow::Cancel
        } else {
            mod_api::Flow::Continue
        }
    }

    /// A held click moved over the painter screen: the picker pressed at the
    /// last click follows the pointer until the button is released.
    fn screen_mouse_dragged_pre(
        &self,
        host: &dyn ClientHost,
        event: &mut ScreenMouseDraggedPreEvent<'_>,
    ) -> mod_api::Flow {
        if host.mod_screen() != Some(painter::SCREEN) {
            return mod_api::Flow::Continue;
        }
        if self.painter.drag(event.screen.mouse) {
            mod_api::Flow::Cancel
        } else {
            mod_api::Flow::Continue
        }
    }

    /// The button came up: the picker's held drag ends (upstream's
    /// `mouseReleased` clears both flags).
    fn screen_mouse_button_released_pre(
        &self,
        host: &dyn ClientHost,
        _event: &mut ScreenMouseButtonReleasedPreEvent<'_>,
    ) -> mod_api::Flow {
        if host.mod_screen() != Some(painter::SCREEN) {
            return mod_api::Flow::Continue;
        }
        if self.painter.release() {
            mod_api::Flow::Cancel
        } else {
            mod_api::Flow::Continue
        }
    }

    /// The painter screen asked to close and, on Apply, the command that
    /// stores its settings on the brush (the input hooks' host only reads).
    fn client_tick_pre(&self, host: &mut dyn ClientHost, _event: &mut ClientTickPreEvent) {
        support::finish_painter(host, &self.painter);
    }

    /// The command the painter screen sends: `/glassential painter ...`.
    fn register_commands(&self, _host: &mut dyn ServerHost, event: &mut RegisterCommandsEvent<'_>) {
        event.commands.push(Command::new(painter::USAGE));
    }

    /// A line the dispatcher parsed and allowed: claim it when it is ours.
    fn run_mod_command(
        &self,
        host: &mut dyn ServerHost,
        event: &mut RunModCommandEvent<'_>,
    ) -> mod_api::Flow {
        let Some(args) = support::painter_args(event.command) else {
            return mod_api::Flow::Continue;
        };
        if support::run_painter_command(host, event.source, &args) {
            mod_api::Flow::Cancel
        } else {
            mod_api::Flow::Continue
        }
    }

    /// The ten colour-able shapes' models, declared once on the client before
    /// resources load: a plain form by its model id, a turned or UV-locked one
    /// as a rotated standalone form ([`shape_models::FORMS`]).
    fn standalone_models(
        &self,
        _context: &RegistrationContext,
        event: &mut StandaloneModelsEvent<'_>,
    ) {
        for form in shape_models::FORMS {
            if form.turns == [0, 0, 0] && !form.uvlock {
                event.models.push(form.id.to_string());
            } else {
                event.forms.push(StandaloneModelForm::Rotated {
                    id: form.id.to_string(),
                    model: form.model.to_string(),
                    turns: form.turns,
                    uvlock: form.uvlock,
                });
            }
        }
    }

    /// Every successful model load: resolve the shapes' forms to the handles
    /// the block entity renderer draws. A reload rebakes them, so the table is
    /// replaced (an old handle answers `ModelError::StaleModel`).
    fn model_baking_completed(
        &self,
        host: &mut dyn ClientHost,
        _event: &mut ModelBakingCompletedEvent,
    ) {
        let assets = host.render_assets();
        let mut resolved = vec![None; shape_models::FORMS.len()];
        for (index, form) in shape_models::FORMS.iter().enumerate() {
            let Ok(id) = Identifier::parse(form.id) else {
                continue;
            };
            if let Ok(model) = assets.model(&id) {
                resolved[index] = Some(model);
            }
        }
        self.models.replace(resolved);
    }

    /// A smart pane was placed, replaced or removed: its panel changed shape, so rebuild the
    /// cells around it after the level's next tick pass. Every other block's write is ignored,
    /// which is what keeps a mass change (a `fill`, an excavation) from marking thousands of
    /// cells the panel rule can never use.
    fn block_changed(&self, level: &dyn LevelHost, event: &mut BlockChangedEvent) {
        support::on_block_changed(&self.dirty, level, event);
    }

    /// Whether the mod hears entity ticks: without this answer none is told.
    fn entity_tick_listened(
        &self,
        _host: &mut dyn ServerHost,
        event: &mut EntityTickListenedEvent,
    ) {
        support::listen(event);
    }

    /// One entity ticked: a living entity standing on a lava lamp burns.
    fn entity_tick_post(&self, host: &mut dyn ServerHost, event: &mut EntityTickPostEvent) {
        support::entity_tick_post(host, event, &self.cuts);
    }

    /// One player ticked: the burn, at the moment the player resolves.
    fn player_tick_post(&self, host: HostSide, event: &mut PlayerTickPostEvent) {
        let HostSide::Server(host) = host else {
            return;
        };
        support::player_tick_post(host, event, &self.cuts);
    }

    /// Rebuild this level's marked smart-glass panels, in the level that has just ticked.
    fn level_tick_post(&self, host: HostSide<'_>, event: &mut LevelTickPostEvent) {
        let HostSide::Server(host) = host else {
            return;
        };
        support::on_level_tick_post(&self.dirty, host, event.level);
    }
}
