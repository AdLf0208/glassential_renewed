//! Game-side glue for Glassential's server behaviour: the redstone signal answers and the
//! smart-glass panel state.
//!
//! The retired `.hnmod` ran this file as the injected `glassential_state` module and reached it
//! from five per-hook helpers; the SDK calls the typed methods in [`crate::Mod`] instead (the
//! mapping is in `notes.md`, "Migration to the SDK format"). [`crate::runtime`] is the carried,
//! pure model of the 24 glasses and their facts; this module is the only place that reads the
//! world and writes it back.
//!
//! The panel rule, unchanged from the retired glue: a smart-glass panel is the six-neighbour
//! connected component of `glassential:smart_glass` around a changed cell. Its membership is the
//! whole component, canonically ordered in [`crate::panel`], and it is frosted (`powered=true`,
//! which selects the model) exactly when some cell of it has a neighbour signal — one value for
//! the whole component, so batches of one panel can never disagree. A rebuild happens at
//! `level_tick_post`, at most [`panel::CELLS_PER_TICK`] writes per level per tick, and the glue
//! ignores its own `powered` writes when it decides whether membership changed.

use std::collections::{HashMap, HashSet};
use std::sync::{Arc, Mutex, MutexGuard};

use mod_api::{
    ActiveEffect, AnalogOutputEvent, BlockChangedEvent, BlockEntityOnLoadEvent, BlockEntityPart,
    BlockEntityRef, BlockEntityShapes, BlockEntitySubmitEvent, BlockEntityUpdateTagEvent, BlockKey,
    BlockPart, BlockShapeKind, BlockSignalEvent, BlockState, BlockUpdateFlags, ClientHost,
    CommandArgumentValue, CommandInvocation, CommandSource, Compound, CubeFace, Direction,
    EntityInsideEvent, EntityRef, EntityTickListenedEvent, EntityTickPostEvent, EntityWrite, Flow,
    Hand, HasAnalogOutputEvent, Host, HostBlockStates, HostSide, HostTransaction, InsideEffect,
    InteractionResult, IsSignalSourceEvent, ItemPart, ItemPlace, ItemStack, LevelHost, LevelKey,
    LevelRandomHost, LevelRef, LevelTicksHost, LevelWriteHost, LightEmissionEvent, ModelRef,
    NeighborChangedEvent, NeighbourUpdate, PermissionLevel, PlayerRef, PlayerTickPostEvent,
    Registrar, ScreenRenderPostEvent, ServerHost, ShouldHideAdjacentFluidFaceEvent,
    StateForPlacementEvent, Tag, Text, TickBlockEvent, TooltipEvent, UpdateShapeEvent,
    UseItemEvent, UseItemOnEvent, UseOnEvent, UseWithoutItemEvent, backend_of,
};

use crate::connect::{Face, Links};
use crate::gravity;
use crate::lamp;
use crate::oneway;
use crate::panel;

/// The two upstream redstone glasses: `BlockState.isSignalSource` and 15 on every face
/// (`RedstoneGlassBlock.java:20-30` upstream).
const REDSTONE: [&str; 2] = [
    "glassential:glass_redstone",
    "glassential:glass_redstone_tinted",
];

/// The smart-glass block whose connected panel is frosted by a signal.
const SMART: &str = "glassential:smart_glass";

/// The two clear-fluid glasses whose six face booleans follow their own kind.
const CLEAR_FLUID: [&str; 2] = [
    "glassential:clear_fluid_glass",
    "glassential:clear_fluid_fake_glass",
];

/// The state property the frosted model is selected by.
const POWERED: &str = "powered";

/// The state property the colour-able light mode is mirrored into
/// (`ColorableGlass.LIT`, declared by the two full cubes).
const LIT: &str = "lit";

/// The six face neighbours, in the retired glue's order.
const NEIGHBOURS: [[i32; 3]; 6] = [
    [1, 0, 0],
    [-1, 0, 0],
    [0, 1, 0],
    [0, -1, 0],
    [0, 0, 1],
    [0, 0, -1],
];

/// The fall-distance cuts gravity glass's inside sweep queued, keyed by the entity id the two
/// events share, and consumed at the entity's own tick post.
///
/// The sweep can only queue the pin's closed inside writes, whose fall vocabulary is a reset
/// ([`EntityWrite::ResetFallDistance`]); upstream multiplies by [`gravity::FALL_DISTANCE_FACTOR`]
/// instead. `EntityRef::set_fall_distance` is the server host's operation for the exact cut and
/// is reachable at the tick post, so the swept distance is read in the sweep and carried here.
/// Ids are never reused while the server runs, so a stale entry (an entity that vanished before
/// its tick post) can only waste memory; the map is capped.
#[derive(Default)]
pub struct FallCuts {
    cuts: Mutex<HashMap<u32, f64>>,
}

impl FallCuts {
    /// Remember the cut for one entity; at most [`FallCuts::MAX_PENDING`] entities are kept.
    fn put(&self, entity: u32, cut: f64) {
        let mut cuts = self.cuts();
        if cuts.len() >= Self::MAX_PENDING && !cuts.contains_key(&entity) {
            cuts.clear();
        }
        cuts.insert(entity, cut);
    }

    /// The cut queued for this entity, removed so a landing cannot apply it twice.
    fn take(&self, entity: u32) -> Option<f64> {
        self.cuts().remove(&entity)
    }

    fn cuts(&self) -> MutexGuard<'_, HashMap<u32, f64>> {
        self.cuts
            .lock()
            .expect("the fall-cut lock is held for one insert or take")
    }

    /// More entries than this are all stale: every live cut is consumed in its own tick.
    const MAX_PENDING: usize = 256;
}

/// The colour-able block entities' handles, keyed by the level's own dimension id and position.
///
/// `analog_output` is handed only a `LevelHost`, which cannot resolve a block entity from a
/// position (the position-to-handle reads are `BlockEntitiesHost`, not part of that hook's
/// host). The handle is therefore kept from the moments that do have it:
/// `block_entity_on_load` for every entity that loads or is placed, and the brush's own click.
/// A stale handle reads `None` from `LevelHost::block_entity_data`, the same answer as an
/// absent one, so a replaced entity can only go quiet until its own load notice replaces the
/// entry. One entry per loaded colour-able block entity, a few dozen bytes each.
#[derive(Default)]
pub struct ColorableRefs {
    refs: Mutex<HashMap<(LevelKey, [i32; 3]), BlockEntityRef>>,
}

impl ColorableRefs {
    /// Remember the handle of the entity at `pos`; a replacement overwrites the old one.
    fn put(&self, dimension: LevelKey, pos: [i32; 3], entity: BlockEntityRef) {
        self.refs().insert((dimension, pos), entity);
    }

    /// The handle last seen at `pos`, if any.
    fn get(&self, dimension: LevelKey, pos: [i32; 3]) -> Option<BlockEntityRef> {
        self.refs().get(&(dimension, pos)).copied()
    }

    fn refs(&self) -> MutexGuard<'_, HashMap<(LevelKey, [i32; 3]), BlockEntityRef>> {
        self.refs
            .lock()
            .expect("the colour-able handle lock is held for one insert or lookup")
    }
}

/// The cells a rebuild still owes, keyed by the level's own dimension id and a block position.
///
/// One set for the session, shared with the smart-glass Part (see [`crate::Mod`]); the lock is
/// dropped before any game call, so a read that fires another hook can re-enter it.
#[derive(Default)]
pub struct Dirty {
    cells: Mutex<HashSet<(LevelKey, [i32; 3])>>,
}

impl Dirty {
    /// The cell and its six neighbours: a panel standing here may have changed shape or power.
    fn mark(&self, dimension: LevelKey, pos: [i32; 3]) {
        let mut guard = self.cells();
        mark_in(&mut guard, dimension, pos);
    }

    /// This dimension's cells, removed from the set so the next pass starts empty.
    fn take(&self, dimension: LevelKey) -> Vec<[i32; 3]> {
        let mut guard = self.cells();
        let mut mine = Vec::new();
        guard.retain(|(dim, pos)| {
            if *dim == dimension {
                mine.push(*pos);
                false
            } else {
                true
            }
        });
        mine
    }

    fn cells(&self) -> MutexGuard<'_, HashSet<(LevelKey, [i32; 3])>> {
        self.cells
            .lock()
            .expect("the dirty-cell lock is held for one insert or drain")
    }
}

fn mark_in(cells: &mut HashSet<(LevelKey, [i32; 3])>, dimension: LevelKey, pos: [i32; 3]) {
    cells.insert((dimension, pos));
    for [dx, dy, dz] in NEIGHBOURS {
        cells.insert((dimension, [pos[0] + dx, pos[1] + dy, pos[2] + dz]));
    }
}

// ---------------------------------------------------------------------------
// The two block Parts
// ---------------------------------------------------------------------------

/// The two redstone glasses: a signal source returning 15 on every face.
///
/// The Part is attached only to those two blocks, so it answers without testing an id — and
/// therefore without a registry read on a hook the level asks very often.
pub struct Redstone;

#[mod_api::horizon_part]
impl BlockPart for Redstone {
    /// `BlockState.getDirectSignal`/`getSignal`: 15 on every face.
    fn block_signal(&self, _level: &dyn LevelHost, event: &mut BlockSignalEvent) {
        event.signal = 15;
    }

