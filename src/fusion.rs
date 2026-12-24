//! Fusion connected textures: the carried sheets, their layouts and the seam rule.
//!
//! Every carried glass block model is a Fusion `connecting` model
//! (`"loader": "fusion:model"`) over a texture with a Fusion `.png.mcmeta`, and each
//! sheet is a grid of 16-pixel tiles. Horizon renders them
//! (`horizon-client-render/src/fusion.rs`); this module is the port's statement of what
//! the carried files must keep, so a regenerated sheet that lost its metadata fails the
//! build's tests instead of silently drawing one plain face, and of the tile rule the
//! e2e's seam assertion samples.
//!
//! The simple template marks, tile by tile, the sides that join: a face draws the tile
//! of the sides its same-block neighbours join, and the frame sits on the sides that do
//! not join.

/// A face's four sides, clockwise from the top.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    Up,
    Right,
    Down,
    Left,
}

impl Side {
    /// Every side, clockwise from the top.
    pub const ALL: [Self; 4] = [Self::Up, Self::Right, Self::Down, Self::Left];

    /// The side's bit in a [`mask`].
    pub const fn bit(self) -> u8 {
        1 << self as u8
    }
}

/// A face's four corners, clockwise from the top right.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Corner {
    UpRight,
    DownRight,
    DownLeft,
    UpLeft,
}

impl Corner {
    /// Every corner, clockwise from the top right.
    pub const ALL: [Self; 4] = [Self::UpRight, Self::DownRight, Self::DownLeft, Self::UpLeft];

    /// The corner's bit in a full face's neighbour mask: above the four side bits.
    pub const fn bit(self) -> u8 {
        0x10 << self as u8
    }

    /// The two sides beside it.
    pub const fn sides(self) -> [Side; 2] {
        match self {
            Self::UpRight => [Side::Up, Side::Right],
            Self::DownRight => [Side::Down, Side::Right],
            Self::DownLeft => [Side::Down, Side::Left],
            Self::UpLeft => [Side::Up, Side::Left],
        }
    }
}

/// Every side joined.
pub const FULL: u8 = 0b1111;

/// The renderer's own names for the full template's table, as bits.
const U: u8 = Side::Up.bit();
const R: u8 = Side::Right.bit();
const D: u8 = Side::Down.bit();
const L: u8 = Side::Left.bit();
const UR: u8 = Corner::UpRight.bit();
const DR: u8 = Corner::DownRight.bit();
const DL: u8 = Corner::DownLeft.bit();
const UL: u8 = Corner::UpLeft.bit();

/// The mask a full-layout face reduces to: a corner counts only beside both its
/// sides (the renderer's `reduce`; a lone corner is never drawn).
pub fn reduce(mask: u8) -> u8 {
    let mut reduced = mask & FULL;
    for corner in Corner::ALL {
        let [a, b] = corner.sides();
        if mask & corner.bit() != 0 && mask & a.bit() != 0 && mask & b.bit() != 0 {
            reduced |= corner.bit();
        }
    }
    reduced
}

/// The simple template's 16 tiles as the sides each joins, tile-indexed as the sheet is
/// (row by row from the top left). The renderer reads the same table
/// (`horizon-optifine`'s `fusion::layout::SIMPLE`); it is restated here because the
/// carried sheets' meaning is what this port's tests and e2e assert.
const SIMPLE: [u8; 16] = [
    0,
    FULL,
    Side::Down.bit(),
    Side::Left.bit(),
    Side::Left.bit() | Side::Right.bit(),
    Side::Up.bit() | Side::Down.bit(),
    Side::Right.bit(),
    Side::Up.bit(),
    Side::Up.bit() | Side::Right.bit() | Side::Down.bit(),
    Side::Right.bit() | Side::Down.bit() | Side::Left.bit(),
    Side::Right.bit() | Side::Down.bit(),
    Side::Down.bit() | Side::Left.bit(),
    Side::Up.bit() | Side::Right.bit() | Side::Left.bit(),
    Side::Up.bit() | Side::Down.bit() | Side::Left.bit(),
    Side::Up.bit() | Side::Right.bit(),
    Side::Up.bit() | Side::Left.bit(),
];

