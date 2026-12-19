//! The painter's settings GUI: what the brush screen shows and what a click means.
//!
//! Upstream's `GlassPainterItem.use` opens `GlassPainterScreen` on the client
//! (`GlassPainterItem.java:162-183`); the screen edits a `GlassSettings` record
//! (colour, light mode, redstone strength, pass mode, invisible) plus the
//! brush's whole-panel flag, and its Apply sends a `GlassPainterPacket` that
//! stores them on the held brush's `minecraft:custom_data`
//! (`GlassPainterPacket.java:45-56`, `GlassPainterItem.store`). The screen is
//! an HSV picker with a hue slider, a light cycle button, a redstone slider,
//! a pass cycle, two checkboxes and Apply (`GlassPainterScreen.java:74-126`).
//!
//! This module is the pure half of the port: the settings record, the control
//! layout (rectangles in GUI pixels that both the drawing and the hit test
//! read), the click rule and the command line the screen sends to the server
//! half. The glue in `support.rs` draws it and routes the clicks; nothing here
//! touches the game.

use crate::light;

/// The mod screen's owner id (`ClientHost::mod_screen_open`): the package id.
pub const SCREEN: &str = "glassential";

/// The screen's title, drawn at [`TITLE_AT`].
pub const TITLE: &str = "Glass Painter";

/// The command usage the server half registers. The literals come first and
/// every argument after them, so the dispatcher's invocation re-renders the
/// line in order.
pub const USAGE: &str = "glassential painter <color:integer> <light:word> <redstone:integer> <pass:word> <invisible:integer> <whole:integer>";

/// The root literal of the command the screen sends.
pub const COMMAND_ROOT: &str = "glassential";

/// The `Redstone` key of upstream's `GlassSettings` (the comparator strength).
pub const REDSTONE: &str = "Redstone";
/// The `Pass` key: which entities may walk through a painted block.
pub const PASS: &str = "Pass";
/// The `Invisible` key.
pub const INVISIBLE: &str = "Invisible";
/// The brush-only `Area` key: paint the whole connected panel.
pub const AREA: &str = "Area";

/// The panel the screen draws on: `[x, y, width, height]` in GUI pixels.
pub const PANEL: [f32; 4] = [6.0, 6.0, 216.0, 170.0];

/// Where the title is drawn.
pub const TITLE_AT: [f32; 2] = [12.0, 10.0];

/// The swatch palette: the sixteen dye colours of vanilla, in the order of
/// `DyeColor` (white first, black last). Upstream's picker is a continuous HSV
/// field; a fixed palette is this port's simplification (recorded in notes).
pub const PALETTE: [u32; 16] = [
    0xF9_FFFE, // white
    0xF9_801D, // orange
    0xC7_4EBD, // magenta
    0x3A_B3DA, // light blue
    0xFE_D83D, // yellow
    0x80_C71F, // lime
    0xF3_8BAA, // pink
    0x47_4F52, // gray
    0x9D_9D97, // light gray
    0x16_9C9C, // cyan
    0x89_32B8, // purple
    0x3C_44AA, // blue
    0x83_5432, // brown
    0x5E_7C16, // green
    0xB0_2E26, // red
    0x1D_1D21, // black
];

/// A swatch's side, and the pitch between two of them.
pub const SWATCH_SIZE: f32 = 20.0;
/// The distance between two swatch origins, leaving a 2-pixel gap.
pub const SWATCH_PITCH: f32 = 22.0;
/// The first swatch's top-left corner.
pub const SWATCH_ORIGIN: [f32; 2] = [12.0, 24.0];
/// Swatches per row: sixteen colours are two rows.
pub const SWATCH_COLUMNS: usize = 8;