    /// `BlockState.isSignalSource`: so redstone wire beside the pane connects to it.
    fn is_signal_source(&self, _level: &dyn LevelHost, event: &mut IsSignalSourceEvent) {
        event.source = true;
    }
}

/// Smart glass: every neighbour update may change what powers its panel.
pub struct Smart {
    dirty: Arc<Dirty>,
}

#[mod_api::horizon_part]
impl BlockPart for Smart {
    /// The vanilla neighbour update the upstream block answers (`SmartGlassBlock.neighborChanged`):
    /// remember the cell for the panel rebuild after the level's tick.
    fn neighbor_changed(&self, _level: &mut dyn LevelTicksHost, event: &mut NeighborChangedEvent) {
        self.dirty.mark(
            event.dimension.key(),
            [event.pos.x, event.pos.y, event.pos.z],
        );
    }
}

/// A clear-fluid glass: the six face booleans follow the block beside each face.
///
/// Upstream derives them in two moments, and so does this Part: `getStateForPlacement` picks the
/// state the block is placed with ([`BlockPart::state_for_placement`]), and `updateShape` answers
/// the state it takes when a neighbour changes ([`BlockPart::update_shape`]). A face links only to
/// the *same* block, so `clear_fluid_glass` and `clear_fluid_fake_glass` never link to each other;
/// the Part is attached per block and carries that block's own key, so the test costs one
/// comparison and no registry lookup.
pub struct Connected {
    block: BlockKey,
}

#[mod_api::horizon_part]
impl BlockPart for Connected {
    /// The state the block is placed with: the six faces, as its neighbours are.
    ///
    /// `None` leaves vanilla's answer, which is the block's default state — every face false —
    /// and that is also what this rule wants when nothing beside the block is the same block, so
    /// an isolated pane costs no write.
    fn state_for_placement(
        &self,
        level: &dyn LevelHost,
        event: &mut StateForPlacementEvent<'_>,
    ) -> Option<Option<BlockState>> {
        let pos = event.context.pos;
        let links = self.links(level, [pos.x, pos.y, pos.z], None);
        apply(level, event.state, links).map(Some)
    }

    /// The state the block takes now that its neighbour in `event.direction` changed.
    ///
    /// `None` keeps the state as it is, so a neighbour that cannot change any face costs nothing.
    fn update_shape(
        &self,
        level: &mut dyn LevelTicksHost,
        event: &mut UpdateShapeEvent,
    ) -> Option<BlockState> {
        let pos = [event.pos.x, event.pos.y, event.pos.z];
        let links = self.links(
            level,
            pos,
            Some((face_of(event.direction), event.neighbour)),
        );
        apply(level, event.state, links)
    }
}

impl Connected {
    /// The six faces of the block at `pos`, read from the block beside each one.
    ///
    /// `changed` is the neighbour a shape update is about: its new state comes from the event
    /// rather than from the level, which may still hold the one it replaced.
    fn links(
        &self,
        level: &dyn LevelHost,
        pos: [i32; 3],
        changed: Option<(Face, BlockState)>,
    ) -> Links {
        Links::from_connected(|face| {
            let beside = match changed {
                Some((changed_face, state)) if changed_face == face => Some(state),
                _ => {
                    let [dx, dy, dz] = face.offset();
                    level.block_state([pos[0] + dx, pos[1] + dy, pos[2] + dz])
                }
            };
            beside.is_some_and(|state| state.block() == self.block)
        })
    }
}

/// A clear-fluid glass: the fluid beside it does not draw its face toward the glass.
///
/// Upstream's `getOcclusionShape` (`ClearFluidGlassBlock.java:129-146`) unions a
/// 0.01-thick plate on every side whose neighbour fluid is in
/// `#glassential:clear_fluid_glass_fluids` (its datagen fills the tag with
/// `#minecraft:water`). The pin asks this Part once per state, fluid and direction and
/// folds the answers into the table the fluid mesher reads; [`crate::fluid`] is the rule.
/// The answer depends on the fluid alone: upstream's plate toward a side exists exactly
/// when a tagged fluid is there, and the question is only asked at a face the fluid
/// draws toward the block.
pub struct FluidMask;

#[mod_api::horizon_part]
impl BlockPart for FluidMask {
    fn should_hide_adjacent_fluid_face(
        &self,
        host: &dyn ClientHost,
        event: &mut ShouldHideAdjacentFluidFaceEvent,
    ) {
        let fluid = event.fluid.fluid.id(host);
        if crate::fluid::hides_face(&fluid) {
            event.hidden = true;
        }
    }
}

/// Whether the mod hears entity ticks: without this answer the game tells none.
pub fn listen(event: &mut EntityTickListenedEvent) {
    event.listened = true;
}

/// One entity ticked: a living entity standing on a lava lamp and not
/// stepping carefully takes the burn — upstream's `stepOn`, tick by tick.
///
/// This runs inside the entity's own tick, where its reads resolve (at
/// `level_tick_post` the standing player's `on_block` read back `None`, and
/// `entity_inside` never fires for an entity standing exactly on the lamp's
/// top face, so neither moment can carry the burn; both measured in game).
/// The check is the block under the entity, re-read here, so stepping off
/// the lamp ends the burn the same tick.
pub fn entity_tick_post(
    host: &mut dyn ServerHost,
    event: &mut EntityTickPostEvent,
    cuts: &FallCuts,
) {
    // Players burn in `player_tick_post`: their entity-tick reads do not
    // resolve here (measured: no burn over 100 standing ticks), while a
    // player's own tick hook runs with the player acting.
    if event.kind == "minecraft:player" {
        return;
    }
    let Some(level) = host.level(event.dimension) else {
        return;
    };
    let Some(entity) = host.entity(event.entity) else {
        return;
    };
    burn_if_on_lamp(host, level, entity);
    gravity_tick(host, level, entity, cuts);
}

/// One player ticked: the same burn, at the moment the player resolves.
pub fn player_tick_post(
    host: &mut dyn ServerHost,
    event: &mut PlayerTickPostEvent,
    cuts: &FallCuts,
) {
    let entity = event.player.entity();
    let Some(level) = entity.level(&*host) else {
        return;
    };
    burn_if_on_lamp(host, level, entity);
    gravity_tick(host, level, entity, cuts);
    cut_player_fall_distance(host, level, entity);
    gravity_player_velocity(host, level, event.player);
}

/// The burn itself: `entity` standing on a lava lamp, living and not
/// stepping carefully, takes 1.0 of `hot_floor`.
fn burn_if_on_lamp(host: &mut dyn ServerHost, level: LevelRef, entity: EntityRef) {
    let Some(on) = entity.on_block(&*host) else {
        return;
    };
    let lamp_keys: Vec<BlockKey> = lamp::LAVA_LAMPS
        .iter()
        .filter_map(|id| host.block_key(id))
        .collect();
    let standing_block = level.block(&*host, on);
    if !standing_block.is_some_and(|block| lamp_keys.contains(&block)) {
        return;
    }
    let living = host.living(entity).is_some();
    let sneaking = entity.is_shift_key_down(&*host).unwrap_or(false);
    let cooldown = entity.damage_cooldown_time(&*host);
    // Only call `hurt` once the damage cooldown has run out: calling it
    // every tick answers false and (measured) never lets the burn land
    // again, so the attempts themselves must be throttled by the cooldown.
    if lamp::should_hurt(living, sneaking) && cooldown == Some(0) {
        let _ = entity.hurt(host, lamp::DAMAGE_TYPE, lamp::DAMAGE_AMOUNT, None, None);
    }
}

/// A lava lamp: water from above schedules the bubble tick, and the tick
/// turns the water above into a downward bubble column — upstream's
/// `CustomGlassBlock.updateShape`/`tick` (the burn is `stepOn`, carried by
/// [`entity_tick_post`] above).
pub struct Lamp {
    block: BlockKey,
    water: BlockKey,
    bubble: BlockKey,
}

#[mod_api::horizon_part]
impl BlockPart for Lamp {
    /// Water arriving from above schedules this lamp's tick 20 ticks out.
    fn update_shape(
        &self,
        level: &mut dyn LevelTicksHost,
        event: &mut UpdateShapeEvent,
    ) -> Option<BlockState> {
        if lamp::schedule_bubble(
            event.direction == Direction::Up,
            event.neighbour.block() == self.water,
        ) {
            level.schedule_block_tick(
                [event.pos.x, event.pos.y, event.pos.z],
                self.block,
                lamp::BUBBLE_DELAY_TICKS,
            );
        }
        None
    }

    /// The scheduled tick: water still above becomes `bubble_column[drag=true]`.
    fn tick_block(&self, level: &mut dyn LevelWriteHost, event: &mut TickBlockEvent) -> Flow {
        let above = [event.pos.x, event.pos.y + 1, event.pos.z];
        let above_is_water = level
            .block_state(above)
            .is_some_and(|state| state.block() == self.water);
        if lamp::bubble_column_due(above_is_water)
            && let Some(state) = level
                .block_state_default(self.bubble)
                .and_then(|state| level.state_with_property(state, "drag", "true"))
        {
            level.set_block(
                above,
                state,
                BlockUpdateFlags::NEIGHBORS | BlockUpdateFlags::CLIENTS,
            );
        }
        Flow::Continue
    }
}

