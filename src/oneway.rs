//! The one-way glass rules, pure: the opaque face's placement default, the
//! disguise rules, and which faces draw as mimic.
//!
//! Upstream (`OneWayGlassBlock.java`): `opaque_face` defaults NORTH; a fresh
//! placement sets it opposite the nearest looking direction; right-clicking
//! a face with a block item re-aims it there and stores that block as the
//! mimic (another one-way glass is refused — it would recurse); an empty
//! hand re-aims without changing the mimic. The baked model draws the mimic
//! block's quads on the opaque face and glass quads elsewhere.

/// The six faces in `Direction::ALL` order (down, up, north, south, west, east).
pub const FACES: [&str; 6] = ["down", "up", "north", "south", "west", "east"];

/// The plain one-way glass id.
pub const ONE_WAY_PLAIN: &str = "glassential:one_way_glass";

/// The tinted one-way glass id.
pub const ONE_WAY_TINTED: &str = "glassential:tinted_one_way_glass";

/// One-way block ids (disguising as either is refused).
pub const ONE_WAY: [&str; 2] = [ONE_WAY_PLAIN, ONE_WAY_TINTED];

/// The face opposite each entry of [`FACES`], by index (down↔up, north↔south, west↔east).
const OPPOSITE: [usize; 6] = [1, 0, 3, 2, 5, 4];

/// What the clicking hand holds, as the re-aim rule sees it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Hand {
    /// Nothing held: upstream's `useWithoutItem` moment.
    Empty,
    /// An item held: the pin can also reach `useWithoutItem` here, after a
    /// block phase that answered `PASS`.
    Holding,
}

/// Whether a click on the block re-aims its opaque face: only the empty hand
/// does. Upstream's `useWithoutItem` is the empty-hand method; the pin maps a
/// mod's `Fail` to vanilla's `PASS` and follows it with `useWithoutItem` even
/// with an item held, so the port refuses that case itself.
pub fn reaims(hand: Hand) -> bool {
    hand == Hand::Empty
}

/// The index of `face` in [`FACES`].
fn index_of(face: &str) -> Option<usize> {
    FACES.iter().position(|known| *known == face)
}

/// The face name a unit normal names (`BlockHit.face`: `[0, 1, 0]` is up).
pub fn face_name(normal: [i32; 3]) -> Option<&'static str> {
    let mut axis = None;
    for (i, component) in normal.iter().enumerate() {
        if *component != 0 {
            // Two non-zero components are a diagonal hit, which no face names.
            if axis.is_some() {
                return None;
            }
            axis = Some((i, *component > 0));
        }
    }
    let (axis, positive) = axis?;
    Some(match (axis, positive) {
        (0, true) => "east",
        (0, false) => "west",
        (1, true) => "up",
        (1, false) => "down",
        (2, true) => "south",
        _ => "north",
    })
}

/// The opaque face a fresh placement takes: opposite the nearest looking
/// direction for the given yaw/pitch (degrees, Minecraft convention).
pub fn placement_opaque(yaw: f32, pitch: f32) -> &'static str {
    let nearest = nearest_looking(yaw, pitch);
    FACES[OPPOSITE[index_of(nearest).expect("the nearest direction is one of the six")]]
}

/// `Direction.orderedByNearest(entity)`'s first entry: the direction the look
/// vector is most aligned with (`horizon-world/src/level/place.rs:105` at the pin,
/// the same ordering vanilla uses, ties included).
fn nearest_looking(yaw: f32, pitch: f32) -> &'static str {
    let pitch = pitch.to_radians();
    let yaw = -yaw.to_radians();
    let (pitch_sin, pitch_cos) = (pitch.sin(), pitch.cos());
    let (yaw_sin, yaw_cos) = (yaw.sin(), yaw.cos());
    let x_pos = yaw_sin > 0.0;
    let y_pos = pitch_sin < 0.0;
    let z_pos = yaw_cos > 0.0;
    let x_yaw = if x_pos { yaw_sin } else { -yaw_sin };
    let y_mag = if y_pos { -pitch_sin } else { pitch_sin };
    let z_yaw = if z_pos { yaw_cos } else { -yaw_cos };
    let x_mag = x_yaw * pitch_cos;
    let z_mag = z_yaw * pitch_cos;
    let ax = if x_pos { "east" } else { "west" };
    let ay = if y_pos { "up" } else { "down" };
    let az = if z_pos { "south" } else { "north" };
    if x_yaw > z_yaw {
        if y_mag > x_mag { ay } else { ax }
    } else if y_mag > z_mag {
        ay
    } else {
        az
    }
}