/// The preview square of the selected colour.
pub const PREVIEW: [f32; 4] = [12.0, 72.0, 20.0, 20.0];
/// The light cycle control: `none` -> `light` -> `dark`.
pub const LIGHT_BUTTON: [f32; 4] = [38.0, 72.0, 70.0, 20.0];
/// The redstone strength's minus.
pub const REDSTONE_DOWN: [f32; 4] = [138.0, 72.0, 14.0, 20.0];
/// The redstone strength's plus.
pub const REDSTONE_UP: [f32; 4] = [168.0, 72.0, 14.0, 20.0];
/// Where the redstone strength's number is drawn, between the two buttons.
pub const REDSTONE_VALUE_AT: [f32; 2] = [154.0, 78.0];
/// The pass-through mode cycle.
pub const PASS_BUTTON: [f32; 4] = [12.0, 96.0, 90.0, 20.0];
/// The invisible flag.
pub const INVISIBLE_BUTTON: [f32; 4] = [106.0, 96.0, 100.0, 20.0];
/// The whole-panel flag (`Area` on the brush).
pub const WHOLE_BUTTON: [f32; 4] = [12.0, 120.0, 100.0, 20.0];
/// Applies the settings to the brush and closes.
pub const APPLY_BUTTON: [f32; 4] = [12.0, 144.0, 90.0, 20.0];
/// Closes without writing.
pub const CANCEL_BUTTON: [f32; 4] = [108.0, 144.0, 90.0, 20.0];

/// The swatch rectangle of palette entry `index`, in GUI pixels.
pub fn swatch_rect(index: usize) -> [f32; 4] {
    let row = index / SWATCH_COLUMNS;
    let column = index % SWATCH_COLUMNS;
    [
        SWATCH_ORIGIN[0] + column as f32 * SWATCH_PITCH,
        SWATCH_ORIGIN[1] + row as f32 * SWATCH_PITCH,
        SWATCH_SIZE,
        SWATCH_SIZE,
    ]
}

/// What a click at a point means.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Action {
    /// Pick the palette entry.
    Swatch(usize),
    /// Cycle the light mode.
    Light,
    /// Lower the redstone strength.
    RedstoneDown,
    /// Raise the redstone strength.
    RedstoneUp,
    /// Cycle the pass mode.
    Pass,
    /// Flip the invisible flag.
    Invisible,
    /// Flip the whole-panel flag.
    Whole,
    /// Write the settings to the brush and close.
    Apply,
    /// Close without writing.
    Cancel,
}

/// The non-swatch controls and what each means, in hit-test order.
pub const CONTROLS: [([f32; 4], Action); 8] = [
    (LIGHT_BUTTON, Action::Light),
    (REDSTONE_DOWN, Action::RedstoneDown),
    (REDSTONE_UP, Action::RedstoneUp),
    (PASS_BUTTON, Action::Pass),
    (INVISIBLE_BUTTON, Action::Invisible),
    (WHOLE_BUTTON, Action::Whole),
    (APPLY_BUTTON, Action::Apply),
    (CANCEL_BUTTON, Action::Cancel),
];

/// Whether `at` lies inside `rect` (top-left inclusive, bottom-right exclusive).
fn inside(rect: [f32; 4], at: [f32; 2]) -> bool {
    at[0] >= rect[0] && at[0] < rect[0] + rect[2] && at[1] >= rect[1] && at[1] < rect[1] + rect[3]
}

/// The action a click at `at` (GUI pixels) means, if any control is under it.
/// Swatches are tested first: they are the only repeated controls.
pub fn hit(at: [f32; 2]) -> Option<Action> {
    for index in 0..PALETTE.len() {
        if inside(swatch_rect(index), at) {
            return Some(Action::Swatch(index));
        }
    }
    CONTROLS
        .iter()
        .find(|(rect, _)| inside(*rect, at))
        .map(|(_, action)| *action)
}

/// Upstream's `GlassSettings.PassMode`: which entities may walk through a
/// painted block.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Pass {
    /// Nobody passes.
    None,
    /// Every entity passes.
    All,
    /// Only players pass.
    Players,
    /// Everyone but players passes.
    NotPlayers,
    /// Animals pass.
    Animals,
    /// Hostile mobs pass.
    Hostile,
}

/// Every pass mode, in the cycle's order (`PassMode.values()`).
pub const PASSES: [Pass; 6] = [
    Pass::None,
    Pass::All,
    Pass::Players,
    Pass::NotPlayers,
    Pass::Animals,
    Pass::Hostile,
];