// ---------------------------------------------------------------------------
// The one-way glasses
// ---------------------------------------------------------------------------

/// The saved key of the mimic block id on a one-way glass' block entity
/// (`OneWayGlassBlockEntity.saveAdditional`: `Mimic`).
const MIMIC: &str = "Mimic";

/// The state property the mimic side is selected by (`OneWayGlassBlock.OPAQUE_FACE`).
const OPAQUE_FACE: &str = "opaque_face";

/// A one-way glass: `opaque_face` picks the side that hides the mimic block's
/// texture; every other side stays glass.
///
/// Upstream bakes a model per state (`OneWayBakedModel`) that swaps the
/// opaque side's quads for the mimic block model's. The pin cannot load a
/// custom baked model, so the static model draws nothing
/// (`render_shape: entityblock_animated`) and this Part draws the cube in
/// `block_entity_submit` instead: the mimic's first side sprite on the
/// opaque face, glass on the other five. The block entity holds the mimic
/// (`Mimic`, a block id), synced to clients by its update tag.
pub struct OneWay;

#[mod_api::horizon_part]
impl BlockPart for OneWay {
    /// `OneWayGlassBlock.getStateForPlacement`: the opaque face is opposite
    /// the placer's nearest looking direction.
    fn state_for_placement(
        &self,
        level: &dyn LevelHost,
        event: &mut StateForPlacementEvent<'_>,
    ) -> Option<Option<BlockState>> {
        let face = match event.context.source {
            mod_api::PlacementSource::Player { yaw, pitch, .. } => {
                oneway::placement_opaque(yaw, pitch)
            }
            // `DirectionalPlaceContext.getNearestLookingDirection` has no
            // player to read and answers Down (`place.rs` at the pin), so the
            // opaque face is its opposite.
            _ => "up",
        };
        let state = level.state_with_property(event.state, OPAQUE_FACE, face)?;
        (state != event.state).then_some(Some(state))
    }

    /// `OneWayGlassBlock.useItemOn`: a clicked face with a block item re-aims
    /// `opaque_face` there and stores that block as the mimic; another
    /// one-way glass is refused (upstream's recursion guard). A non-block
    /// item ends the click, as upstream's `FAIL` does.
    fn use_item_on(
        &self,
        host: &mut dyn ServerHost,
        event: &mut UseItemOnEvent<'_>,
    ) -> Option<InteractionResult> {
        let face = oneway::face_name(event.click.hit.face)?;
        let pos = event.click.pos;
        let Some(stack) = event.click.stack else {
            // The empty hand re-aims in `use_without_item`, which the pin runs
            // for the main hand only; answering here would also re-aim from
            // the off hand's empty click after a main-hand click that changed
            // nothing (measured: a stick click re-aimed the face).
            return None;
        };
        let Some(block) = host.item_block(stack.item()) else {
            return Some(InteractionResult::Fail);
        };
        // The one-way glasses are refused as a mimic (upstream's recursion guard).
        let one_way = oneway::ONE_WAY
            .iter()
            .filter_map(|id| host.block_key(id))
            .any(|key| key == block);
        if one_way {
            return Some(InteractionResult::Fail);
        }
        host.set_block_property(pos, OPAQUE_FACE, face);
        if let Some(state) = host
            .block_state_default(block)
            .and_then(|state| host.block_state_string(state))
        {
            store_mimic(host, event.click.dimension.key().id(), pos, &state);
        }
        Some(InteractionResult::Consume)
    }

    /// `OneWayGlassBlock.useWithoutItem`: the empty hand re-aims the face and
    /// keeps the mimic. The pin also reaches this with an item held (it maps a
    /// block's `Fail` to vanilla's `PASS` and follows that with
    /// `useWithoutItem`); upstream's method is the empty-hand one, so a held
    /// item changes nothing here.
    fn use_without_item(
        &self,
        host: &mut dyn ServerHost,
        event: &mut UseWithoutItemEvent<'_>,
    ) -> Option<InteractionResult> {
        let hand = if event.click.stack.is_some() {
            oneway::Hand::Holding
        } else {
            oneway::Hand::Empty
        };
        if !oneway::reaims(hand) {
            return None;
        }
        let face = oneway::face_name(event.click.hit.face)?;
        Some(re_aim(host, event.click.pos, face))
    }
}

#[mod_api::horizon_part]
impl BlockEntityPart for OneWay {
    /// `BlockEntity.getUpdateTag`: the mimic block id, empty when none, so a
    /// cleared mimic reaches a client whose copy still shows the old one.
    fn block_entity_update_tag(
        &self,
        event: &mut BlockEntityUpdateTagEvent<'_>,
    ) -> Option<Compound> {
        let mimic = string_tag(&event.entity.nbt, MIMIC).unwrap_or_default();
        let mut tag = Compound::new();
        tag.insert(MIMIC.into(), Tag::String(mimic.as_str().into()));
        Some(tag)
    }

    /// `OneWayGlassBlockEntityRenderer.submit`, through `OneWayBakedModel`:
    /// one cube, glass on every face but the opaque one, which wears the
    /// mimic block's sprite (its first on that side; a model with several
    /// layers there is simplified to the first, recorded in `notes.md`).
    fn block_entity_submit(&self, host: &dyn ClientHost, event: &mut BlockEntitySubmitEvent<'_>) {
        let state = host.block_state_string(event.state);
        let opaque = state.as_deref().and_then(oneway::opaque_face_of);
        let face = opaque.and_then(|face| oneway::FACES.iter().position(|known| *known == face));
        let mimic = string_tag(&event.entity.nbt, MIMIC);
        let glass_id = oneway::glass_sprite_block(event.block);
        let glass = face.and_then(|i| side_sprite(host, glass_id, i));
        let mimic = mimic
            .as_deref()
            .filter(|id| oneway::mimic_allowed(id))
            .and_then(|id| face.and_then(|i| side_sprite(host, id, i)));
        let camera = host.camera().map(|camera| camera.position);
        let mut faces = [None; 6];
        for (i, mimic_face) in oneway::mimic_faces(opaque.unwrap_or("")).iter().enumerate() {
            if *mimic_face {
                // The mimic only from its own side: the draw is double-sided, and
                // upstream's baked model is backface-culled (`oneway::camera_in_front`).
                let in_front = camera.is_none_or(|camera| {
                    oneway::camera_in_front(event.pos, oneway::FACES[i], camera)
                });
                if in_front {
                    faces[i] = mimic
                        .as_ref()
                        .or(glass.as_ref())
                        .map(|name| CubeFace::new(name));
                }
            } else {
                faces[i] = glass.as_ref().map(|name| CubeFace::new(name));
            }
        }
        // The box is in texels of 16 per block (a model element's units).
        event.draw.cube([0.0; 3], [16.0; 3], faces, 0x00FF_FFFF);
    }
}

// ---------------------------------------------------------------------------
// The colour-able painter
// ---------------------------------------------------------------------------

/// The brush item upstream registers as `glassential:glass_painter`
/// (`GlassentialBlocks.java:402-403`).
const PAINTER: &str = "glassential:glass_painter";

/// A colour-able glass: the brush writes its colour into the block entity, and
/// every carried block of the family draws with that colour.
///
/// Upstream's `ColorableGlassBlock` holds a `ColorableGlassBlockEntity` whose
/// `GlassSettings` colour a `BlockColors` tint handler reads at the position
/// (`ClientModEvents.java:88-93`). The pin's block tint source is asked for a
/// meshing region that has **no block entities** (`BlockAndTintGetter`), so the
/// tint cannot come from the block entity on that path; instead the two full
/// cubes render through `block_entity_submit` (`render_shape:
/// ENTITYBLOCK_ANIMATED`), where the synced block entity is at hand and
/// `BlockEntityDrawContext::cube` takes a tint, and the ten shapes draw their
/// own blockstate models the same way ([`crate::shape_draw`] picks them,
/// [`crate::shape_models`] is the generated table, and `draw.model` takes the
/// tint on the faces whose models carry a tint index).
pub struct Colorable {
    /// The shapes' standalone models, resolved at bake time.
    pub models: Arc<ShapeModels>,
    /// The family's block entity handles, kept for the comparator answer.
    pub refs: Arc<ColorableRefs>,
}

/// The resolved standalone models of the ten colour-able shapes, by
/// [`crate::shape_models::FORMS`] index.
///
/// `Hooks::model_baking_completed` fills it once per successful resource load
/// (a reload rebakes, so the table is replaced, never merged: the previous
/// load's handles answer `ModelError::StaleModel`). The Part reads it while it
/// draws, and holds no lock across a game call.
#[derive(Default)]
pub struct ShapeModels {
    resolved: Mutex<Vec<Option<ModelRef>>>,
}

impl ShapeModels {
    /// Replaces every handle with this load's answers (a failed resolve is
    /// `None`, and draws nothing until the next load).
    pub fn replace(&self, resolved: Vec<Option<ModelRef>>) {
        *self
            .resolved
            .lock()
            .expect("the shape models lock is not poisoned") = resolved;
    }

