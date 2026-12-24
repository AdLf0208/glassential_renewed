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

/// The saturation/brightness field of the picker: x is saturation 0..1 and y is
/// value, 1 at the top edge and 0 at the bottom (upstream's `PICKER_SIZE`
/// square, scaled to this panel).
pub const FIELD: [f32; 4] = [12.0, 24.0, 100.0, 70.0];

/// The hue slider beside the field: y is the hue around the wheel, 0 at the
/// top edge and 1 at the bottom (upstream's 20-wide slider).
pub const HUE_SLIDER: [f32; 4] = [118.0, 24.0, 16.0, 70.0];

/// How many vertical strips the field is drawn as: each strip is one
/// `fill_gradient` from its hue at full value down to black.
pub const FIELD_STRIPS: usize = 20;

/// How many segments the hue slider is drawn as: one per sixth of the wheel.
pub const HUE_SEGMENTS: usize = 6;

/// A colour in hue/saturation/value, each from 0.0 to 1.0: the picker's own
/// model (upstream `GlassPainterScreen` keeps `hue`, `saturation` and
/// `brightness` beside its `GlassSettings`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Hsv {
    /// Hue around the wheel: 0.0 is red, 1.0 is red again.
    pub h: f32,
    /// Saturation: 0 is grey, 1 is the pure hue.
    pub s: f32,
    /// Value (brightness): 0 is black, 1 is the full colour.
    pub v: f32,
}

impl Hsv {
    /// The HSV of an RGB colour, as upstream's `rgbToHsv` reads it.
    pub fn from_rgb(rgb: u32) -> Self {
        let r = ((rgb >> 16) & 0xFF) as f32 / 255.0;
        let g = ((rgb >> 8) & 0xFF) as f32 / 255.0;
        let b = (rgb & 0xFF) as f32 / 255.0;
        let max = r.max(g).max(b);
        let min = r.min(g).min(b);
        let delta = max - min;
        let mut h = 0.0;
        if delta != 0.0 {
            h = if max == r {
                ((g - b) / delta) % 6.0
            } else if max == g {
                (b - r) / delta + 2.0
            } else {
                (r - g) / delta + 4.0
            };
            h /= 6.0;
            if h < 0.0 {
                h += 1.0;
            }
        }
        let s = if max == 0.0 { 0.0 } else { delta / max };
        Self { h, s, v: max }
    }

    /// The RGB of this colour, as upstream's `hsvToRgb` writes it: each channel
    /// truncated to 0..=255 exactly as Java's `(int)` cast does.
    pub fn to_rgb(self) -> u32 {
        let h = self.h.clamp(0.0, 1.0);
        let s = self.s.clamp(0.0, 1.0);
        let v = self.v.clamp(0.0, 1.0);
        let sector = h * 6.0;
        let i = sector as i32;
        let f = sector - i as f32;
        let p = v * (1.0 - s);
        let q = v * (1.0 - f * s);
        let t = v * (1.0 - (1.0 - f) * s);
        let (r, g, b) = match i % 6 {
            0 => (v, t, p),
            1 => (q, v, p),
            2 => (p, v, t),
            3 => (p, q, v),
            4 => (t, p, v),
            5 => (v, p, q),
            _ => (0.0, 0.0, 0.0),
        };
        let channel = |x: f32| ((x * 255.0) as i32 & 0xFF) as u32;
        channel(r) << 16 | channel(g) << 8 | channel(b)
    }
}

/// The top colour and the rectangle of vertical field strip `index` at `hue`.
///
/// The field runs saturation left to right and value top to bottom, so a strip
/// is a gradient from its hue at full value to black: `fill_gradient` blends
/// linearly between the two, which is exactly `value * colour`.
pub fn field_strip(hue: f32, index: usize) -> (u32, [f32; 4]) {
    let width = FIELD[2] / FIELD_STRIPS as f32;
    let rect = [FIELD[0] + index as f32 * width, FIELD[1], width, FIELD[3]];
    let saturation = (index as f32 + 0.5) / FIELD_STRIPS as f32;
    let top = Hsv {
        h: hue,
        s: saturation,
        v: 1.0,
    };
    (top.to_rgb(), rect)
}