impl Pass {
    /// The name the mode is saved as (`PassMode.serializedName`, lowercase).
    pub fn name(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::All => "all",
            Self::Players => "players",
            Self::NotPlayers => "not_players",
            Self::Animals => "animals",
            Self::Hostile => "hostile",
        }
    }

    /// The mode a stored name means; an absent or unknown name is `None`
    /// (`PassMode.byName` falls back).
    pub fn parse(stored: Option<&str>) -> Self {
        match stored {
            Some("all") => Self::All,
            Some("players") => Self::Players,
            Some("not_players") => Self::NotPlayers,
            Some("animals") => Self::Animals,
            Some("hostile") => Self::Hostile,
            _ => Self::None,
        }
    }

    /// The next mode of the cycle, wrapping.
    pub fn next(self) -> Self {
        let index = PASSES.iter().position(|mode| *mode == self).unwrap_or(0);
        PASSES[(index + 1) % PASSES.len()]
    }
}

/// The settings an eyedropper click copies into the brush from a colour-able block.
///
/// Upstream's `GlassPainterItem.copyFromBlock` takes the block entity's whole
/// `GlassSettings` (colour, light mode, redstone strength, pass mode, invisible)
/// and keeps the brush's own whole-panel flag (`Area`), which belongs to the
/// brush and not to the block.
pub fn eyedropped(brush: Settings, block: Settings) -> Settings {
    Settings {
        whole: brush.whole,
        ..block
    }
}

/// What a click did to the settings.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Click {
    /// The settings changed and the screen redraws.
    Changed,
    /// The click hit a control that changed nothing (a redstone bound).
    Unchanged,
    /// Apply was pressed: write the settings and close.
    Apply,
    /// Cancel was pressed: close.
    Cancel,
}

/// The brush's settings, as the GUI edits them and the brush stores them
/// (upstream `GlassSettings` plus the whole-panel flag).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Settings {
    /// The RGB colour, masked to 24 bits.
    pub color: u32,
    /// What the painted block does with light.
    pub light: light::Mode,
    /// The comparator strength a painted block mirrors, 0 to 15.
    pub redstone: u8,
    /// Which entities may pass through a painted block.
    pub pass: Pass,
    /// Whether a painted block is invisible upstream.
    pub invisible: bool,
    /// Whether a paint covers the whole connected panel (`Area`).
    pub whole: bool,
}

impl Settings {
    /// `GlassSettings.DEFAULT` plus a one-block area.
    pub const DEFAULT: Self = Self {
        color: crate::paint::DEFAULT,
        light: light::Mode::None,
        redstone: 0,
        pass: Pass::None,
        invisible: false,
        whole: false,
    };

    /// The settings stored values mean, each absent one taking upstream's
    /// fallback: white, no light change, no redstone, no pass-through, and the
    /// two flags false.
    pub fn from_parts(
        color: Option<u32>,
        light: Option<&str>,
        redstone: Option<i32>,
        pass: Option<&str>,
        invisible: bool,
        whole: bool,
    ) -> Self {
        Self {
            color: color.map_or(crate::paint::DEFAULT, |color| color & crate::paint::MASK),
            light: light::Mode::parse(light),
            redstone: redstone.unwrap_or(0).clamp(0, 15) as u8,
            pass: Pass::parse(pass),
            invisible,
            whole,
        }
    }

    /// The command line the screen sends on Apply, leading slash included:
    /// the six values the server half parses.
    pub fn command(self) -> String {
        format!(
            "/{} painter {} {} {} {} {} {}",
            COMMAND_ROOT,
            self.color,
            self.light.name(),
            self.redstone,
            self.pass.name(),
            u8::from(self.invisible),
            u8::from(self.whole),
        )
    }

    /// The settings a command line's six arguments mean, or `None` when one
    /// does not parse.
    pub fn parse_args(args: &[String]) -> Option<Self> {
        let [color, light, redstone, pass, invisible, whole] = args else {
            return None;
        };
        let flag = |text: &str| match text {
            "0" => Some(false),
            "1" => Some(true),
            _ => None,
        };
        Some(Self::from_parts(
            Some(color.parse().ok()?),
            Some(light.as_str()),
            Some(redstone.parse().ok()?),
            Some(pass.as_str()),
            flag(invisible)?,
            flag(whole)?,
        ))
    }