    /// The baked handle of `form`, or `None` when it did not resolve.
    pub fn get(&self, form: usize) -> Option<ModelRef> {
        self.resolved
            .lock()
            .expect("the shape models lock is not poisoned")
            .get(form)
            .copied()
            .flatten()
    }
}

#[mod_api::horizon_part]
impl BlockPart for Colorable {
    /// `ColorableGlassBlock.hasAnalogOutputSignal` (`:89-93`): every colour-able block
    /// answers a comparator, whatever its stored strength, so the comparator asks for the
    /// real value instead of reading the template's.
    fn has_analog_output(&self, _level: &dyn LevelHost, event: &mut HasAnalogOutputEvent) {
        event.output = true;
    }

    /// `ColorableGlassBlock.getAnalogOutputSignal` (`:95-98`) over
    /// `ColorableGlass.analogSignal`: the strength stored on the block entity, 0 when
    /// there is none. The hook's host cannot resolve the entity from the position, so
    /// the handle comes from [`ColorableRefs`] (its load notice or a paint) and the
    /// saved data is read live through it.
    fn analog_output(&self, level: &dyn LevelHost, event: &mut AnalogOutputEvent) {
        let pos = [event.pos.x, event.pos.y, event.pos.z];
        let stored = self
            .refs
            .get(event.dimension.key(), pos)
            .and_then(|entity| level.block_entity_data(entity))
            .and_then(|data| int_tag(&data, crate::painter::REDSTONE));
        event.output = crate::analog::output(stored);
    }

    /// `ColorableGlassBlock.getLightEmission` (`:104-111`): a stored `LIGHT`
    /// mode emits 15, whatever the state's own light is. The hook is asked only
    /// for a block that declares `dynamic_light` (all twelve do), and the light
    /// engine keeps this answer until the state changes or the chunk unloads,
    /// so a paint calls `LevelRef::check_light` to have it asked again.
    fn light_emission(&self, host: &dyn Host, event: &mut LightEmissionEvent) -> Option<u8> {
        let level = host.level(event.dimension.key().id())?;
        let entity = host.block_entity(level, [event.pos.x, event.pos.y, event.pos.z])?;
        let data = entity.data(host)?;
        let stored = string_tag(&data, crate::light::LIGHT);
        crate::light::Mode::parse(stored.as_deref()).emission()
    }

    /// `GlassPainterItem.useOn` (`:67-99`): a configured brush writes its
    /// settings onto the clicked block's entity. The Part is attached only to
    /// the colour-able blocks, so no block id test is needed; the held item
    /// decides whether this click is a paint at all. An unconfigured brush
    /// answers nothing, leaving the click to the block, as upstream's `PASS`.
    fn use_item_on(
        &self,
        host: &mut dyn ServerHost,
        event: &mut UseItemOnEvent<'_>,
    ) -> Option<InteractionResult> {
        let stack = event.click.stack?;
        if stack.item().id(host) != PAINTER {
            return None;
        }
        // `GlassPainterItem.isConfigured`: only a brush carrying a colour paints.
        crate::paint::brush_colour(custom_data_colour(stack))?;
        let settings = settings_of(stack);
        let level = host.level(event.click.dimension.key().id())?;
        let origin = event.click.pos;
        let origin_block = level.block(&*host, origin)?;
        // Upstream's walk (`ColorableGlass.paint`) compares the Block, so only
        // the same colour-able block joins the panel; an unloaded cell ends it
        // (`Level.isLoaded`).
        let cells = {
            let host_ref: &dyn ServerHost = &*host;
            let same = |pos: [i32; 3]| {
                level.is_loaded(host_ref, pos) && level.block(host_ref, pos) == Some(origin_block)
            };
            crate::paint::panel(origin, settings.whole, crate::paint::MAX_PANEL, same)
        };
        // A door is two blocks: upstream adds the other half of every painted
        // door half after the walk, so the set may exceed the cap by one each.
        let cells = {
            let host_ref: &dyn ServerHost = &*host;
            crate::paint::with_door_halves(&cells, |pos| {
                let half = level.block_property(host_ref, pos, "half")?;
                let other = match half.as_str() {
                    "lower" => [pos[0], pos[1] + 1, pos[2]],
                    "upper" => [pos[0], pos[1] - 1, pos[2]],
                    _ => return None,
                };
                (level.block(host_ref, other) == Some(origin_block)).then_some(other)
            })
        };
        let mut patch = Compound::new();
        patch.insert(crate::paint::COLOR.into(), Tag::Int(settings.color as i32));
        patch.insert(
            crate::light::LIGHT.into(),
            Tag::String(settings.light.name().into()),
        );
        patch.insert(
            crate::painter::REDSTONE.into(),
            Tag::Int(i32::from(settings.redstone)),
        );
        patch.insert(
            crate::painter::PASS.into(),
            Tag::String(settings.pass.name().into()),
        );
        patch.insert(
            crate::painter::INVISIBLE.into(),
            Tag::Byte(flag(settings.invisible)),
        );
        // Upstream mirrors the mode into the block state (`lit`/`dark`) and
        // lets that block update carry the new light; a part's answer is
        // kept until its state changes or a check, so the state is written
        // first and the check covers a block without the property (the ten
        // shapes declare none).
        let lit = if settings.light == crate::light::Mode::Light {
            "true"
        } else {
            "false"
        };
        let dimension = event.click.dimension.key();
        for pos in cells {
            let Some(entity) = host.block_entity(level, pos) else {
                continue;
            };
            if entity.merge_data(host, patch.clone()).is_ok() {
                // The handle the comparator hook cannot resolve itself, kept for it
                // (`analog_output` only gets a `LevelHost`).
                self.refs.put(dimension, pos, entity);
                host.set_block_property(pos, LIT, lit);
                level.check_light(host, pos);
                // The comparator mirror: a strength change without a state change
                // (a repaint) is invisible to comparators unless the level is told,
                // as vanilla's block entity change tells it.
                let state = level.block_state(&*host, pos);
                if let Some(state) = state {
                    let _ = level.update_neighbors(host, pos, state, NeighbourUpdate::OutputSignal);
                }
                // Upstream `ColorableGlass.collisionShape`: an entity the stored
                // pass mode lets through meets no collision. The pin publishes the
                // collision from the block entity (`shapes_from_block_entity`),
                // which carries no entity context: the player answer is the
                // faithful one (`Pass::lets_player`) and the other entity classes
                // are a recorded gap. The outline is kept so the block stays
                // pickable; `None` gives the declared shape back.
                let published = if settings.pass.lets_player() {
                    let outline = state.and_then(|state| {
                        level.block_shape(&*host, state, pos, BlockShapeKind::Outline)
                    });
                    outline.map(|outline| BlockEntityShapes::new(outline, Vec::new()))
                } else {
                    None
                };
                let _ = entity.set_shapes(host, published);
            }
        }
        Some(InteractionResult::Consume)
    }
}

#[mod_api::horizon_part]
impl BlockEntityPart for Colorable {
    /// Every colour-able entity that loads or is placed hands over its handle, so
    /// `analog_output` can read its saved data later ([`ColorableRefs`]).
    fn block_entity_on_load(&self, host: HostSide, event: &mut BlockEntityOnLoadEvent) {
        let HostSide::Server(server) = host else {
            return;
        };
        let Some(level) = event.entity.level(&*server) else {
            return;
        };
        let Some(dimension) = level
            .dimension()
            .id(&*server)
            .and_then(|id| LevelKey::parse(&id).ok())
        else {
            return;
        };
        let Some(pos) = event.entity.position(&*server) else {
            return;
        };
        self.refs.put(dimension, pos, event.entity);
    }

    /// `BlockEntity.getUpdateTag`: the stored colour and light mode, so a client
    /// draws the tint and asks its own light parts with what the server saved
    /// (an empty tag when none is stored, clearing a client's old copy).
    fn block_entity_update_tag(
        &self,
        event: &mut BlockEntityUpdateTagEvent<'_>,
    ) -> Option<Compound> {
        let mut tag = Compound::new();
        if let Some(colour) = int_tag(&event.entity.nbt, crate::paint::COLOR) {
            tag.insert(crate::paint::COLOR.into(), Tag::Int(colour));
        }
        if let Some(light) = string_tag(&event.entity.nbt, crate::light::LIGHT) {
            tag.insert(
                crate::light::LIGHT.into(),
                Tag::String(light.as_str().into()),
            );
        }
        Some(tag)
    }

    /// The whole colour-able family, drawn with its stored colour: the two full
    /// cubes as a tinted cube, and each of the ten shapes as the models its
    /// blockstate selects (`draw.model`, which tints the faces whose model
    /// carries a tint index).
    fn block_entity_submit(&self, host: &dyn ClientHost, event: &mut BlockEntitySubmitEvent<'_>) {
        let stored = int_tag(&event.entity.nbt, crate::paint::COLOR).map(|c| c as u32);
        let tint = crate::paint::tint(stored);
        if crate::paint::is_tinted_cube(event.block) {
            let Some(sprites) = host
                .block_sprites(&[event.state])
                .into_iter()
                .next()
                .flatten()
            else {
                return;
            };
            let mut faces = [None; 6];
            for (i, side) in sprites.sides.iter().enumerate() {
                if let Some(face) = side.first() {
                    faces[i] = Some(CubeFace::new(face.texture.as_str()));
                }
            }
            // The box is in texels of 16 per block (a model element's units).
            event.draw.cube([0.0; 3], [16.0; 3], faces, tint);
            return;
        }
        let Some(state) = host.block_state_string(event.state) else {
            return;
        };
        for form in crate::shape_draw::forms_for(event.block, &state) {
            let Some(model) = self.models.get(form) else {
                continue;
            };
            // `draw.model` takes 0xAARRGGBB, alpha included: the stored colour is opaque.
            let _ = event.draw.model(model, 0xFF00_0000 | tint);
        }
    }
}