/// The top and bottom colours and the rectangle of hue segment `index`.
///
/// Between two adjacent wheel primaries the RGB blend is linear (red to
/// yellow raises green alone, yellow to green lowers red alone, ...), so six
/// gradients draw the exact wheel at full saturation and value.
pub fn hue_segment(index: usize) -> (u32, u32, [f32; 4]) {
    let height = HUE_SLIDER[3] / HUE_SEGMENTS as f32;
    let rect = [
        HUE_SLIDER[0],
        HUE_SLIDER[1] + index as f32 * height,
        HUE_SLIDER[2],
        height,
    ];
    let start = index as f32 / HUE_SEGMENTS as f32;
    let end = (index + 1) as f32 / HUE_SEGMENTS as f32;
    let top = Hsv {
        h: start,
        s: 1.0,
        v: 1.0,
    };
    let bottom = Hsv {
        h: end,
        s: 1.0,
        v: 1.0,
    };
    (top.to_rgb(), bottom.to_rgb(), rect)
}

/// The preview square of the selected colour.
pub const PREVIEW: [f32; 4] = [140.0, 24.0, 20.0, 20.0];
/// Where the selected colour's hex value is drawn, beside the preview.
pub const HEX_AT: [f32; 2] = [164.0, 28.0];
/// The light cycle control: `none` -> `light` -> `dark`.
pub const LIGHT_BUTTON: [f32; 4] = [140.0, 48.0, 76.0, 20.0];
/// The redstone strength's minus.
pub const REDSTONE_DOWN: [f32; 4] = [140.0, 72.0, 14.0, 20.0];
/// The redstone strength's plus.
pub const REDSTONE_UP: [f32; 4] = [170.0, 72.0, 14.0, 20.0];
/// Where the redstone strength's number is drawn, between the two buttons.
pub const REDSTONE_VALUE_AT: [f32; 2] = [158.0, 78.0];
/// The pass-through mode cycle.
pub const PASS_BUTTON: [f32; 4] = [12.0, 100.0, 90.0, 20.0];
/// The invisible flag.
pub const INVISIBLE_BUTTON: [f32; 4] = [106.0, 100.0, 100.0, 20.0];
/// The whole-panel flag (`Area` on the brush).
pub const WHOLE_BUTTON: [f32; 4] = [12.0, 124.0, 100.0, 20.0];
/// Applies the settings to the brush and closes.
pub const APPLY_BUTTON: [f32; 4] = [12.0, 148.0, 90.0, 20.0];
/// Closes without writing.
pub const CANCEL_BUTTON: [f32; 4] = [108.0, 148.0, 90.0, 20.0];

/// What a click at a point means.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Action {
    /// The colour field was clicked at this saturation and brightness.
    Field { saturation: f32, brightness: f32 },
    /// The hue slider was clicked at this hue.
    Hue(f32),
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

/// The button controls and what each means, in hit-test order.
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

/// The saturation and brightness the field holds at `at`, clamped to it: the
/// x runs saturation left to right, the y runs value from the top edge down.
fn field_at(at: [f32; 2]) -> (f32, f32) {
    (
        ((at[0] - FIELD[0]) / FIELD[2]).clamp(0.0, 1.0),
        (1.0 - (at[1] - FIELD[1]) / FIELD[3]).clamp(0.0, 1.0),
    )
}

/// The hue the slider holds at `at`, clamped to it: the y runs around the wheel.
fn hue_at(at: [f32; 2]) -> f32 {
    ((at[1] - HUE_SLIDER[1]) / HUE_SLIDER[3]).clamp(0.0, 1.0)
}