/// A Fusion layout: how a sheet's tiles are laid out and numbered.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Layout {
    /// 5 tiles, a quarter of the face from each.
    Pieced,
    /// 16 tiles: the four sides.
    Simple,
    /// 47 tiles: the sides and the corners.
    Full,
    /// 4 tiles in a column.
    Vertical,
    /// 4 tiles in a row.
    Horizontal,
    /// 5 tiles, a whole one per face.
    Compact,
    /// Edge pieces drawn over the face.
    Overlay,
}

impl Layout {
    /// The layout a `.mcmeta` name means; `None` for an unknown one.
    pub fn parse(name: &str) -> Option<Self> {
        Some(match name {
            "pieced" => Self::Pieced,
            "simple" => Self::Simple,
            "full" => Self::Full,
            "vertical" => Self::Vertical,
            "horizontal" => Self::Horizontal,
            "compact" => Self::Compact,
            "overlay" => Self::Overlay,
            _ => return None,
        })
    }

    /// The sheet's tile grid (columns, rows); each tile is 16 pixels.
    pub fn grid(self) -> (u32, u32) {
        match self {
            Self::Pieced | Self::Compact => (5, 1),
            Self::Simple => (4, 4),
            Self::Full => (8, 6),
            Self::Vertical => (1, 4),
            Self::Horizontal => (4, 1),
            Self::Overlay => (6, 3),
        }
    }
}

/// The mask of the sides `joined` selects.
pub fn mask(joined: impl Fn(Side) -> bool) -> u8 {
    Side::ALL
        .into_iter()
        .filter(|side| joined(*side))
        .fold(0, |mask, side| mask | side.bit())
}

/// The sheet tile a face with `mask` joined sides draws: the simple template's tile for
/// it, the alone tile (0) for a mask it does not name (the renderer's inverse table
/// defaults to it too).
pub fn tile(mask: u8) -> u8 {
    SIMPLE
        .iter()
        .position(|&joined| joined == mask & FULL)
        .map_or(0, |tile| tile as u8)
}

/// The sides of `tile` that draw the frame: the sides it does not join. `tile` is one
/// [`tile`] answered.
pub fn frame_sides(tile: u8) -> u8 {
    FULL & !SIMPLE[usize::from(tile)]
}

/// The pieced layout's tile per quarter of the face, in the renderer's order: top left,
/// top right, bottom left, bottom right. A quarter joins the side above or below it and
/// the side beside it; it draws the inside-corner tile (1) only when the corner between
/// them joins too, else the no-corner tile (4), and a quarter joining one side draws that
/// side's piece (2 vertical, 3 horizontal) while an alone quarter draws tile 0.
pub fn quarters(mask: u8) -> [u8; 4] {
    let quarter = |vertical: Side, horizontal: Side, corner: Corner| match (
        mask & vertical.bit() != 0,
        mask & horizontal.bit() != 0,
    ) {
        (false, false) => 0,
        (true, false) => 2,
        (false, true) => 3,
        (true, true) if mask & corner.bit() != 0 => 1,
        (true, true) => 4,
    };
    [
        quarter(Side::Up, Side::Left, Corner::UpLeft),
        quarter(Side::Up, Side::Right, Corner::UpRight),
        quarter(Side::Down, Side::Left, Corner::DownLeft),
        quarter(Side::Down, Side::Right, Corner::DownRight),
    ]
}