/// The `Color` a stack's `minecraft:custom_data` carries, or `None` for an
/// unconfigured brush (`GlassPainterItem.settings` over `CustomData`).
fn custom_data_colour(stack: &ItemStack) -> Option<u32> {
    let patch = stack.components()?.as_nbt();
    let Some(Tag::Compound(data)) = patch.get(&"minecraft:custom_data".into()) else {
        return None;
    };
    int_tag(data, crate::paint::COLOR).map(|colour| colour as u32)
}

/// An int tag of `compound`.
fn int_tag(compound: &Compound, key: &str) -> Option<i32> {
    let Tag::Int(value) = compound.get(&key.into())? else {
        return None;
    };
    Some(*value)
}

/// Re-aims `opaque_face` at `face`; upstream answers `SUCCESS` after its write.
fn re_aim(host: &mut dyn ServerHost, pos: [i32; 3], face: &str) -> InteractionResult {
    host.set_block_property(pos, OPAQUE_FACE, face);
    InteractionResult::Success
}

/// Stores `block` as the mimic on the block entity at `pos`, through the vanilla
/// write that saves and syncs it (`/data merge block`'s path).
fn store_mimic(host: &mut dyn ServerHost, dimension: &str, pos: [i32; 3], block: &str) -> bool {
    let Some(level) = host.level(dimension) else {
        return false;
    };
    let Some(entity) = host.block_entity(level, pos) else {
        return false;
    };
    let mut patch = Compound::new();
    patch.insert(MIMIC.into(), Tag::String(block.into()));
    matches!(entity.merge_data(host, patch), Ok(true))
}

/// The first sprite a block's model draws on side `side`, in [`Direction`]'s
/// order (down, up, north, south, west, east), falling back to any side with one.
fn side_sprite(host: &dyn ClientHost, block: &str, side: usize) -> Option<String> {
    let state = host.block_state_id(block)?;
    let sprites = host.block_sprites(&[state]).into_iter().flatten().next()?;
    let mut sides = sprites.sides;
    if let Some(face) = sides[side].first() {
        return Some(face.texture.clone());
    }
    sides
        .iter_mut()
        .find_map(|faces| faces.first().map(|face| face.texture.clone()))
}

/// A string tag of `compound`, empty strings as none (framedblocks' read).
fn string_tag(compound: &Compound, key: &str) -> Option<String> {
    let Tag::String(value) = compound.get(&key.into())? else {
        return None;
    };
    let value = value.to_string_lossy();
    (!value.is_empty()).then_some(value)
}

/// The face a direction names.
fn face_of(direction: Direction) -> Face {
    match direction {
        Direction::Down => Face::Down,
        Direction::Up => Face::Up,
        Direction::North => Face::North,
        Direction::South => Face::South,
        Direction::West => Face::West,
        Direction::East => Face::East,
    }
}

/// `state` with its six face properties set as `links` says, or `None` when that changes nothing.
///
/// A property the declaration is missing makes the whole answer `None` rather than a half-written
/// state: the caller then keeps vanilla's state (the default, every face false), and
/// `connect`'s declaration test is what keeps the two in step.
fn apply(level: &dyn LevelHost, state: BlockState, links: Links) -> Option<BlockState> {
    let mut answered = state;
    for face in Face::ALL {
        let value = if links.is_connected(face) {
            "true"
        } else {
            "false"
        };
        answered = level.state_with_property(answered, face.property(), value)?;
    }
    (answered != state).then_some(answered)
}

/// The carried items' hover lines: upstream's per-class `appendHoverText`,
/// answered from the pure [`crate::tooltip`] table. Attached to every carried
/// item; the plain glasses' empty answer adds nothing.
pub struct Tips;

#[mod_api::horizon_part]
impl ItemPart for Tips {
    fn tooltip(&self, host: &dyn ClientHost, event: &mut TooltipEvent) {
        let item = event.stack.item().id(host);
        for (key, shade) in crate::tooltip::lines_for(&item) {
            event
                .lines
                .push((Text::translate(key, Vec::new()), shade.rgba()));
        }
    }
}

// ---------------------------------------------------------------------------
// The painter's settings GUI
// ---------------------------------------------------------------------------

/// The custom-data component every brush setting lives in.
const CUSTOM_DATA: &str = "minecraft:custom_data";

/// What a click asked the next client tick to do.
enum Pending {
    /// Close the screen and run this command line.
    Apply(String),
    /// Close the screen, writing nothing.
    Cancel,
}

/// The painter screen's state, shared between the brush's [`Painter`] part
/// (which opens it with the held stack's settings) and the session hooks (which
/// draw it, take its clicks and act on Apply).
///
/// The input hooks receive a read-only `ClientHost`, so a click only records
/// what to do; the next `client_tick_pre` (a mutable host) closes the screen and
/// sends the command. Interior mutability is the pin's own pattern for a screen
/// owned by a `'static` part (`mod_api::client::widgets` keeps its widgets the
/// same way).
#[derive(Default)]
pub struct PainterUi {
    /// The picker the open screen edits; `None` while it is closed.
    open: Mutex<Option<crate::painter::Picker>>,
    /// What the next client tick does.
    pending: Mutex<Option<Pending>>,
}

impl PainterUi {
    /// Begins a screen session from the brush's stored settings.
    fn seed(&self, settings: crate::painter::Settings) {
        *self.open.lock().expect("painter lock") = Some(crate::painter::Picker::new(settings));
        *self.pending.lock().expect("painter lock") = None;
    }

    /// Forgets the session: the screen could not open, or it has just closed.
    fn clear(&self) {
        *self.open.lock().expect("painter lock") = None;
    }

    /// A copy of the open screen's picker.
    fn picker(&self) -> Option<crate::painter::Picker> {
        *self.open.lock().expect("painter lock")
    }

    /// Records what the next client tick does.
    fn pend(&self, action: Pending) {
        *self.pending.lock().expect("painter lock") = Some(action);
    }

    /// Applies a click at `at` (GUI pixels); true when a control took it.
    pub fn click(&self, at: [f32; 2]) -> bool {
        let Some(action) = crate::painter::hit(at) else {
            return false;
        };
        let mut open = self.open.lock().expect("painter lock");
        let Some(picker) = open.as_mut() else {
            return false;
        };
        match picker.click(action) {
            crate::painter::Click::Changed | crate::painter::Click::Unchanged => {}
            crate::painter::Click::Apply => self.pend(Pending::Apply(picker.settings.command())),
            crate::painter::Click::Cancel => self.pend(Pending::Cancel),
        }
        true
    }

    /// Follows a held click to `at` (GUI pixels); true while a drag runs.
    pub fn drag(&self, at: [f32; 2]) -> bool {
        let mut open = self.open.lock().expect("painter lock");
        let Some(picker) = open.as_mut() else {
            return false;
        };
        picker.drag(at) != crate::painter::Click::Unchanged
    }

    /// Ends a held click; true when one was held.
    pub fn release(&self) -> bool {
        let mut open = self.open.lock().expect("painter lock");
        open.as_mut().is_some_and(|picker| picker.release())
    }

    /// The pending action, taken once (the screen is forgotten with it).
    fn take(&self) -> Option<Pending> {
        let pending = self.pending.lock().expect("painter lock").take();
        if pending.is_some() {
            self.clear();
        }
        pending
    }
}

/// The brush: a right click opens the painter screen on the client, and the
/// server side keeps upstream's `sidedSuccess` answer (`GlassPainterItem.use`).
pub struct Painter {
    /// The screen state shared with the session hooks.
    pub ui: Arc<PainterUi>,
}

#[mod_api::horizon_part]
impl ItemPart for Painter {
    /// `GlassPainterItem.useOn`: on the client it answers for a colour-able block so the
    /// brush's `use` (the painter screen) is not reached over a block the server paints;
    /// on the server a sneaking click is the eyedropper ([`eyedrop`]).
    fn use_on(&self, host: HostSide, event: &mut UseOnEvent<'_>) -> Option<InteractionResult> {
        match host {
            HostSide::Client(client) => {
                let dimension = client.local_player()?.dimension(&*client)?;
                let id = format!("{}:{}", dimension.namespace(), dimension.path());
                let level = client.level(&id)?;
                let block = level.block(&*client, event.pos)?;
                if crate::paint::is_colorable(&block.id(&*client)) {
                    Some(InteractionResult::Success)
                } else {
                    None
                }
            }
            HostSide::Server(server) => eyedrop(server, event),
        }
    }