/// Whether `state` (`id` or `id[properties]`) may be stored as a mimic.
pub fn mimic_allowed(state: &str) -> bool {
    // Upstream refuses another one-way glass: its baked model is the same
    // model, so a mimic of it would recurse forever (`OneWayGlassBlock.java:77`).
    let block = state.split('[').next().unwrap_or(state);
    !ONE_WAY.contains(&block)
}

/// The vanilla glass block whose sprite the five non-opaque faces draw: the
/// tinted variant wears tinted glass', the plain one plain glass' (upstream's
/// baked model draws each block's own glass texture on every non-mimic side).
pub fn glass_sprite_block(id: &str) -> &'static str {
    if id == ONE_WAY_TINTED {
        "minecraft:tinted_glass"
    } else {
        "minecraft:glass"
    }
}

/// Which of the six faces draw as mimic for `opaque_face` (exactly that one;
/// unknown names draw none).
pub fn mimic_faces(opaque_face: &str) -> [bool; 6] {
    let mut faces = [false; 6];
    if let Some(i) = index_of(opaque_face) {
        faces[i] = true;
    }
    faces
}

/// The axis and sign each entry of [`FACES`] points along (down, up, north, south, west, east).
const AXES: [(usize, bool); 6] = [
    (1, false),
    (1, true),
    (2, false),
    (2, true),
    (0, false),
    (0, true),
];

/// Whether a camera at `camera` lies in front of `face` of the cube at `pos`: the half-space
/// that face's normal points into.
///
/// The block entity draw is double-sided, so a face is drawn from behind too; the mimic face
/// must not be, or it would hide what lies beyond the glass. Upstream's baked model gets this
/// from ordinary backface culling.
pub fn camera_in_front(pos: [i32; 3], face: &str, camera: [f64; 3]) -> bool {
    let Some(i) = index_of(face) else {
        return false;
    };
    let (axis, positive) = AXES[i];
    let low = f64::from(pos[axis]);
    if positive {
        camera[axis] > low + 1.0
    } else {
        camera[axis] < low
    }
}