/// The full template's 48 tiles as the neighbours each joins, tile-indexed row by row from
/// the top left of its 8x6 sheet. The renderer reads the same table
/// (`horizon-optifine`'s `fusion::layout::FULL`); it is restated here because the carried
/// sheets' meaning is what this port's tests and e2e assert. One cell is never drawn: a
/// lone corner, which [`reduce`] never leaves.
const FULL_TILES: [u8; 48] = [
    0,
    R,
    R | L,
    L,
    R | D,
    D | L,
    U | R | D,
    R | D | L,
    D,
    R | DR | D,
    R | DR | D | DL | L,
    D | DL | L,
    U | R,
    U | L,
    U | R | L,
    U | D | L,
    U | D,
    U | UR | R | DR | D,
    FULL | UR | DR | DL | UL,
    U | D | DL | L | UL,
    U | UR | R | D,
    R | DR | D | L,
    U | R | DR | D,
    R | D | DL | L,
    U,
    U | UR | R,
    U | UR | R | L | UL,
    U | L | UL,
    U | R | L | UL,
    U | D | DL | L,
    U | UR | R | L,
    U | D | L | UL,
    FULL | UR | DL,
    FULL,
    FULL | UR | DR,
    FULL | DR | DL,
    FULL | DR,
    FULL | DL,
    FULL | UL | UR | DL,
    FULL | UL | UR | DR,
    FULL | UL | DR,
    EMPTY,
    FULL | UL | UR,
    FULL | UL | DL,
    FULL | UR,
    FULL | UL,
    FULL | UL | DL | DR,
    FULL | UR | DL | DR,
];

/// The full template's one cell that is never drawn: a lone corner, which [`reduce`]
/// never leaves.
const EMPTY: u8 = UR;