    /// `GlassPainterItem.use`: the brush's screen. Upstream passes while sneaking (that
    /// combo is the eyedropper's), so a sneak click never opens it.
    fn use_item(&self, host: HostSide, event: &mut UseItemEvent<'_>) -> Option<InteractionResult> {
        match host {
            HostSide::Client(client) => {
                let entity = client.entity(event.player_entity_id as u32);
                let sneaking = entity
                    .zip(backend_of(client))
                    .and_then(|(entity, backend)| backend.entity_is_shift_key_down(entity));
                if sneaking == Some(true) {
                    return None;
                }
                self.ui.seed(settings_of(event.stack));
                if client.mod_screen_open(crate::painter::SCREEN) {
                    Some(InteractionResult::Success)
                } else {
                    self.ui.clear();
                    None
                }
            }
            HostSide::Server(server) => {
                let entity = server.entity(event.player_entity_id as u32);
                let sneaking = entity
                    .zip(backend_of(&*server))
                    .and_then(|(entity, backend)| backend.entity_is_shift_key_down(entity));
                if sneaking == Some(true) {
                    return None;
                }
                Some(InteractionResult::SuccessServer)
            }
        }
    }
}

/// `GlassPainterItem.useOn`'s shift branch on the server: a sneaking brush click copies a
/// colour-able block's whole `GlassSettings` into the brush, keeping the brush's area flag.
///
/// Upstream does this on the client and sends a `GlassPainterPacket`; the pin's server half
/// reads the block entity and edits the held stack directly ([`ItemPlace::PlayerHand::edit`],
/// the same live-stack write the GUI's command uses).
///
/// The other-block colour fallback, upstream's step 2 (`MapColor.col` when no
/// `BlockColors` tint applies). Step 1 stays a gap: `ClientHost::block_tint_color`
/// is client-only with no client→server component write. The pin exposes the
/// state's `MapColor.id` and decodes a packed pixel to RGBA at full shade, which
/// equals `MapColor.col` (`horizon-items/src/blocks.rs:map_color_rgba`).
fn map_color_of(host: &dyn ServerHost, state: BlockState) -> Option<u32> {
    let facts = host.block_states();
    let id = facts.map_color(state)?;
    let packed = crate::painter::map_color_packed(id)?;
    crate::painter::map_color_rgb(facts.map_color_rgba(packed)?)
}

fn eyedrop(host: &mut dyn ServerHost, event: &mut UseOnEvent<'_>) -> Option<InteractionResult> {
    let entity = host.entity(event.player_entity_id as u32)?;
    if backend_of(&*host)?.entity_is_shift_key_down(entity) != Some(true) {
        return None;
    }
    let player = host.player(event.player)?;
    let level = backend_of(&*host)?.player_level(player)?;
    let state = level.block_state(&*host, event.pos)?;
    let settings = if crate::paint::is_colorable(&state.block().id(&*host)) {
        let block_entity = host.block_entity(level, event.pos)?;
        let data = block_entity.data(&*host)?;
        let block_settings = crate::painter::Settings::from_parts(
            int_tag(&data, crate::paint::COLOR).map(|color| color as u32),
            string_tag(&data, crate::light::LIGHT).as_deref(),
            int_tag(&data, crate::painter::REDSTONE),
            string_tag(&data, crate::painter::PASS).as_deref(),
            flag_tag(&data, crate::painter::INVISIBLE),
            false,
        );
        crate::painter::eyedropped(settings_of(event.stack), block_settings)
    } else {
        let color = map_color_of(&*host, state)?;
        crate::painter::Settings {
            color,
            ..settings_of(event.stack)
        }
    };
    let place = ItemPlace::PlayerHand {
        player: event.player,
        hand: event.hand,
    };
    let edited = host.transaction(|host, tx| -> Result<bool, ()> {
        Ok(place.edit(host, tx, |stack| write_settings(stack, settings)))
    });
    (edited == Ok(true)).then_some(InteractionResult::Consume)
}

/// The settings a stack's `minecraft:custom_data` carries, absent values
/// taking `GlassSettings`' fallbacks.
fn settings_of(stack: &ItemStack) -> crate::painter::Settings {
    let data = custom_data(stack);
    crate::painter::Settings::from_parts(
        int_tag(&data, crate::paint::COLOR).map(|color| color as u32),
        string_tag(&data, crate::light::LIGHT).as_deref(),
        int_tag(&data, crate::painter::REDSTONE),
        string_tag(&data, crate::painter::PASS).as_deref(),
        flag_tag(&data, crate::painter::INVISIBLE),
        flag_tag(&data, crate::painter::AREA),
    )
}

/// The `minecraft:custom_data` compound of `stack`, empty when it has none.
fn custom_data(stack: &ItemStack) -> Compound {
    let Some(patch) = stack.components().map(|components| components.as_nbt()) else {
        return Compound::new();
    };
    match patch.get(&CUSTOM_DATA.into()) {
        Some(Tag::Compound(data)) => data.clone(),
        _ => Compound::new(),
    }
}

/// A flag tag as NBT stores booleans (a byte, as `putBoolean` writes; an int is
/// accepted too), false when absent.
fn flag_tag(compound: &Compound, key: &str) -> bool {
    match compound.get(&key.into()) {
        Some(Tag::Byte(value)) => *value != 0,
        Some(Tag::Int(value)) => *value != 0,
        _ => false,
    }
}

/// A boolean as the byte NBT stores it.
fn flag(value: bool) -> i8 {
    if value { 1 } else { 0 }
}

/// Draws the painter screen (only while it is open) over the game's screen.
///
/// The field is drawn as vertical gradients: at a fixed hue and saturation the
/// value run to black is linear in RGB, so each strip is one `fill_gradient`.
/// The hue slider's six segments are exact for the same reason: between two
/// adjacent wheel primaries exactly one channel moves, linearly.
pub fn draw_painter(host: &dyn ClientHost, event: &mut ScreenRenderPostEvent<'_>, ui: &PainterUi) {
    if host.mod_screen() != Some(crate::painter::SCREEN) {
        return;
    }
    let Some(picker) = ui.picker() else {
        return;
    };
    let settings = picker.settings;
    let hsv = picker.hsv;
    let draw = &mut *event.draw;
    draw.fill(crate::painter::PANEL, 0xE010_1010);
    draw.text(
        crate::painter::TITLE,
        crate::painter::TITLE_AT,
        0xFFFF_FFFF,
        false,
    );
    for index in 0..crate::painter::FIELD_STRIPS {
        let (top, rect) = crate::painter::field_strip(hsv.h, index);
        draw.fill_gradient(rect, 0xFF00_0000 | top, 0xFF00_0000);
    }
    for index in 0..crate::painter::HUE_SEGMENTS {
        let (top, bottom, rect) = crate::painter::hue_segment(index);
        draw.fill_gradient(rect, 0xFF00_0000 | top, 0xFF00_0000 | bottom);
    }
    // The field marker: a white frame at the picked saturation and value.
    let marker_x = crate::painter::FIELD[0] + hsv.s * crate::painter::FIELD[2];
    let marker_y = crate::painter::FIELD[1] + (1.0 - hsv.v) * crate::painter::FIELD[3];
    for frame in [
        [marker_x - 4.0, marker_y - 4.0, 8.0, 1.0],
        [marker_x - 4.0, marker_y + 3.0, 8.0, 1.0],
        [marker_x - 4.0, marker_y - 4.0, 1.0, 8.0],
        [marker_x + 3.0, marker_y - 4.0, 1.0, 8.0],
    ] {
        draw.fill(frame, 0xFFFF_FFFF);
    }
    // The hue marker: a white bar with a black core, as upstream's slider.
    let hue_y = crate::painter::HUE_SLIDER[1] + hsv.h * crate::painter::HUE_SLIDER[3];
    let hue_bar = [
        crate::painter::HUE_SLIDER[0] - 2.0,
        hue_y - 1.0,
        crate::painter::HUE_SLIDER[2] + 4.0,
        3.0,
    ];
    draw.fill(hue_bar, 0xFFFF_FFFF);
    let hue_core = [
        crate::painter::HUE_SLIDER[0] - 1.0,
        hue_y,
        crate::painter::HUE_SLIDER[2] + 2.0,
        1.0,
    ];
    draw.fill(hue_core, 0xFF00_0000);
    draw.fill(crate::painter::PREVIEW, 0xFF00_0000 | settings.color);
    let hex = format!("#{:06X}", settings.color);
    draw.text(&hex, crate::painter::HEX_AT, 0xFFFF_FFFF, false);
    text_in(
        draw,
        crate::painter::LIGHT_BUTTON,
        &format!("Light: {}", settings.light.name()),
    );
    text_in(draw, crate::painter::REDSTONE_DOWN, "-");
    text_in(draw, crate::painter::REDSTONE_UP, "+");
    draw.text(
        &settings.redstone.to_string(),
        crate::painter::REDSTONE_VALUE_AT,
        0xFFFF_FFFF,
        false,
    );
    text_in(
        draw,
        crate::painter::PASS_BUTTON,
        &format!("Pass: {}", settings.pass.name()),
    );
    text_in(
        draw,
        crate::painter::INVISIBLE_BUTTON,
        &format!(
            "Invisible: {}",
            if settings.invisible { "on" } else { "off" }
        ),
    );
    text_in(
        draw,
        crate::painter::WHOLE_BUTTON,
        &format!("Area: {}", if settings.whole { "panel" } else { "one" }),
    );
    text_in(draw, crate::painter::APPLY_BUTTON, "Apply");
    text_in(draw, crate::painter::CANCEL_BUTTON, "Cancel");
}