    /// Applies one click to the settings.
    pub fn click(&mut self, action: Action) -> Click {
        match action {
            Action::Swatch(index) => {
                let Some(color) = PALETTE.get(index) else {
                    return Click::Unchanged;
                };
                self.color = *color;
                Click::Changed
            }
            Action::Light => {
                self.light = match self.light {
                    light::Mode::None => light::Mode::Light,
                    light::Mode::Light => light::Mode::Dark,
                    light::Mode::Dark => light::Mode::None,
                };
                Click::Changed
            }
            Action::RedstoneDown if self.redstone > 0 => {
                self.redstone -= 1;
                Click::Changed
            }
            Action::RedstoneUp if self.redstone < 15 => {
                self.redstone += 1;
                Click::Changed
            }
            Action::RedstoneDown | Action::RedstoneUp => Click::Unchanged,
            Action::Pass => {
                self.pass = self.pass.next();
                Click::Changed
            }
            Action::Invisible => {
                self.invisible = !self.invisible;
                Click::Changed
            }
            Action::Whole => {
                self.whole = !self.whole;
                Click::Changed
            }
            Action::Apply => Click::Apply,
            Action::Cancel => Click::Cancel,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Every swatch's centre is its own action.
    #[test]
    fn a_swatch_click_lands_on_that_swatch() {
        for index in 0..PALETTE.len() {
            let rect = swatch_rect(index);
            let centre = [rect[0] + rect[2] / 2.0, rect[1] + rect[3] / 2.0];
            assert_eq!(hit(centre), Some(Action::Swatch(index)), "swatch {index}");
        }
    }

    /// Every button's centre is its own action.
    #[test]
    fn a_button_click_lands_on_that_button() {
        for (rect, action) in CONTROLS {
            let centre = [rect[0] + rect[2] / 2.0, rect[1] + rect[3] / 2.0];
            assert_eq!(hit(centre), Some(action), "{action:?}");
        }
    }

    /// A point no control covers is no action.
    #[test]
    fn outside_every_control_nothing_is_hit() {
        assert_eq!(hit([0.0, 0.0]), None);
        assert_eq!(hit([400.0, 300.0]), None);
        // Just below the Apply button.
        assert_eq!(
            hit([
                APPLY_BUTTON[0] + 1.0,
                APPLY_BUTTON[1] + APPLY_BUTTON[3] + 1.0
            ]),
            None
        );
    }

    /// No two controls overlap: a click means exactly one action.
    #[test]
    fn the_controls_do_not_overlap() {
        let mut rects: Vec<[f32; 4]> = (0..PALETTE.len()).map(swatch_rect).collect();
        rects.extend(CONTROLS.iter().map(|(rect, _)| *rect));
        for (i, a) in rects.iter().enumerate() {
            for (j, b) in rects.iter().enumerate().skip(i + 1) {
                let overlap = a[0] < b[0] + b[2]
                    && b[0] < a[0] + a[2]
                    && a[1] < b[1] + b[3]
                    && b[1] < a[1] + a[3];
                assert!(!overlap, "rect {i} {a:?} overlaps rect {j} {b:?}");
            }
        }
    }

    /// Every control is drawn inside the panel.
    #[test]
    fn the_panel_contains_every_control() {
        let mut rects: Vec<[f32; 4]> = (0..PALETTE.len()).map(swatch_rect).collect();
        rects.extend(CONTROLS.iter().map(|(rect, _)| *rect));
        for rect in rects {
            assert!(rect[0] >= PANEL[0], "{rect:?} left of the panel");
            assert!(rect[1] >= PANEL[1], "{rect:?} above the panel");
            assert!(
                rect[0] + rect[2] <= PANEL[0] + PANEL[2],
                "{rect:?} past the right edge"
            );
            assert!(
                rect[1] + rect[3] <= PANEL[1] + PANEL[3],
                "{rect:?} past the bottom edge"
            );
        }
    }

    /// A swatch click selects that palette colour.
    #[test]
    fn a_swatch_click_selects_its_colour() {
        let mut settings = Settings::DEFAULT;
        assert_eq!(settings.click(Action::Swatch(11)), Click::Changed);
        assert_eq!(settings.color, PALETTE[11]);
        assert_eq!(settings.color, 0x3C_44AA, "blue");
        assert_eq!(settings.click(Action::Swatch(14)), Click::Changed);
        assert_eq!(settings.color, 0xB0_2E26, "red");
    }

    /// The light control cycles none -> light -> dark -> none.
    #[test]
    fn the_light_control_cycles() {
        let mut settings = Settings::DEFAULT;
        assert_eq!(settings.light, light::Mode::None);
        settings.click(Action::Light);
        assert_eq!(settings.light, light::Mode::Light);
        settings.click(Action::Light);
        assert_eq!(settings.light, light::Mode::Dark);
        settings.click(Action::Light);
        assert_eq!(settings.light, light::Mode::None, "the cycle wraps");
    }

    /// The redstone controls stay in 0..=15 and report a bound as unchanged.
    #[test]
    fn the_redstone_controls_clamp() {
        let mut settings = Settings::DEFAULT;
        for _ in 0..20 {
            settings.click(Action::RedstoneUp);
        }
        assert_eq!(settings.redstone, 15);
        assert_eq!(settings.click(Action::RedstoneUp), Click::Unchanged);
        for _ in 0..20 {
            settings.click(Action::RedstoneDown);
        }
        assert_eq!(settings.redstone, 0);
        assert_eq!(settings.click(Action::RedstoneDown), Click::Unchanged);
        settings.click(Action::RedstoneUp);
        assert_eq!(settings.redstone, 1);
        assert_eq!(settings.click(Action::RedstoneDown), Click::Changed);
    }

    /// The pass control cycles every mode once and wraps.
    #[test]
    fn the_pass_control_cycles_every_mode() {
        let mut settings = Settings::DEFAULT;
        let mut seen = vec![settings.pass];
        for _ in 0..PASSES.len() {
            settings.click(Action::Pass);
            seen.push(settings.pass);
        }
        assert_eq!(seen.len(), PASSES.len() + 1);
        assert_eq!(seen[PASSES.len()], Pass::None, "the cycle wraps");
        let mut unique: Vec<Pass> = seen[..PASSES.len()].to_vec();
        unique.sort_by_key(|mode| PASSES.iter().position(|m| m == mode));
        unique.dedup();
        assert_eq!(
            unique.len(),
            PASSES.len(),
            "every mode is reached: {seen:?}"
        );
    }

    /// The two flag controls flip.
    #[test]
    fn the_flag_controls_flip() {
        let mut settings = Settings::DEFAULT;
        settings.click(Action::Invisible);
        assert!(settings.invisible);
        settings.click(Action::Invisible);
        assert!(!settings.invisible);
        settings.click(Action::Whole);
        assert!(settings.whole);
        settings.click(Action::Whole);
        assert!(!settings.whole);
    }

    /// Apply and Cancel are reported, not applied: neither changes a setting.
    #[test]
    fn apply_and_cancel_change_nothing() {
        let mut settings = Settings::DEFAULT;
        let before = settings;
        assert_eq!(settings.click(Action::Apply), Click::Apply);
        assert_eq!(settings, before);
        assert_eq!(settings.click(Action::Cancel), Click::Cancel);
        assert_eq!(settings, before);
    }

    /// The command's six arguments parse back to the same settings.
    #[test]
    fn the_command_round_trips() {
        let samples = [
            Settings::DEFAULT,
            Settings {
                color: 0x3C_44AA,
                light: light::Mode::Light,
                redstone: 7,
                pass: Pass::Players,
                invisible: true,
                whole: true,
            },
            Settings {
                color: 0,
                light: light::Mode::Dark,
                redstone: 15,
                pass: Pass::Hostile,
                invisible: false,
                whole: true,
            },
        ];
        for settings in samples {
            let line = settings.command();
            let args: Vec<String> = line.split_whitespace().skip(2).map(str::to_owned).collect();
            assert_eq!(
                args.len(),
                6,
                "six arguments after the two literals: {line}"
            );
            assert_eq!(Settings::parse_args(&args), Some(settings), "{line}");
        }
    }

    /// The command starts at the painter root the server half registers.
    #[test]
    fn the_command_names_the_painter_root() {
        let line = Settings::DEFAULT.command();
        assert!(
            line.starts_with("/glassential painter "),
            "the command is the registered usage's root: {line}"
        );
        assert!(USAGE.starts_with("glassential painter "), "{USAGE}");
    }

    /// A malformed argument list is refused, never half-parsed.
    #[test]
    fn a_malformed_command_is_refused() {
        assert_eq!(Settings::parse_args(&[]), None);
        assert_eq!(
            Settings::parse_args(&[
                "255".to_owned(),
                "light".to_owned(),
                "x".to_owned(),
                "none".to_owned(),
                "0".to_owned(),
                "0".to_owned(),
            ]),
            None,
            "a non-numeric redstone is refused"
        );
        assert_eq!(
            Settings::parse_args(&[
                "255".to_owned(),
                "light".to_owned(),
                "0".to_owned(),
                "none".to_owned(),
                "0".to_owned(),
                "2".to_owned(),
            ]),
            None,
            "a flag past 1 is refused"
        );
    }

    /// Absent stored values read as upstream's `GlassSettings.DEFAULT`.
    #[test]
    fn absent_values_are_the_upstream_default() {
        assert_eq!(
            Settings::from_parts(None, None, None, None, false, false),
            Settings::DEFAULT
        );
        assert_eq!(Settings::DEFAULT.color, crate::paint::DEFAULT);
        assert_eq!(Settings::DEFAULT.color, 0xFF_FFFF);
    }

    /// Stored values are masked and clamped as `GlassSettings`' constructor
    /// does, and the names parse as the enums do.
    #[test]
    fn stored_values_are_masked_and_clamped() {
        let settings = Settings::from_parts(
            Some(0x1FF_1234),
            Some("dark"),
            Some(99),
            Some("players"),
            true,
            true,
        );
        assert_eq!(settings.color, 0xFF_1234, "alpha dropped");
        assert_eq!(settings.light, light::Mode::Dark);
        assert_eq!(settings.redstone, 15, "clamped like GlassSettings");
        assert_eq!(settings.pass, Pass::Players);
        assert!(settings.invisible);
        assert!(settings.whole);
        let negative =
            Settings::from_parts(Some(0), Some("nope"), Some(-4), Some("nope"), false, false);
        assert_eq!(negative.redstone, 0);
        assert_eq!(negative.light, light::Mode::None);
        assert_eq!(negative.pass, Pass::None);
    }

    /// Every pass mode round-trips through its saved name.
    #[test]
    fn the_pass_names_round_trip() {
        for mode in PASSES {
            assert_eq!(Pass::parse(Some(mode.name())), mode, "{mode:?}");
        }
        assert_eq!(Pass::parse(None), Pass::None);
        assert_eq!(
            Pass::parse(Some("PLAYERS")),
            Pass::None,
            "names are lowercase"
        );
    }

    /// The eyedropper copies every `GlassSettings` field from the block and
    /// keeps the brush-only whole-panel flag (`Area`).
    #[test]
    fn the_eyedropper_copies_every_setting_but_the_area_flag() {
        let brush = Settings {
            color: 0xFF_0000,
            light: light::Mode::Dark,
            redstone: 2,
            pass: Pass::None,
            invisible: true,
            whole: true,
        };
        let block = Settings {
            color: 0x3C_44AA,
            light: light::Mode::Light,
            redstone: 7,
            pass: Pass::Players,
            invisible: false,
            whole: false,
        };
        let copied = eyedropped(brush, block);
        assert_eq!(copied.color, 0x3C_44AA, "the block's colour");
        assert_eq!(copied.light, light::Mode::Light, "the block's light mode");
        assert_eq!(copied.redstone, 7, "the block's redstone strength");
        assert_eq!(copied.pass, Pass::Players, "the block's pass mode");
        assert!(!copied.invisible, "the block's invisible flag");
        assert!(copied.whole, "the brush's area flag is kept");
    }

    /// An unpainted colour-able block carries `GlassSettings.DEFAULT`: the five
    /// settings are reset to it, the area flag stays the brush's.
    #[test]
    fn an_unpainted_block_copies_the_upstream_defaults() {
        let brush = Settings {
            color: 0x11_2233,
            light: light::Mode::Light,
            redstone: 9,
            pass: Pass::Hostile,
            invisible: true,
            whole: true,
        };
        assert_eq!(
            eyedropped(brush, Settings::DEFAULT),
            Settings {
                whole: true,
                ..Settings::DEFAULT
            }
        );
    }
}