/// The full template's sheet tile for a face: the tile of the neighbours it joins after
/// [`reduce`] (a corner counts only beside both its sides). A mask the template does not
/// name draws the alone tile (0), as the renderer's inverse table defaults to it too.
pub fn full(mask: u8) -> u8 {
    let reduced = reduce(mask);
    FULL_TILES
        .iter()
        .position(|&joined| joined == reduced && joined != EMPTY)
        .map_or(0, |tile| tile as u8)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A face with nothing beside it draws the alone tile, framed on every side.
    #[test]
    fn a_lone_face_draws_the_frame_tile() {
        assert_eq!(tile(0), 0);
        assert_eq!(frame_sides(0), FULL);
    }

    /// A face joined on every side draws the interior tile: no frame at all.
    #[test]
    fn a_fully_joined_face_draws_no_frame() {
        assert_eq!(tile(FULL), 1);
        assert_eq!(frame_sides(1), 0);
    }

    /// A run frames only its open ends: a horizontal run up and down, a vertical run
    /// left and right.
    #[test]
    fn a_run_frames_only_its_open_ends() {
        let horizontal = mask(|side| matches!(side, Side::Left | Side::Right));
        assert_eq!(horizontal, Side::Left.bit() | Side::Right.bit());
        assert_eq!(tile(horizontal), 4);
        assert_eq!(
            frame_sides(tile(horizontal)),
            Side::Up.bit() | Side::Down.bit()
        );
        let vertical = mask(|side| matches!(side, Side::Up | Side::Down));
        assert_eq!(tile(vertical), 5);
        assert_eq!(
            frame_sides(tile(vertical)),
            Side::Left.bit() | Side::Right.bit()
        );
    }

    /// Every set of sides has its own tile, and the frame is exactly the sides that do
    /// not join: the template table and the frame rule agree for all 16 masks.
    #[test]
    fn every_mask_has_one_tile_and_frames_exactly_its_open_sides() {
        let mut seen = [false; 16];
        for mask in 0..=FULL {
            let tile = tile(mask);
            assert!(!seen[usize::from(tile)], "mask {mask} reuses tile {tile}");
            seen[usize::from(tile)] = true;
            assert_eq!(
                frame_sides(tile) & mask,
                0,
                "mask {mask} frames a joined side"
            );
            assert_eq!(frame_sides(tile) | mask, FULL, "mask {mask} loses a side");
        }
    }

    /// A full face's corner joins only while both sides beside it join too: the
    /// renderer drops a lone diagonal (its inner corner is not drawn).
    #[test]
    fn a_corner_counts_only_beside_both_sides() {
        for corner in Corner::ALL {
            let [a, b] = corner.sides();
            let sides = a.bit() | b.bit();
            assert_eq!(reduce(corner.bit()), 0, "{corner:?} alone");
            for side in [a, b] {
                assert_eq!(
                    reduce(side.bit() | corner.bit()),
                    side.bit(),
                    "{corner:?} beside one side"
                );
            }
            assert_eq!(
                reduce(sides | corner.bit()),
                sides | corner.bit(),
                "{corner:?} beside both"
            );
        }
    }

    /// The 2x2 run's faces keep their inner corner (two sides and the corner
    /// between them join); an L of two blocks drops it, so the corner is framed.
    #[test]
    fn a_two_by_two_keeps_its_inner_corner() {
        let right_down = Side::Right.bit() | Side::Down.bit();
        assert_eq!(reduce(right_down), right_down);
        assert_eq!(
            reduce(right_down | Corner::DownRight.bit()),
            right_down | Corner::DownRight.bit()
        );
    }

    /// The pieced layout picks one of its five tiles per quarter: a quarter joining
    /// both its sides draws the inside corner only when the corner joins too.
    #[test]
    fn a_pieced_face_picks_a_tile_per_quarter() {
        // Alone: every quarter is the alone tile.
        assert_eq!(quarters(0), [0, 0, 0, 0]);
        // A run: every quarter beside the joined sides takes that axis' piece.
        let horizontal = Side::Left.bit() | Side::Right.bit();
        assert_eq!(quarters(horizontal), [3, 3, 3, 3]);
        let vertical = Side::Up.bit() | Side::Down.bit();
        assert_eq!(quarters(vertical), [2, 2, 2, 2]);
        // Up and right: the top-right quarter joins both; without the corner it is
        // the no-corner tile, with it the inside corner, and the other quarters
        // keep their one-sided or alone tiles.
        let up_right = Side::Up.bit() | Side::Right.bit();
        assert_eq!(quarters(up_right), [2, 4, 0, 3]);
        assert_eq!(quarters(up_right | Corner::UpRight.bit()), [2, 1, 0, 3]);
    }

    /// The 2x2 run's face: the quarter at the shared corner joins both sides and the
    /// corner (the inside-corner tile), the quarters away from it join one side or
    /// none, and the order is top left, top right, bottom left, bottom right.
    #[test]
    fn a_pieced_two_by_two_keeps_its_inner_corner() {
        let right_down = Side::Right.bit() | Side::Down.bit();
        assert_eq!(quarters(right_down), [0, 3, 2, 4]);
        assert_eq!(quarters(right_down | Corner::DownRight.bit()), [0, 3, 2, 1]);
    }

    /// Every quarter of every neighbour mask is one of the pieced template's five
    /// tiles, so no mask can select a tile the 5x1 sheet does not carry.
    #[test]
    fn every_pieced_quarter_is_a_template_tile() {
        for mask in 0..=0xff {
            for (quarter, tile) in quarters(mask).into_iter().enumerate() {
                assert!(tile < 5, "mask {mask} quarter {quarter} is tile {tile}");
            }
        }
    }

    /// The full template numbers its tiles: the alone face first, every side alone at
    /// 33, and every side and corner joined at 18 (the sheet's interior tile).
    #[test]
    fn the_full_template_numbers_its_tiles() {
        assert_eq!(full(0), 0);
        assert_eq!(full(FULL), 33);
        assert_eq!(full(FULL | UR | DR | DL | UL), 18);
    }

    /// The corner rule in the full template's tile numbers: the L's elbow (two sides,
    /// no corner) draws tile 4 and the 2x2's shared corner (two sides and the corner
    /// between them) tile 9, while a lone diagonal beside one side keeps that side's
    /// tile (24) instead of the fully framed tile 0.
    #[test]
    fn a_lone_diagonal_keeps_the_joined_sides_tile() {
        let right_down = R | D;
        assert_eq!(full(right_down), 4);
        assert_eq!(full(right_down | DR), 9);
        assert_eq!(full(U | UR), 24);
        assert_eq!(full(UR), 0);
    }

    /// Every neighbour mask draws the tile of exactly its reduced mask: the corner
    /// rule and the full template agree for all 256 masks.
    #[test]
    fn every_full_mask_draws_its_reduced_tile() {
        for mask in 0..=0xff {
            let tile = full(mask);
            assert_eq!(
                FULL_TILES[usize::from(tile)],
                reduce(mask),
                "mask {mask} draws tile {tile}"
            );
        }
    }

    /// The layout names and grids are Fusion's, each grid a sheet of 16-pixel tiles.
    #[test]
    fn every_layout_names_its_grid() {
        let layouts = [
            ("pieced", Layout::Pieced, (5, 1)),
            ("simple", Layout::Simple, (4, 4)),
            ("full", Layout::Full, (8, 6)),
            ("vertical", Layout::Vertical, (1, 4)),
            ("horizontal", Layout::Horizontal, (4, 1)),
            ("compact", Layout::Compact, (5, 1)),
            ("overlay", Layout::Overlay, (6, 3)),
        ];
        for (name, layout, grid) in layouts {
            assert_eq!(Layout::parse(name), Some(layout), "{name}");
            assert_eq!(layout.grid(), grid, "{name}");
        }
        assert_eq!(Layout::parse("tiles"), None);
    }

    /// Every carried Fusion sheet: the texture name, its `.mcmeta` and its PNG.
    fn sheets() -> [(&'static str, &'static str); 20] {
        [
            (
                "ethereal",
                include_str!("../assets/glassential/textures/block/ethereal.png.mcmeta"),
            ),
            (
                "ethereal_reverse",
                include_str!("../assets/glassential/textures/block/ethereal_reverse.png.mcmeta"),
            ),
            (
                "dark_ethereal",
                include_str!("../assets/glassential/textures/block/dark_ethereal.png.mcmeta"),
            ),
            (
                "dark_ethereal_reverse",
                include_str!(
                    "../assets/glassential/textures/block/dark_ethereal_reverse.png.mcmeta"
                ),
            ),
            (
                "ghostly",
                include_str!("../assets/glassential/textures/block/ghostly.png.mcmeta"),
            ),
            (
                "light",
                include_str!("../assets/glassential/textures/block/light.png.mcmeta"),
            ),
            (
                "light_tinted",
                include_str!("../assets/glassential/textures/block/light_tinted.png.mcmeta"),
            ),
            (
                "redstone",
                include_str!("../assets/glassential/textures/block/redstone.png.mcmeta"),
            ),
            (
                "redstone_tinted",
                include_str!("../assets/glassential/textures/block/redstone_tinted.png.mcmeta"),
            ),
            (
                "glass",
                include_str!("../assets/glassential/textures/block/glass.png.mcmeta"),
            ),
            (
                "white_stained_glass",
                include_str!(
                    "../assets/glassential/textures/block/vanilla_glass/white_stained_glass.png.mcmeta"
                ),
            ),
            (
                "glass_for_slab",
                include_str!("../assets/glassential/textures/block/glass_for_slab.png.mcmeta"),
            ),
            (
                "obsidian_glass",
                include_str!("../assets/glassential/textures/block/obsidian_glass.png.mcmeta"),
            ),
            (
                "sandstone_glass",
                include_str!("../assets/glassential/textures/block/sandstone_glass.png.mcmeta"),
            ),
            (
                "smart_glass",
                include_str!("../assets/glassential/textures/block/smart_glass.png.mcmeta"),
            ),
            (
                "smart_glass_frosted",
                include_str!("../assets/glassential/textures/block/smart_glass_frosted.png.mcmeta"),
            ),
            (
                "stone_glass",
                include_str!("../assets/glassential/textures/block/stone_glass.png.mcmeta"),
            ),
            (
                "gravity_glass",
                include_str!("../assets/glassential/textures/block/gravity_glass.png.mcmeta"),
            ),
            (
                "ice_glass",
                include_str!("../assets/glassential/textures/block/ice_glass.png.mcmeta"),
            ),
            (
                "iron_glass",
                include_str!("../assets/glassential/textures/block/iron_glass.png.mcmeta"),
            ),
        ]
    }

    /// Every carried Fusion sheet declares a known layout and a connecting type: a
    /// sheet regenerated without its metadata fails here instead of rendering one plain
    /// face in game (the PNG's own size and tiles are checked in the e2e, which can read
    /// pixels).
    #[test]
    fn every_carried_sheet_declares_its_layout() {
        for (name, meta) in sheets() {
            assert_eq!(json_value(meta, "type"), Some("connecting"), "{name}");
            assert!(
                json_value(meta, "layout").and_then(Layout::parse).is_some(),
                "{name}: unknown layout: {meta}"
            );
        }
    }

    /// Every carried Fusion block model: the model's name, the predicate its
    /// `connections` names, and its JSON.
    fn models() -> [(&'static str, &'static str, &'static str); 22] {
        [
            (
                "colorable_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/colorable_glass.json"),
            ),
            (
                "colorable_stained_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/colorable_stained_glass.json"),
            ),
            (
                "glass_dark_ethereal",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_dark_ethereal.json"),
            ),
            (
                "glass_dark_ethereal_reverse",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_dark_ethereal_reverse.json"),
            ),
            (
                "glass_ethereal",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_ethereal.json"),
            ),
            (
                "glass_ethereal_reverse",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_ethereal_reverse.json"),
            ),
            (
                "glass_ghostly",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_ghostly.json"),
            ),
            (
                "glass_light",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_light.json"),
            ),
            (
                "glass_light_tinted",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_light_tinted.json"),
            ),
            (
                "glass_redstone",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_redstone.json"),
            ),
            (
                "glass_redstone_tinted",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_redstone_tinted.json"),
            ),
            (
                "glass_slab",
                "is_same_state",
                include_str!("../assets/glassential/models/block/glass_slab.json"),
            ),
            (
                "glass_slab_double",
                "is_same_block",
                include_str!("../assets/glassential/models/block/glass_slab_double.json"),
            ),
            (
                "glass_slab_top",
                "is_same_state",
                include_str!("../assets/glassential/models/block/glass_slab_top.json"),
            ),
            (
                "gravity_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/gravity_glass.json"),
            ),
            (
                "ice_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/ice_glass.json"),
            ),
            (
                "iron_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/iron_glass.json"),
            ),
            (
                "obsidian_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/obsidian_glass.json"),
            ),
            (
                "sandstone_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/sandstone_glass.json"),
            ),
            (
                "smart_glass",
                "is_same_state",
                include_str!("../assets/glassential/models/block/smart_glass.json"),
            ),
            (
                "smart_glass_frosted",
                "is_same_state",
                include_str!("../assets/glassential/models/block/smart_glass_frosted.json"),
            ),
            (
                "stone_glass",
                "is_same_block",
                include_str!("../assets/glassential/models/block/stone_glass.json"),
            ),
        ]
    }

    /// Every carried Fusion model names the loader, a connecting type and its
    /// connection predicate: a regenerated model that lost them would draw its sheet as
    /// one plain face.
    #[test]
    fn every_carried_fusion_model_is_a_connecting_model() {
        for (name, predicate, text) in models() {
            assert!(
                text.contains("\"loader\": \"fusion:model\""),
                "{name}: no Fusion loader"
            );
            assert!(
                text.contains("\"type\": \"connecting\"")
                    || text.contains("\"type\": \"fusion:connecting\""),
                "{name}: not a connecting model"
            );
            assert!(text.contains("\"connections\""), "{name}: no connections");
            let needle = format!("\"{predicate}\"");
            assert!(
                text.contains(needle.as_str()),
                "{name}: does not join by {predicate}"
            );
        }
    }

    /// The quoted string value of `key` in a machine-written JSON text (the first match
    /// is the key's own in the carried metadata).
    fn json_value<'a>(json: &'a str, key: &str) -> Option<&'a str> {
        let after = json.split_once(&format!("\"{key}\""))?.1;
        let rest = after.trim_start().strip_prefix(':')?.trim_start();
        rest.strip_prefix('"')?
            .split_once('"')
            .map(|(value, _)| value)
    }
}