/// The action a click at `at` (GUI pixels) means, if any control is under it.
/// The field and the hue slider are tested first, then the buttons.
pub fn hit(at: [f32; 2]) -> Option<Action> {
    if inside(FIELD, at) {
        let (saturation, brightness) = field_at(at);
        return Some(Action::Field {
            saturation,
            brightness,
        });
    }
    if inside(HUE_SLIDER, at) {
        return Some(Action::Hue(hue_at(at)));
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

    /// Whether a player may walk through a block painted with this mode
    /// (`PassMode.lets` for a player): `all` and `players` include one, every
    /// other mode does not.
    pub fn lets_player(self) -> bool {
        matches!(self, Self::All | Self::Players)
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

/// The packed map pixel to decode for a `MapColor.id` (`1..=61`), with the
/// full-brightness shade index so the decoded RGB equals `MapColor.col`.
pub fn map_color_packed(id: u8) -> Option<u8> {
    (1..=61).contains(&id).then_some((id << 2) | 2)
}

/// The RGB of a decoded map colour, or `None` for a transparent one
/// (`MapColor.NONE` and undefined ids decode to `[0, 0, 0, 0]`).
pub fn map_color_rgb(rgba: [u8; 4]) -> Option<u32> {
    (rgba[3] != 0).then(|| u32::from(rgba[0]) << 16 | u32::from(rgba[1]) << 8 | u32::from(rgba[2]))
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
            Action::Field { .. } | Action::Hue(_) => Click::Unchanged,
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

/// The picker widget a held click follows: upstream's `draggingPicker` and
/// `draggingHue`, exclusive because a press starts at most one.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Drag {
    /// The saturation/brightness field.
    Field,
    /// The hue slider.
    Hue,
}

/// The open screen's editing state: the brush settings and the picker's HSV.
///
/// Upstream keeps the three HSV floats beside its `GlassSettings` fields, so
/// dragging the value to zero does not lose the hue; [`Settings`] alone stores
/// only the resulting RGB.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Picker {
    /// The settings Apply writes to the brush.
    pub settings: Settings,
    /// The picker's own hue, saturation and value.
    pub hsv: Hsv,
    /// The widget a held click is following; `None` between presses.
    dragging: Option<Drag>,
}

impl Picker {
    /// The picker for a brush carrying `settings`.
    pub fn new(settings: Settings) -> Self {
        Self {
            settings,
            hsv: Hsv::from_rgb(settings.color),
            dragging: None,
        }
    }

    /// Applies one click to the picker and the settings. A click in the field
    /// or on the slider starts the drag that a held button follows.
    pub fn click(&mut self, action: Action) -> Click {
        match action {
            Action::Field {
                saturation,
                brightness,
            } => {
                self.dragging = Some(Drag::Field);
                self.set_field(saturation, brightness)
            }
            Action::Hue(hue) => {
                self.dragging = Some(Drag::Hue);
                self.set_hue(hue)
            }
            other => self.settings.click(other),
        }
    }

    /// Follows a held click to `at` (GUI pixels): the widget pressed keeps
    /// updating, clamped to its own rectangle even when the pointer left it,
    /// as upstream's `mouseDragged` does. Nothing happens when no click is
    /// held.
    pub fn drag(&mut self, at: [f32; 2]) -> Click {
        match self.dragging {
            Some(Drag::Field) => {
                let (saturation, brightness) = field_at(at);
                self.set_field(saturation, brightness)
            }
            Some(Drag::Hue) => self.set_hue(hue_at(at)),
            None => Click::Unchanged,
        }
    }

    /// Ends the held click; true when one was held (upstream's
    /// `mouseReleased` clears both drag flags).
    pub fn release(&mut self) -> bool {
        self.dragging.take().is_some()
    }

    /// Writes the field's saturation and brightness into the picker.
    fn set_field(&mut self, saturation: f32, brightness: f32) -> Click {
        self.hsv.s = saturation;
        self.hsv.v = brightness;
        self.settings.color = self.hsv.to_rgb();
        Click::Changed
    }

    /// Writes the slider's hue into the picker.
    fn set_hue(&mut self, hue: f32) -> Click {
        self.hsv.h = hue;
        self.settings.color = self.hsv.to_rgb();
        Click::Changed
    }
}

#[cfg(test)]
mod tests {
    use super::*;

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
        let mut rects: Vec<[f32; 4]> = vec![FIELD, HUE_SLIDER];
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
        let mut rects: Vec<[f32; 4]> = vec![FIELD, HUE_SLIDER];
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

    /// Only the two modes that include a player let one pass
    /// (upstream `PassMode.lets` for a `Player`); the cycle covers all six.
    #[test]
    fn only_the_modes_that_include_players_let_a_player_pass() {
        for mode in PASSES {
            let expected = matches!(mode, Pass::All | Pass::Players);
            assert_eq!(mode.lets_player(), expected, "{mode:?}");
        }
        assert_eq!(PASSES.len(), 6, "every mode is covered");
        assert!(Pass::All.lets_player());
        assert!(Pass::Players.lets_player());
        assert!(!Pass::None.lets_player());
        assert!(!Pass::NotPlayers.lets_player(), "a player is excluded");
        assert!(!Pass::Animals.lets_player(), "a player is no animal");
        assert!(!Pass::Hostile.lets_player(), "a player is no enemy");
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

    /// The map-colour fallback asks for a full-brightness pixel of a real palette id.
    #[test]
    fn the_map_color_packed_pixel_selects_full_shade() {
        assert_eq!(map_color_packed(31), Some((31 << 2) | 2));
        assert_eq!(map_color_packed(1), Some(6));
        assert_eq!(map_color_packed(0), None, "MapColor.NONE");
        assert_eq!(map_color_packed(62), None, "undefined id");
    }

    /// A decoded map colour supplies its RGB unless it is transparent.
    #[test]
    fn the_eyedropper_decodes_a_map_color_rgb() {
        assert_eq!(map_color_rgb([0x5C, 0xDB, 0xD5, 255]), Some(0x5C_DB_D5));
        assert_eq!(map_color_rgb([0x70, 0x70, 0x70, 255]), Some(0x70_70_70));
        assert_eq!(map_color_rgb([0, 0, 0, 0]), None);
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

    /// The hue slider's y is the hue around the wheel.
    #[test]
    fn a_hue_click_sets_the_hue() {
        assert_eq!(hit([126.0, 59.0]), Some(Action::Hue(0.5)));
        assert_eq!(hit([126.0, HUE_SLIDER[1]]), Some(Action::Hue(0.0)));
        match hit([126.0, HUE_SLIDER[1] + HUE_SLIDER[3] - 1.0]) {
            Some(Action::Hue(hue)) => assert!(hue > 0.98, "{hue}"),
            other => panic!("{other:?}"),
        }
    }

    /// The field's x is saturation and its y is value, 1 at the top.
    #[test]
    fn a_field_click_sets_saturation_and_brightness() {
        assert_eq!(
            hit([62.0, 59.0]),
            Some(Action::Field {
                saturation: 0.5,
                brightness: 0.5,
            })
        );
        assert_eq!(
            hit([FIELD[0], FIELD[1]]),
            Some(Action::Field {
                saturation: 0.0,
                brightness: 1.0,
            })
        );
    }

    /// The upstream wheel: exact primaries and exactly representable mixes.
    #[test]
    fn hsv_to_rgb_is_the_upstream_wheel() {
        let rgb = |h: f32, s: f32, v: f32| Hsv { h, s, v }.to_rgb();
        assert_eq!(rgb(0.0, 1.0, 1.0), 0xFF_0000, "red");
        assert_eq!(rgb(0.5, 1.0, 1.0), 0x00_FFFF, "cyan");
        assert_eq!(rgb(0.25, 1.0, 1.0), 0x7F_FF00, "yellow-green");
        assert_eq!(rgb(0.75, 1.0, 1.0), 0x7F_00FF, "blue-magenta");
        assert_eq!(rgb(0.125, 1.0, 1.0), 0xFF_BF00, "orange");
        assert_eq!(rgb(0.0, 0.5, 0.5), 0x7F_3F3F, "red at half");
        assert_eq!(rgb(0.5, 0.5, 0.5), 0x3F_7F7F, "the e2e's click");
        assert_eq!(rgb(0.5, 0.0, 1.0), 0xFF_FFFF, "no saturation is white");
    }

    /// RGB reads back as HSV on the wheel's primaries and the two ends.
    #[test]
    fn rgb_to_hsv_reads_the_wheel() {
        assert_eq!(
            Hsv::from_rgb(0xFF_0000),
            Hsv {
                h: 0.0,
                s: 1.0,
                v: 1.0
            }
        );
        let green = Hsv::from_rgb(0x00_FF00);
        assert_eq!((green.s, green.v), (1.0, 1.0));
        assert!((green.h - 1.0 / 3.0).abs() < 1e-6, "{}", green.h);
        let cyan = Hsv::from_rgb(0x00_FFFF);
        assert!((cyan.h - 0.5).abs() < 1e-6, "{}", cyan.h);
        assert_eq!(
            Hsv::from_rgb(0xFF_FFFF),
            Hsv {
                h: 0.0,
                s: 0.0,
                v: 1.0
            }
        );
        assert_eq!(
            Hsv::from_rgb(0),
            Hsv {
                h: 0.0,
                s: 0.0,
                v: 0.0
            }
        );
        for rgb in [
            0xFF_0000, 0x00_FF00, 0x00_00FF, 0xFF_FF00, 0x00_FFFF, 0xFF_00FF,
        ] {
            assert_eq!(Hsv::from_rgb(rgb).to_rgb(), rgb, "{rgb:06X}");
        }
    }

    /// A field click and a hue click set the brush's colour from the picker,
    /// and the hue survives a value of zero.
    #[test]
    fn the_picker_stores_the_field_colour() {
        let mut picker = Picker::new(Settings::DEFAULT);
        assert_eq!(
            picker.click(Action::Field {
                saturation: 0.5,
                brightness: 0.5,
            }),
            Click::Changed
        );
        assert_eq!(picker.settings.color, 0x7F_3F3F, "red at half");
        assert_eq!(picker.click(Action::Hue(0.5)), Click::Changed);
        assert_eq!(picker.settings.color, 0x3F_7F7F, "the e2e's click");
        picker.click(Action::Field {
            saturation: 1.0,
            brightness: 0.0,
        });
        assert_eq!(picker.settings.color, 0);
        assert_eq!(picker.hsv.h, 0.5, "the hue is kept at value zero");
    }

    /// The field's strips tile it exactly, and each strip's top colour is its
    /// hue at that strip's saturation and full value.
    #[test]
    fn the_field_strips_tile_the_field() {
        let mut x = FIELD[0];
        for index in 0..FIELD_STRIPS {
            let (top, rect) = field_strip(0.5, index);
            assert_eq!(rect[0], x, "strip {index} starts where the last ended");
            assert_eq!(rect[1], FIELD[1]);
            assert_eq!(rect[3], FIELD[3]);
            x += rect[2];
            let saturation = (index as f32 + 0.5) / FIELD_STRIPS as f32;
            assert_eq!(
                top,
                Hsv {
                    h: 0.5,
                    s: saturation,
                    v: 1.0
                }
                .to_rgb(),
                "strip {index}"
            );
        }
        assert!(
            (x - (FIELD[0] + FIELD[2])).abs() < 1e-3,
            "the strips cover the field"
        );
    }

    /// The hue slider's six segments tile it, and their ends are the wheel.
    #[test]
    fn the_hue_segments_tile_the_slider() {
        for index in 0..HUE_SEGMENTS {
            let (top, bottom, rect) = hue_segment(index);
            assert_eq!(rect[0], HUE_SLIDER[0]);
            assert_eq!(rect[2], HUE_SLIDER[2]);
            assert_eq!(rect[3], HUE_SLIDER[3] / HUE_SEGMENTS as f32);
            let expected = HUE_SLIDER[1] + index as f32 * rect[3];
            assert_eq!(rect[1], expected, "segment {index}");
            let start = index as f32 / HUE_SEGMENTS as f32;
            let end = (index + 1) as f32 / HUE_SEGMENTS as f32;
            assert_eq!(
                top,
                Hsv {
                    h: start,
                    s: 1.0,
                    v: 1.0
                }
                .to_rgb()
            );
            assert_eq!(
                bottom,
                Hsv {
                    h: end,
                    s: 1.0,
                    v: 1.0
                }
                .to_rgb()
            );
        }
        let (_, _, last) = hue_segment(HUE_SEGMENTS - 1);
        assert!(
            (last[1] + last[3] - (HUE_SLIDER[1] + HUE_SLIDER[3])).abs() < 1e-3,
            "the segments cover the slider"
        );
    }

    /// A press in the field keeps painting while the button is held: the
    /// stored colour is the release position, not the press.
    #[test]
    fn a_field_drag_follows_the_release() {
        let mut picker = Picker::new(Settings::DEFAULT);
        assert_eq!(
            picker.click(Action::Field {
                saturation: 0.0,
                brightness: 1.0,
            }),
            Click::Changed
        );
        assert_eq!(picker.settings.color, 0xFF_FFFF, "the press: white");
        assert_eq!(picker.drag([62.0, 31.0]), Click::Changed);
        assert_eq!(picker.settings.color, 0xE5_7272, "the release: half, 0.9");
    }

    /// The hue slider follows a held click too, keeping saturation and value.
    #[test]
    fn a_hue_drag_follows_the_release() {
        let mut picker = Picker::new(Settings {
            color: 0xFF_0000,
            ..Settings::DEFAULT
        });
        picker.click(Action::Hue(0.25));
        assert_eq!(picker.settings.color, 0x7F_FF00, "the press: a quarter");
        assert_eq!(picker.drag([126.0, 59.0]), Click::Changed);
        assert_eq!(picker.hsv.h, 0.5);
        assert_eq!(picker.settings.color, 0x00_FFFF, "the release: half");
    }

    /// A drag past its widget clamps to the edge instead of leaving its range.
    #[test]
    fn a_drag_is_clamped_to_its_widget() {
        let mut picker = Picker::new(Settings::DEFAULT);
        picker.click(Action::Field {
            saturation: 0.5,
            brightness: 0.5,
        });
        picker.drag([-100.0, -100.0]);
        assert_eq!((picker.hsv.s, picker.hsv.v), (0.0, 1.0), "up and left");
        picker.drag([1000.0, 1000.0]);
        assert_eq!((picker.hsv.s, picker.hsv.v), (1.0, 0.0), "down and right");
        picker.click(Action::Hue(0.2));
        picker.drag([126.0, -50.0]);
        assert_eq!(picker.hsv.h, 0.0, "above the slider");
        picker.drag([126.0, 500.0]);
        assert_eq!(picker.hsv.h, 1.0, "below the slider");
    }

    /// A release ends the drag: later pointer movement writes nothing.
    #[test]
    fn a_release_ends_the_drag() {
        let mut picker = Picker::new(Settings::DEFAULT);
        picker.click(Action::Field {
            saturation: 0.1,
            brightness: 0.1,
        });
        assert!(picker.release());
        let held = picker.settings.color;
        assert_eq!(picker.drag([62.0, 31.0]), Click::Unchanged);
        assert_eq!(
            picker.settings.color, held,
            "a released drag writes nothing"
        );
        assert!(!picker.release(), "nothing left to release");
    }

    /// A drag with no press before it changes nothing.
    #[test]
    fn a_drag_without_a_press_changes_nothing() {
        let mut picker = Picker::new(Settings::DEFAULT);
        assert_eq!(picker.drag([62.0, 31.0]), Click::Unchanged);
        assert_eq!(picker.settings, Settings::DEFAULT);
    }

    /// A press on a button starts no drag: only the field and the slider do.
    #[test]
    fn a_button_press_starts_no_drag() {
        let mut picker = Picker::new(Settings::DEFAULT);
        picker.click(Action::Light);
        assert_eq!(picker.drag([62.0, 31.0]), Click::Unchanged);
    }
}