/// A control's label, three pixels in from its top-left corner.
fn text_in(draw: &mut dyn mod_api::DrawContext, rect: [f32; 4], text: &str) {
    draw.text(text, [rect[0] + 3.0, rect[1] + 6.0], 0xFFFF_FFFF, false);
}

/// Acts on what the screen's last click asked: close it and, on Apply, send the
/// command that stores the settings on the brush.
pub fn finish_painter(host: &mut dyn ClientHost, ui: &PainterUi) {
    match ui.take() {
        Some(Pending::Apply(line)) => {
            host.mod_screen_close(crate::painter::SCREEN);
            let _ = host.send_chat(&line);
        }
        Some(Pending::Cancel) => host.mod_screen_close(crate::painter::SCREEN),
        None => {}
    }
}

/// The painter command's six arguments, when the invocation is its root.
pub fn painter_args(command: &CommandInvocation) -> Option<Vec<String>> {
    let literals: Vec<&str> = command.literals.iter().map(String::as_str).collect();
    if literals != ["glassential", "painter"] {
        return None;
    }
    let mut args = Vec::with_capacity(command.arguments.len());
    for argument in &command.arguments {
        match &argument.value {
            CommandArgumentValue::String(text) => args.push(text.clone()),
            CommandArgumentValue::Integer(value) => args.push(value.to_string()),
            _ => return None,
        }
    }
    Some(args)
}

/// Stores the command's settings on the caller's held brush; true when one was
/// written.
pub fn run_painter_command(
    host: &mut dyn ServerHost,
    source: &CommandSource,
    args: &[String],
) -> bool {
    let Some(settings) = crate::painter::Settings::parse_args(args) else {
        return false;
    };
    let CommandSource::Player { player, .. } = source else {
        return false;
    };
    store_on_held(host, *player, settings)
}

/// Writes `settings` on the brush in `player`'s main hand, else off hand
/// (upstream's `GlassPainterPacket` handler), through the live-stack component
/// edit `/give` uses.
fn store_on_held(
    host: &mut dyn ServerHost,
    player: PlayerRef,
    settings: crate::painter::Settings,
) -> bool {
    let Some(uuid) = player.entity().uuid(host) else {
        return false;
    };
    for hand in Hand::BOTH {
        let place = ItemPlace::PlayerHand { player: uuid, hand };
        let Some(stack) = place.stack(host) else {
            continue;
        };
        if stack.item().id(host) != PAINTER {
            continue;
        }
        let edited = host.transaction(|host, tx| -> Result<bool, ()> {
            Ok(place.edit(host, tx, |stack| write_settings(stack, settings)))
        });
        if edited == Ok(true) {
            return true;
        }
    }
    false
}

/// Writes the six settings into the stack's `minecraft:custom_data`, keeping
/// every other key the brush carries.
fn write_settings(stack: &mut ItemStack, settings: crate::painter::Settings) {
    let mut data = custom_data(stack);
    let color = Tag::Int(settings.color as i32);
    let light = Tag::String(settings.light.name().into());
    let redstone = Tag::Int(i32::from(settings.redstone));
    let pass = Tag::String(settings.pass.name().into());
    let invisible = Tag::Byte(flag(settings.invisible));
    let whole = Tag::Byte(flag(settings.whole));
    data.insert(crate::paint::COLOR.into(), color);
    data.insert(crate::light::LIGHT.into(), light);
    data.insert(crate::painter::REDSTONE.into(), redstone);
    data.insert(crate::painter::PASS.into(), pass);
    data.insert(crate::painter::INVISIBLE.into(), invisible);
    data.insert(crate::painter::AREA.into(), whole);
    let mut patch = Compound::new();
    patch.insert(CUSTOM_DATA.into(), Tag::Compound(data));
    let _ = stack.apply_components(&patch);
}

/// Gravity glass: an entity inside it falls no faster than upstream's cap, has
/// its fall distance cut, and a living one gets slow falling.
///
/// Upstream's `GravityGlassBlock.entityInside` (`:52-67`) runs on the server and
/// writes the entity directly. The clamp is the `entity_inside` event's typed
/// `SetMovement` write (the honey slide's own write), which applies to the swept
/// entity inside its own tick. The fall cut is not expressible as an inside
/// write (the closed vocabulary has a reset only), so [`Gravity`] reads the
/// swept `fall_distance`, queues its fifth in [`FallCuts`], resets the live
/// field, and the tick post restores the exact fifth with
/// `EntityRef::set_fall_distance` (mobs, players, guests) or a data merge
/// command on the saved field (every other target). The slow falling and the
/// player's *synced* velocity clamp
/// also run at the tick post, where the host API reaches them (the inside write
/// moves only the server's copy of a player's motion, and a mob's inside
/// `AddEffect` appends a duplicate instance per tick instead of vanilla's
/// merging `addEffect`). See [`gravity_tick`].
pub struct Gravity {
    cuts: Arc<FallCuts>,
}

#[mod_api::horizon_part]
impl BlockPart for Gravity {
    fn entity_inside(&self, level: &mut dyn LevelRandomHost, event: &mut EntityInsideEvent<'_>) {
        // Upstream returns on the client: the server owns the fall.
        if level.is_client_side() {
            return;
        }
        let Some(swept) = level.swept_entity() else {
            return;
        };
        // The anchor effect is an ordering slot only: a write runs even when
        // its effect is not applied in that step.
        if let Some(velocity) = gravity::clamped_velocity(swept.velocity) {
            event.run_after(InsideEffect::Freeze, EntityWrite::SetMovement(velocity));
        }
        // 26.4 moves a player's fall accumulation into `applyEffectsFromBlocks`
        // after the inside sweep, and slow falling (which gravity glass itself
        // grants every tick) resets the distance before travel: the swept
        // player distance is therefore 0 or a tick stale, not what upstream's
        // `entityInside` multiplies. The player cut is applied at
        // `player_tick_post` from the live distance instead (see
        // `cut_player_fall_distance`); every other entity still takes the
        // sweep's reset + tick-post restore.
        if event.kind != "minecraft:player"
            && let Some(cut) = gravity::fall_distance_cut(swept.fall_distance)
        {
            // The closed inside vocabulary has the reset only; the exact fifth
            // is restored at the tick post (see `apply_fall_cut`), so the reset
            // here stands for every entity the host's setter refuses.
            event.run_after(InsideEffect::Freeze, EntityWrite::ResetFallDistance);
            self.cuts.put(event.entity as u32, cut);
        }
    }
}

/// Whether `entity` stands in a gravity-glass block, read at its own position.
fn in_gravity(host: &dyn Host, level: LevelRef, entity: EntityRef) -> bool {
    let Some(gravity) = host.block_key("glassential:gravity_glass") else {
        return false;
    };
    let Some(pos) = entity.block_position(host) else {
        return false;
    };
    level.block(host, pos) == Some(gravity)
}

/// Gravity glass's answers at the entity's tick post: the exact fall cut, and
/// slow falling for a living entity through vanilla's own merging `addEffect`
/// (upstream's `living.addEffect(slow_falling, 6 ticks)`), with upstream's flags
/// (ambient, no particles, no icon).
pub fn gravity_tick(
    host: &mut dyn ServerHost,
    level: LevelRef,
    entity: EntityRef,
    cuts: &FallCuts,
) {
    // The cut comes from the sweep's own record, so it applies even when the
    // entity left the block during that tick, as upstream's `entityInside` did.
    apply_fall_cut(host, entity, cuts);
    if !in_gravity(&*host, level, entity) {
        return;
    }
    let living = host.living(entity);
    if !gravity::gets_slow_falling(living.is_some()) {
        return;
    }
    let Some(living) = living else {
        return;
    };
    let Some(effect) = host.effect_key(gravity::SLOW_FALLING) else {
        return;
    };
    let instance = ActiveEffect::new(effect, gravity::SLOW_FALLING_TICKS, 0, true, false, false);
    let _ = living.add_effect(host, &instance);
}

/// Upstream's `fallDistance *= 0.2`, from the sweep's read to the host's setter.
///
/// The sweep queued the fifth of the distance it saw and reset the live field
/// (the inside vocabulary's only fall write). The host's `set_fall_distance`
/// here restores the exact fifth for the targets it writes - mobs, players and
/// guests (`native_entity_motion.rs`, `Target::Mob | Player | Guest`). Every
/// other entity (an item, an orb, a projectile, a stand) gets the same cut
/// through its saved `fall_distance` field with a data merge command, run as
/// the entity itself - the field its own save/load reads, so the effect is
/// identical.
///
/// A landing in the same tick already reset the distance (and rolled the
/// damage), so a queued cut on a grounded entity is dropped, never written back.
fn apply_fall_cut(host: &mut dyn ServerHost, entity: EntityRef, cuts: &FallCuts) {
    let cut = cuts.take(entity.id());
    if entity.on_ground(&*host) == Some(true) {
        return;
    }
    let Some(cut) = cut else {
        return;
    };
    if entity.set_fall_distance(host, cut) {
        return;
    }
    let line = gravity::fall_restore_command(cut);
    let _ = entity.run_command(host, &line, PermissionLevel::Gamemasters);
}