/// The `opaque_face` value in a state string (`glassential:one_way_glass[opaque_face=east]`),
/// as the renderer reads it from the client's state.
pub fn opaque_face_of(state: &str) -> Option<&'static str> {
    let start = state.find("opaque_face=")? + "opaque_face=".len();
    let value = &state[start..];
    let end = value.find([',', ']']).unwrap_or(value.len());
    FACES.iter().find(|face| **face == &value[..end]).copied()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn face_names_match_the_hit_normals() {
        assert_eq!(face_name([0, 1, 0]), Some("up"));
        assert_eq!(face_name([0, -1, 0]), Some("down"));
        assert_eq!(face_name([0, 0, -1]), Some("north"));
        assert_eq!(face_name([0, 0, 1]), Some("south"));
        assert_eq!(face_name([-1, 0, 0]), Some("west"));
        assert_eq!(face_name([1, 0, 0]), Some("east"));
        assert_eq!(face_name([0, 0, 0]), None);
        assert_eq!(face_name([1, 1, 0]), None);
    }

    #[test]
    fn placement_faces_opposite_the_nearest_looking_direction() {
        // Yaw 0 looks south (+z), 90 west (-x), 180 north, 270 east.
        assert_eq!(placement_opaque(0.0, 0.0), "north");
        assert_eq!(placement_opaque(180.0, 0.0), "south");
        assert_eq!(placement_opaque(90.0, 0.0), "east");
        assert_eq!(placement_opaque(270.0, 0.0), "west");
        // Looking mostly up/down dominates the yaw.
        assert_eq!(placement_opaque(0.0, -80.0), "down");
        assert_eq!(placement_opaque(0.0, 80.0), "up");
    }

    #[test]
    fn a_one_way_glass_is_never_its_own_mimic() {
        assert!(!mimic_allowed("glassential:one_way_glass"));
        assert!(!mimic_allowed("glassential:tinted_one_way_glass"));
        // A stored state string names the block before its properties.
        assert!(!mimic_allowed(
            "glassential:one_way_glass[opaque_face=east]"
        ));
        assert!(mimic_allowed("minecraft:stone"));
        assert!(mimic_allowed("glassential:glass_light"));
    }

    #[test]
    fn exactly_the_opaque_face_draws_as_mimic() {
        assert_eq!(
            mimic_faces("east"),
            [false, false, false, false, false, true],
            "down up north south west east"
        );
        assert_eq!(
            mimic_faces("down"),
            [true, false, false, false, false, false]
        );
        assert_eq!(
            mimic_faces("north"),
            [false, false, true, false, false, false]
        );
        assert_eq!(mimic_faces("sideways"), [false; 6]);
    }

    #[test]
    fn only_the_empty_hand_re_aims() {
        assert!(reaims(Hand::Empty));
        assert!(!reaims(Hand::Holding));
    }

    #[test]
    fn the_tinted_variant_wears_the_tinted_glass_sprite() {
        assert_eq!(glass_sprite_block(ONE_WAY_TINTED), "minecraft:tinted_glass");
        assert_eq!(glass_sprite_block(ONE_WAY_PLAIN), "minecraft:glass");
    }

    #[test]
    fn faces_cover_the_six_directions_once() {
        let mut seen = std::collections::HashSet::new();
        for face in FACES {
            assert!(seen.insert(face), "{face} twice");
        }
        assert_eq!(seen.len(), 6);
    }

    #[test]
    fn the_opaque_face_reads_back_from_a_state_string() {
        assert_eq!(
            opaque_face_of("glassential:one_way_glass[opaque_face=east]"),
            Some("east")
        );
        assert_eq!(
            opaque_face_of("glassential:tinted_one_way_glass[opaque_face=down]"),
            Some("down")
        );
        // A property after it does not run into the value.
        assert_eq!(
            opaque_face_of("glassential:one_way_glass[opaque_face=west,waterlogged=false]"),
            Some("west")
        );
        assert_eq!(opaque_face_of("minecraft:stone"), None);
        assert_eq!(
            opaque_face_of("glassential:one_way_glass[opaque_face=sideways]"),
            None
        );
    }

    #[test]
    fn a_face_is_in_front_only_from_its_own_side() {
        let pos = [66, 80, 16];
        // East of the block, looking west: only the east face is in front.
        assert!(camera_in_front(pos, "east", [68.5, 80.5, 16.5]));
        assert!(!camera_in_front(pos, "west", [68.5, 80.5, 16.5]));
        // West of it: the other way round.
        assert!(camera_in_front(pos, "west", [64.5, 80.5, 16.5]));
        assert!(!camera_in_front(pos, "east", [64.5, 80.5, 16.5]));
        // Above and below.
        assert!(camera_in_front(pos, "up", [66.5, 83.0, 16.5]));
        assert!(!camera_in_front(pos, "down", [66.5, 83.0, 16.5]));
        assert!(camera_in_front(pos, "down", [66.5, 78.0, 16.5]));
        // North/south are the z axis.
        assert!(camera_in_front(pos, "north", [66.5, 80.5, 14.0]));
        assert!(!camera_in_front(pos, "south", [66.5, 80.5, 14.0]));
        assert!(camera_in_front(pos, "south", [66.5, 80.5, 18.0]));
        // A camera level with the plane is not in front of it.
        assert!(!camera_in_front(pos, "east", [67.0, 80.5, 16.5]));
        assert!(!camera_in_front(pos, "sideways", [68.5, 80.5, 16.5]));
    }
}