/// Upstream's `fallDistance *= 0.2` for a player inside gravity glass, read at
/// the player's tick post.
///
/// The sweep no longer cuts the player (see [`Gravity`]): in 26.4 the fall
/// accumulation runs after the inside sweep, so the live distance here is the
/// one this tick's fall added, and slow falling's own reset has already been
/// applied before it. Cutting it here keeps the exact fifth the swept path
/// gives every other entity, through the same host setter (or the saved-field
/// fallback for a target the setter refuses).
fn cut_player_fall_distance(host: &mut dyn ServerHost, level: LevelRef, entity: EntityRef) {
    if !in_gravity(&*host, level, entity) {
        return;
    }
    if entity.on_ground(&*host) == Some(true) {
        return;
    }
    let Some(cut) = entity
        .fall_distance(&*host)
        .and_then(gravity::fall_distance_cut)
    else {
        return;
    };
    if entity.set_fall_distance(host, cut) {
        return;
    }
    let line = gravity::fall_restore_command(cut);
    let _ = entity.run_command(host, &line, PermissionLevel::Gamemasters);
}

/// Gravity glass's *synced* velocity clamp for a player: the inside write moves
/// only the server's copy, and a client owns a player's motion; `player_set_velocity`
/// sets it and tells the client (the helper the pin gained for exactly this).
pub fn gravity_player_velocity(host: &mut dyn ServerHost, level: LevelRef, player: PlayerRef) {
    let entity = player.entity();
    if !in_gravity(&*host, level, entity) {
        return;
    }
    if let Some(velocity) = entity.velocity(&*host).and_then(gravity::clamped_velocity) {
        let _ = player.set_velocity(host, velocity);
    }
}

/// Attach the Parts to the blocks the server half answers for.
pub fn declare(
    r: &mut dyn Registrar,
    dirty: &Arc<Dirty>,
    cuts: &Arc<FallCuts>,
    models: &Arc<ShapeModels>,
    painter: &Arc<PainterUi>,
    refs: &Arc<ColorableRefs>,
) {
    for id in crate::tooltip::ITEMS {
        let item = r.item_key(id);
        r.item_part(item, Tips);
    }
    // The brush's screen: one item Part opens it and hands it the held stack.
    let brush = r.item_key(PAINTER);
    r.item_part(
        brush,
        Painter {
            ui: Arc::clone(painter),
        },
    );
    let water = r.block_key("minecraft:water");
    let bubble = r.block_key("minecraft:bubble_column");
    for id in REDSTONE {
        // The key is named first: `block_part` also borrows the registrar mutably.
        let block = r.block_key(id);
        r.block_part(block, Redstone);
    }
    let smart = r.block_key(SMART);
    r.block_part(
        smart,
        Smart {
            dirty: Arc::clone(dirty),
        },
    );
    for id in CLEAR_FLUID {
        let block = r.block_key(id);
        r.block_part(block, Connected { block });
        r.block_part(block, FluidMask);
    }
    for id in lamp::LAVA_LAMPS {
        let block = r.block_key(id);
        r.block_part(
            block,
            Lamp {
                block,
                water,
                bubble,
            },
        );
    }
    // Gravity glass: the one block whose upstream class answers `entityInside`.
    let gravity_glass = r.block_key("glassential:gravity_glass");
    r.block_part(
        gravity_glass,
        Gravity {
            cuts: Arc::clone(cuts),
        },
    );
    // One block entity type for both one-way glasses: the mimic is the same
    // compound whatever glass wears it. Attaching the Part as the entity's part
    // also attaches its `BlockPart` half (placement and clicks), so the two are
    // not registered twice.
    let one_way = r
        .block_entity_type("one_way_glass")
        .blocks(&["one_way_glass", "tinted_one_way_glass"])
        .build();
    r.block_entity_part(&one_way, OneWay)
        .expect("the one-way block entity type is declared just above");
    // The colour-able family: one block entity type over all twelve blocks
    // (`GlassentialBlockEntities.java:34-50`). Attaching the Part as the
    // entity's part also attaches its `BlockPart` half (the brush click), so
    // the two are not registered twice.
    let colorable = r
        .block_entity_type("colorable_glass")
        .blocks(&crate::paint::COLORABLE)
        .build();
    r.block_entity_part(
        &colorable,
        Colorable {
            models: Arc::clone(models),
            refs: Arc::clone(refs),
        },
    )
    .expect("the colour-able block entity type is declared just above");
}

// ---------------------------------------------------------------------------
// The panel rule
// ---------------------------------------------------------------------------

/// A smart pane was placed, replaced or removed: its panel gained or lost a cell, so mark the
/// cell and its neighbours. A state-only change (the glue's own `powered` write, or a mod
/// re-setting another smart-glass property) cannot change membership and is ignored — that is
/// what used to make each panel write dirty the panel again. The power side is the Part's
/// `neighbor_changed`, so everything else is ignored too.
pub fn on_block_changed(dirty: &Dirty, level: &dyn LevelHost, event: &mut BlockChangedEvent) {
    if event.old == event.new {
        return;
    }
    if !panel::membership_changed(is_smart(level, event.old), is_smart(level, event.new)) {
        return;
    }
    dirty.mark(
        event.dimension.key(),
        [event.pos.x, event.pos.y, event.pos.z],
    );
}

fn is_smart(level: &dyn LevelHost, state: BlockState) -> bool {
    level.state_block(state) == Some(SMART)
}

/// Rebuild every marked smart-glass panel of `level`, after its tick pass.
pub fn on_level_tick_post(dirty: &Dirty, host: &mut dyn ServerHost, level: LevelRef) {
    // The write belongs to the level the server ticks now: outside that window the cells stay
    // marked and the next pass retries rather than writing into another level.
    if !level.in_place(&*host) {
        return;
    }
    let Some(dimension_id) = level.dimension().id(&*host) else {
        return;
    };
    let Some(smart) = host.block_key(SMART) else {
        return;
    };
    let Some(dimension) = LevelKey::parse(&dimension_id).ok() else {
        return;
    };
    let mut starts = dirty.take(dimension);
    if starts.is_empty() {
        return;
    }
    // Only a smart-glass cell can start a panel. A `fill` marks every cell it touches, so the
    // others are dropped here instead of spending the per-tick budget on lookups that can never
    // rebuild; the rest beyond the budget stay marked for the next tick.
    starts.sort_unstable();
    starts.dedup();
    starts.retain(|pos| level.block(&*host, *pos) == Some(smart));
    if starts.len() > panel::PANELS_PER_TICK {
        for pos in &starts[panel::PANELS_PER_TICK..] {
            mark_in(&mut dirty.cells(), dimension, *pos);
        }
        starts.truncate(panel::PANELS_PER_TICK);
    }
    // One budget for the whole level tick. It is spent on writes only: a cell that already has
    // the wanted value costs nothing, so a large panel always makes progress and is finished by
    // the following ticks, each writing the same value.
    let mut budget = panel::CELLS_PER_TICK;
    let mut rebuilt: HashSet<[i32; 3]> = HashSet::new();
    for start in starts {
        if !rebuilt.insert(start) {
            continue;
        }
        // A start was filtered to a smart pane above, so its panel always holds it. A component
        // beyond the scan bound is left alone: a partial, start-dependent subset must never be
        // written (that is the defect this rule fixes).
        let Some(component) = component(&*host, level, smart, start) else {
            continue;
        };
        let cells = panel::canonical(&component);
        let mut signals = Vec::with_capacity(cells.len());
        for pos in &cells {
            signals.push(level.best_neighbor_signal(&*host, *pos).unwrap_or(0));
        }
        let want = if panel::panel_powered(&signals) {
            "true"
        } else {
            "false"
        };
        for batch in panel::batches(cells.len(), panel::MAX_PANEL) {
            for pos in &cells[batch] {
                rebuilt.insert(*pos);
                if budget == 0 {
                    // Out of this tick's writes: keep the cell marked so a later tick finishes
                    // the same panel with the same value.
                    mark_in(&mut dirty.cells(), dimension, *pos);
                    continue;
                }
                if level.block_property(&*host, *pos, POWERED).as_deref() == Some(want) {
                    continue;
                }
                if host.set_block_property(*pos, POWERED, want) {
                    budget -= 1;
                }
            }
        }
    }
}

/// The connected smart-glass panel containing `start`, at most [`panel::MAX_SCAN`] cells.
///
/// `None` means the component is larger than the scan bound: the caller leaves it untouched
/// rather than writing a subset picked by the walk order.
fn component(
    host: &dyn Host,
    level: LevelRef,
    smart: BlockKey,
    start: [i32; 3],
) -> Option<Vec<[i32; 3]>> {
    let mut seen = HashSet::from([start]);
    let mut stack = vec![start];
    while let Some(pos) = stack.pop() {
        for [dx, dy, dz] in NEIGHBOURS {
            let next = [pos[0] + dx, pos[1] + dy, pos[2] + dz];
            if seen.contains(&next) {
                continue;
            }
            if level.block(host, next) != Some(smart) {
                continue;
            }
            seen.insert(next);
            if !panel::within_scan(seen.len()) {
                return None;
            }
            stack.push(next);
        }
    }
    Some(seen.into_iter().collect())
}
