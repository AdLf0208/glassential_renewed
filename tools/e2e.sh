#!/usr/bin/env bash
# In-game check for the Glassential Renewed slice-1 content: the 24 full-cube
# glasses.
#
# Default run (creative launch, then survival for drops/crafting; The End):
#   1. every glass id `setblock`s and reads back (24 default states), the
#      colour-able pair's `lit=true` and smart glass' `powered=true` bind, and
#      both clear-fluid glasses bind all 64 up/down/east/west/north/south
#      states — 153 distinct states in all;
#   2. luminous glass and the four lamps emit 15 while ethereal and stone
#      glass emit 0; tinted ethereal glass blocks a glowstone's light where
#      plain glass lets it through (a differential);
#   2b. `#minecraft:impermeable` and `#minecraft:mineable/pickaxe` match at
#      runtime with stone/ethereal negatives, and the built
#      `c:glass_blocks` (26) / `c:glass_blocks/tinted` (5) tables carry the
#      blocks (the command parser does not know mod tag ids at the pin);
#   2c. redstone glass is a signal source: a redstone lamp beside
#      `glass_redstone`/`glass_redstone_tinted` is lit, a lamp beside the
#      non-source `glass_ethereal` (the control) is dark, and removing the
#      glass darkens the lamp; smart glass frosts its whole connected panel
#      (its `powered` state, which selects the frosted model) when a signal
#      touches one block of the run, an isolated pane stays clear, and
#      removing the signal clears the panel; a 1024-cell slab frosts end to
#      end while a 1025-cell one is left alone (upstream's 1024 cap,
#      SELFTEST=panel-cap inverts the 1025 assertion and must fail);
#   2c. the clear-fluid glasses derive their six face booleans from the block
#      beside each face (the placement hook and the shape update): a placed run
#      connects east/west/up/down, an isolated pane connects to nothing, the
#      other clear-fluid block (`clear_fluid_fake_glass`) links neither way,
#      and breaking an end pane clears its neighbour's face again;
#   2h. the colour-able painter: a brush carrying a red `Color` paints
#      `colorable_stained_glass`; `/data get block` reads the colour back and the
#      sampled frame patch is red-dominant; a blue brush repaints it (data 255,
#      blue patch); an unpainted control has no colour and a neutral patch;
#      SELFTEST=1 inverts the default-colour assertion (the painted block reads
#      white) and must fail (src/paint.rs, support::Colorable);
#   2h2. the colour-able shapes: the same brush paints a double slab (one of the
#      ten non-cube colour-able shapes), whose own blockstate model is then drawn
#      by the block entity renderer with the stored colour: the patch is
#      red-dominant while an unpainted control stays neutral; SELFTEST=shapes-tint
#      inverts the default-colour assertion and must fail (src/shape_draw.rs over
#      the generated src/shape_models.rs, support::ShapeModels);
#   2h3. the colour-able light half: a brush carrying `Light:"light"` paints a
#      colour-able block; `ctl light` at it reads 0 before and 15 after (the
#      `light_emission` Part, `dynamic_light` declared), the block entity's
#      `Light` reads back, and an unpainted control stays 0; SELFTEST=light
#      inverts the control assertion and must fail (src/light.rs, support::Colorable);
#   2h4. the colour-able shapes' light: the same brush paints a double slab (one
#      of the ten shapes), the slab's `lit` state mirrors the mode and `ctl light`
#      reads 0 before and 15 after while an unpainted slab control stays 0;
#      SELFTEST=light-shape inverts the control assertion and must fail;
#   2h5. the painter's GUI: right-clicking the brush opens the mod screen, a
#      click on the hue slider and on the colour field, then the light toggle
#      and Apply store the picked `Color` and `Light="light"` in the brush's
#      custom data (read with `data get entity @s SelectedItem`), the brush
#      paints a colour-able cube whose block entity agrees and whose frame reads
#      hue-dominant, and a brush opened and Applied without clicks keeps its own
#      settings; SELFTEST=painter-gui asserts the unclicked brush changed and
#      must fail, SELFTEST=painter-hsv asserts the brush kept its previous
#      colour and must fail (src/painter.rs, support::PainterUi);
#   2h6. the brush's eyedropper: a sneak click on a painted colour-able block
#      copies its whole settings set into an unconfigured brush (read with
#      `data get entity @s SelectedItem`) while keeping the brush's area flag;
#      on a non-colour-able block it falls back to that block's map colour
#      (`diamond_block` 0x5CDBD5, `stone` 0x707070) keeping the other settings,
#      while a `MapColor.NONE` block (`glass`) copies nothing and opens no
#      screen; SELFTEST=eyedropper asserts the brush stayed unconfigured and
#      SELFTEST=eyedrop-map-color asserts the diamond colour was not copied, both
#      must fail (src/painter.rs eyedropped/map_color_packed/map_color_rgb,
#      support::eyedrop);
#   2h7. the painter's redstone mirror: a brush carrying `Redstone:7` paints a
#      colour-able block and a comparator beside it reads `OutputSignal=7`
#      while an unpainted control's comparator reads 0; repainting the same
#      block with `Redstone:3` updates the comparator (the paint asks the level
#      for an output-signal neighbour update); SELFTEST=redstone-mirror asserts
#      the control mirrors the painted strength and must fail (src/analog.rs,
#      support::Colorable over support::ColorableRefs);
#   2h8. the brush's whole-panel paint: an `Area:1b` brush paints the
#      face-connected panel of the same colour-able block (three cells, each
#      read back with `data get block`), an `Area:0b` brush paints only the
#      clicked cell and its two neighbours keep no `Color`, and a one-block
#      paint on a door's lower half stores on its upper half too;
#      SELFTEST=whole-panel asserts the neighbour was painted and must fail
#      (src/paint.rs panel/with_door_halves, support::Colorable);
#   2h9. the painter's picker drag: a held click in the saturation/value field
#      or on the hue slider keeps updating the brush's colour (`ctl drag-at`
#      presses, moves and releases), so Apply stores the release position, not
#      the press; SELFTEST=painter-drag asserts the press position was stored
#      and must fail (src/painter.rs Picker::drag, support::PainterUi);
#   2h10. the painter's dark mode: a brush carrying Light:"dark" paints a
#      colour-able cube; the block entity reads Light back as dark, the block
#      emits 0, and the painted face still reads its colour; SELFTEST=dark-mode
#      asserts the un-darkened mode and must fail (src/light.rs). Upstream's
#      getLightBlock=15 for dark has no hook at this pin (recorded gap);
#   2h11. the painter's pass-through: a Pass:"all" painted cube publishes an
#      empty collision from its block entity (shapes_from_block_entity), so a
#      player tp'd above it falls through to the floor while a Pass:"none"
#      control is solid; SELFTEST=pass-through asserts the control passed too
#      and must fail (src/painter.rs Pass::lets_player, support::Colorable).
#      The published collision is entity-agnostic: only the player answer is
#      faithful, the other entity classes are recorded gaps;
#   2i. Fusion connected textures: a 2x2 run of glass_ethereal against a wall
#      joins at its seam (the scanned row carries no frame pixel near it) while
#      a lone block's sides show the frame; the same run and a lone block of
#      glass_ethereal's full-layout sibling stone_glass repeat it with the
#      frame's own grey against a saturated wall (the corner tiles join too);
#      iron_glass repeats it for the pieced layout (a quarter of the face per
#      tile, the shared corner drawing the inside-corner tile), shot from far
#      enough back that the whole run is in frame, while ice_glass - whose
#      fully opaque sheet hides its frame from a column scan - is placed and
#      read back only;
#      SELFTEST=fusion / SELFTEST=fusion-full / SELFTEST=fusion-pieced /
#      SELFTEST=fusion-corner assert the seam (or the 2x2's inner corner) drew
#      the frame and must fail (src/fusion.rs, Horizon's Fusion renderer);
#   2e. item tooltips: the lava lamp's burn line and the glowstone lamp's
#      light line show on hover (screenshot in this run, dark-band pixels, stone
#      glass control none); SELFTEST=1 inverts it onto the stone glass;
#   2f. per-entity collision: player, living (cow) and item probes on the
#      ethereal family (cubes, a pane, a trapdoor and a door for the player;
#      a stone control for the item); the declarations carry it,
#      src/collide.rs is the rule;
#   2g. gravity glass: an item passes where plain glass holds it; inside a
#      gravity column an item's Motion.y is clamped to -0.10, and an item's,
#      a cow's and the player's fall distance reads a fifth (a small nonzero
#      value, not the reset's 0) against free-falling controls; a cow and
#      the player inside get slow falling, the air controls do not
#      (src/gravity.rs); SELFTEST=1 asserts the player is NOT clamped, so it
#      must fail, and SELFTEST=gravity-cut asserts the fall distance was reset
#      to 0, so it must fail too;
#   2j. one-way glass: both variants bind `opaque_face`; a fresh placement
#      aims it opposite the placer's nearest look (down -> up, east -> west,
#      read back from the placement's own aim, never from the placed state);
#      for each of the six faces the mimic (red wool) is drawn from that
#      face's own side while the far side stays see-through to a diamond wall
#      (each frame read back by hue), and the tinted variant's glass side is
#      darker than the plain one's against the same wall; a block-item click
#      sets the face and the mimic, a stick changes neither, another one-way
#      glass is refused and places nothing; SELFTEST=oneway-placement asserts
#      the face equals the look direction and SELFTEST=oneway-faces asserts
#      the far side drew the mimic; both must fail (src/oneway.rs,
#      support::OneWay);
#   2d. the two lava lamps burn a living entity standing on them (hotFloor
#      1.0) while the glowstone lamp and stone glass (controls) do not, and
#      water above a lava lamp becomes a downward bubble column after the
#      scheduled tick while the glowstone lamp's water stays water;
#   3. every glass drops itself only with silk touch: without it
#      glass_light/glass_light_tinted/glass_ethereal/obsidian_glass drop
#      nothing, while vanilla tinted glass drops itself (the differential);
#      with silk touch all of them drop themselves;
#   4. the luminous, tinted-luminous, ethereal and reverse recipes craft, and
#      the stick controls leave the result empty; every one of the 28
#      full-cube recipes is crafted against a jar-derived oracle table
#      (result id/count, grid empty after taking, inventory grew, ingredients
#      consumed), and a stick control stays empty; SELFTEST=recipes inverts
#      one conversion row and must fail;
#   5. all 24 cube block items are `/give`-able (and the one-way pair too),
#      the two creative tabs list 123 entries (24 cubes + 96 shapes + 2
#      one-way), and the block items place;
#   6. unknown ids are refused.
#
# COUNTERFACTUAL=1 runs the vanilla differential instead: vanilla glass drops
# nothing without silk and itself with silk, vanilla tinted glass drops itself
# without silk, and none of them ever drops a Glassential item. NEGATIVE=1
# (with COUNTERFACTUAL=1) asserts that vanilla tinted glass drops a Glassential
# item, so the run MUST fail — proving the drop assertion can fail.
# NEGATIVE=signal stops at the redstone phase and asserts that the lamp beside
# redstone glass is dark, so that run MUST fail too — proving the signal
# assertion can fail.
# SELFTEST=1 is the counterfactual's negative leg in one flag
# (`COUNTERFACTUAL=1 NEGATIVE=1`): the run MUST exit non-zero.
#
# STATUS (2026-11-18, SDK 0b14f8a): the port is one flat `.hmod`
# (`glassential.hmod`) carrying the content *and* the server half, and a native `.hmod` cannot
# load its code on an unmodded game. So `GAME=` must name a game the launcher built with this
# package:
#
#   horizon-launcher native-build ports/glassential --instance <i> --trust-native-code
#
# `horizon-launcher` is not installed on the campaign box and no game exists at `0b14f8a`, so
# this script's last verified runs are the retired bundle's (`ports/_shared/evidence/glassential/`,
# 0.1.0, `e2e*.log`); the run recorded with a launcher build is the next slice's first job.
# `CONTROL_GAME=` optionally names a game *without* the package: the counterfactual leg then
# restarts it in its own world, so the vanilla differential runs on a binary that cannot
# possibly answer for Glassential. `DEV_MOD=1` adds `--dev-mod glassential.hmod` for a
# source-built game — that loads the *content* only, so the redstone and smart-glass phases
# are not proved by such a run.
set -euo pipefail
export LC_ALL=C

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/glassential
# The control binary is the shared one at the campaign pin (same protocol as a launcher build).
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-ee172b7/horizon-ctl}
# No default: only a launcher-built game carries this package's code.
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.4.1}}
SOCK=${SOCK:-/tmp/opencode/glassential-e2e.sock}
COUNTERFACTUAL=${COUNTERFACTUAL:-0}
NEGATIVE=${NEGATIVE:-0}
SELFTEST=${SELFTEST:-0}
DEV_MOD=${DEV_MOD:-0}
WORLD=GlassentialE2E
CONTROL_WORLD=GlassentialControlE2E

if [ "$SELFTEST" = 1 ]; then
    COUNTERFACTUAL=1
    [ "$NEGATIVE" = 0 ] && NEGATIVE=1
fi

DEV_ARGS=()
[ "$DEV_MOD" = 1 ] && DEV_ARGS=(--dev-mod "$PORT/glassential.hmod")

[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -n "$GAME" ] || {
    echo "GAME=<launcher-built horizon-client> is required: a native .hmod's code is compiled" >&2
    echo "in by horizon-launcher native-build, so an unmodded game answers no Glassential hook." >&2
    exit 1
}
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -z "$CONTROL_GAME" ] || [ -x "$CONTROL_GAME" ] || { echo "missing control horizon-client: $CONTROL_GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/glassential.hmod" ] || { echo "missing package: $PORT/glassential.hmod (run cargo horizon-mod build)" >&2; exit 1; }

GLASSES=(
    glass_dark_ethereal glass_dark_ethereal_reverse glass_ethereal
    glass_ethereal_reverse glass_ghostly colorable_glass
    colorable_stained_glass glass_light glass_light_tinted glass_redstone
    glass_redstone_tinted smart_glass obsidian_glass stone_glass
    sandstone_glass ice_glass iron_glass gravity_glass clear_fluid_glass
    clear_fluid_fake_glass glass_lava_lamp glass_lava_lamp_tinted
    glass_glowstone_lamp glass_glowstone_lamp_tinted
)
LUMINOUS=(
    glass_light glass_light_tinted glass_lava_lamp glass_lava_lamp_tinted
    glass_glowstone_lamp glass_glowstone_lamp_tinted
)

SCRATCH=$(mktemp -d /tmp/opencode/glassential-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
rm -f "$SOCK"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
say() { echo "+ $*"; }
count_item() { ctl inventory | jq -r --arg i "$1" '.counts[$i] // 0'; }
block_state() { ctl block "$1" "$2" "$3" | jq -r '.block // "unknown"'; }
full_state() { ctl block "$1" "$2" "$3" | jq -r '.state // "unknown"'; }
light_at() { ctl light "$1" "$2" "$3" "$1" "$2" "$3" | jq -r '.block'; }
prop() { echo "$1" | grep -o "$2=[a-z]*" | head -1 | cut -d= -f2 || true; }
assert_prop() {
    local state=$1 key=$2 want=$3 got
    got=$(prop "$state" "$key")
    [ "$got" = "$want" ] || fail "$state: $key is '$got', expected '$want'"
}
end() { ctl command "execute in minecraft:the_end run $1"; }

SHOT_DIR=${SHOT_DIR:-$SCRATCH}
mkdir -p "$SHOT_DIR"
probe_rgb() { # probe_rgb PNG DX DY [RAD] -> "r g b" averaged over (2 RAD+1)^2 at the centre + (DX, DY)
    # Never the exact centre: the crosshair is drawn there and would dominate it.
    python3 - "$1" "$2" "$3" "${4:-10}" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
cx, cy = w // 2 + int(sys.argv[2]), h // 2 + int(sys.argv[3])
rad = int(sys.argv[4])
px = im.load()
rs = gs = bs = n = 0
for yy in range(cy - rad, cy + rad + 1):
    for xx in range(cx - rad, cx + rad + 1):
        r, g, b = px[xx, yy]
        rs += r; gs += g; bs += b; n += 1
print(rs // n, gs // n, bs // n)
PY
}

cleanup() {
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
}
finish() { local rc=$?; cleanup; echo "EXIT:$rc"; return $rc; }
trap finish EXIT

say "launch (offscreen renderer, creative): $GAME, world $WORLD"
"$CTL" --socket "$SOCK" launch \
    --game "$GAME" --world "$WORLD" --seed 20261105 --creative --offscreen --wait \
    --game-dir "$SCRATCH/game" --resources "$RES" "${DEV_ARGS[@]}"
ctl wait-ready 180

# The End platform every phase builds on, in whichever game is running.
arena() {
    say "The End platform at y=79 and an empty box above it"
    end "forceload add -16 -16 80 20"
    end "tp @s 0.5 80 2.5"
    ctl wait 40
    end "fill -16 79 -16 80 79 20 minecraft:stone"
    for y in 80 88 96 104 112 120; do
        end "fill -16 $y -16 80 $(( y + 7 > 120 ? 120 : y + 7 )) 20 minecraft:air"
    done
    end "kill @e[type=minecraft:item]"
    end "kill @e[type=minecraft:ender_dragon]"
    end "kill @e[type=minecraft:end_crystal]"
    end "difficulty peaceful"
    end "tp @s 0.5 80 2.5"
    ctl wait 10
    ctl close >/dev/null 2>&1 || true
    ctl wait 3
}
arena

# Start another build in its own world: the counterfactual's differential is the one leg that
# must also run where Glassential cannot answer, when CONTROL_GAME names such a game.
start_in() { # start_in WORLD GAME
    say "launch $2 in world $1"
    "$CTL" --socket "$SOCK" launch \
        --game "$2" --world "$1" --seed 20261105 --creative --offscreen --wait \
        --game-dir "$SCRATCH/game" --resources "$RES"
    ctl wait-ready 180
    arena
}

# ---------------------------------------------------------------- state bind
say "all 24 default states bind"
for i in "${!GLASSES[@]}"; do
    ctl setblock "$i" 80 0 "glassential:${GLASSES[$i]}" >/dev/null || fail "setblock glassential:${GLASSES[$i]} failed"
done
ctl wait 10
for i in "${!GLASSES[@]}"; do
    got=$(block_state "$i" 80 0)
    [ "$got" = "glassential:${GLASSES[$i]}" ] || fail "x=$i reads '$got', expected glassential:${GLASSES[$i]}"
done
echo "24/24 default states bound"

say "the boolean states bind: colorable lit, and smart glass' powered is owned by the panel"
# An isolated pane keeps its default `powered=false`; the pane at x=11 sits
# beside the redstone glass at x=10 and is frosted by it (slice 2's signal
# source), and a hand-set `powered=true` without a signal is cleared on the
# next level tick, because the panel owns that state now.
ctl setblock 35 80 0 glassential:smart_glass >/dev/null || fail "setblock isolated smart glass failed"
ctl setblock 30 80 0 "glassential:smart_glass[powered=true]" >/dev/null || fail "smart powered=true failed"
ctl setblock 31 80 0 "glassential:colorable_glass[lit=true]" >/dev/null || fail "colorable lit=true failed"
ctl setblock 32 80 0 "glassential:colorable_stained_glass[lit=true]" >/dev/null || fail "colorable stained lit=true failed"
ctl wait 8
assert_prop "$(full_state 35 80 0)" powered false
assert_prop "$(full_state 11 80 0)" powered true
assert_prop "$(full_state 30 80 0)" powered false
assert_prop "$(full_state 31 80 0)" lit true
assert_prop "$(full_state 32 80 0)" lit true
colorable=$(full_state 5 80 0)
assert_prop "$colorable" lit false
echo "smart glass: default clear at x=35, frosted beside the redstone glass at x=11, a hand-set powered=true cleared at x=30; colorable lit binds"

say "both clear-fluid glasses bind all 64 connection states"
# Two cells apart in x and y: the six booleans are *derived* from the block beside each
# face (the connection phase below), so a touching pair would recompute each other's
# state and this phase would no longer be reading what it wrote.
for block in clear_fluid_glass clear_fluid_fake_glass; do
    base=40
    [ "$block" = clear_fluid_fake_glass ] && base=60
    for mask in $(seq 0 63); do
        x=$(( base + 2 * (mask % 8) ))
        y=$(( 90 + 2 * (mask / 8) ))
        up=$(( (mask >> 0) & 1 )); down=$(( (mask >> 1) & 1 ))
        east=$(( (mask >> 2) & 1 )); west=$(( (mask >> 3) & 1 ))
        north=$(( (mask >> 4) & 1 )); south=$(( (mask >> 5) & 1 ))
        state="glassential:${block}[up=$([ "$up" = 1 ] && echo true || echo false),down=$([ "$down" = 1 ] && echo true || echo false),east=$([ "$east" = 1 ] && echo true || echo false),west=$([ "$west" = 1 ] && echo true || echo false),north=$([ "$north" = 1 ] && echo true || echo false),south=$([ "$south" = 1 ] && echo true || echo false)]"
        ctl setblock "$x" "$y" 0 "$state" >/dev/null || fail "setblock $block mask $mask failed"
    done
done
ctl wait 10
for block in clear_fluid_glass clear_fluid_fake_glass; do
    base=40
    [ "$block" = clear_fluid_fake_glass ] && base=60
    for mask in $(seq 0 63); do
        x=$(( base + 2 * (mask % 8) ))
        y=$(( 90 + 2 * (mask / 8) ))
        got=$(full_state "$x" "$y" 0)
        for pair in "up:$(( (mask >> 0) & 1 ))" "down:$(( (mask >> 1) & 1 ))" "east:$(( (mask >> 2) & 1 ))" "west:$(( (mask >> 3) & 1 ))" "north:$(( (mask >> 4) & 1 ))" "south:$(( (mask >> 5) & 1 ))"; do
            key=${pair%%:*}; bit=${pair##*:}
            want=$([ "$bit" = 1 ] && echo true || echo false)
            assert_prop "$got" "$key" "$want"
        done
    done
done
echo "128/128 clear-fluid states bind (64 per glass); 153 distinct states in all"

# -------------------------------------------------------- the colour-able painter
# Upstream keeps one `ColorableGlassBlockEntity` (a `GlassSettings` record:
# colour, light, redstone, pass-through, invisible) on the twelve colour-able
# blocks, and a `BlockColors` handler tints the model with its colour at the
# position (`ClientModEvents.java:88-93`). The pin's block tint source cannot
# read a block entity, so the two full cubes draw through `block_entity_submit`
# instead (`render_shape: ENTITYBLOCK_ANIMATED`) and the brush writes `Color`
# through `/data merge block`'s own path (`support::Colorable`; the pure rule is
# `src/paint.rs`). This phase proves the colour half: the block entity stores
# the brush's colour and the drawn cube wears it. Dynamic light emission,
# pass-through collision and the painter's GUI stay gaps.
say "the brush paints colour-able glass: the block entity stores the colour and the cube wears it"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock painted colour-able glass failed"
ctl setblock 76 80 10 glassential:colorable_stained_glass >/dev/null || fail "setblock unpainted control failed"
ctl wait 3
block_data() { # X Y Z FIELD -> the value text, or "none"
    # /data replies go to chat and `ctl messages` is newest first: the reply is the
    # newest line. A missing element is vanilla's `tag doesn't exist` error.
    ctl command "data get block $1 $2 $3 $4" >/dev/null 2>&1 || true
    ctl wait 1 >/dev/null
    local line
    line=$(ctl messages 4 | jq -r '.chat[]' | head -1)
    case "$line" in
        *"has the following block data: "*) printf '%s\n' "${line#*has the following block data: }" ;;
        *) printf 'none\n' ;;
    esac
}
give_brush() { # COLOUR
    give_brush_with "Color:$1"
}
give_brush_with() { # CUSTOM_DATA
    ctl command "clear @s" >/dev/null
    ctl command "give @s glassential:glass_painter[minecraft:custom_data={$1}]" >/dev/null \
        || fail "give the brush with $1 failed"
    ctl wait 2
    [ "$(count_item glassential:glass_painter)" -ge 1 ] \
        || fail "the brush with $1 is not in the inventory"
    ctl select glassential:glass_painter >/dev/null || fail "cannot select the brush"
    ctl wait 2
}
paint_at() { # X Y Z
    ctl tp "$1.5" 80 "$(( $3 + 2 )).5" >/dev/null || fail "tp for the paint failed"
    ctl wait 3
    ctl look-at "$1.5" "$2.5" "$3.5" >/dev/null || true
    ctl wait 2
    ctl interact "$1" "$2" "$3" >/dev/null || fail "paint interact at $1 $2 $3 failed"
    ctl wait 4
}
paint_shot() { # X Y Z PNG
    # Empty hand: the held brush is drawn into the frame and its own texture is
    # red-dominant (measured: a constant 20,964 red pixels in both the blue and
    # the control frame), which would swamp the block's tint.
    ctl command "clear @s" >/dev/null
    ctl tp "$1.5" 80 "$(( $3 + 2 )).5" >/dev/null || fail "tp for the paint shot failed"
    ctl wait 3
    ctl look-at "$1.5" "$2.5" "$3.5" >/dev/null || true
    ctl wait 6
    # Re-anchor: a creative player falls after a tp, so the camera would
    # otherwise be lower than the aimed height by now.
    ctl tp "$1.5" 80 "$(( $3 + 2 )).5" >/dev/null || fail "tp re-anchor for the paint shot failed"
    ctl look-at "$1.5" "$2.5" "$3.5" >/dev/null || true
    ctl wait 1
    ctl screenshot "$SHOT_DIR/$4" >/dev/null || fail "paint screenshot $4 failed"
}
control_color=$(block_data 76 80 10 Color)
[ "$control_color" = "none" ] || fail "the unpainted control already carries Color=$control_color"
give_brush 16711680
paint_at 76 80 6
red_color=$(block_data 76 80 6 Color)
echo "after the red brush: Color=$red_color"
[ "$red_color" = "16711680" ] || fail "the block entity stored $red_color, expected 16711680 (red)"
paint_shot 76 80 6 paint-red.png
read -r red_r red_g red_b <<< "$(probe_rgb "$SHOT_DIR/paint-red.png" 0 -60)"
echo "red-painted patch RGB: $red_r $red_g $red_b"
awk -v r="$red_r" -v g="$red_g" -v b="$red_b" 'BEGIN{exit !(r - g > 25 && r - b > 25)}' \
    || fail "the red-painted cube did not read red-dominant (RGB $red_r $red_g $red_b)"
give_brush 255
paint_at 76 80 6
blue_color=$(block_data 76 80 6 Color)
echo "after the blue brush: Color=$blue_color"
[ "$blue_color" = "255" ] || fail "the block entity stored $blue_color, expected 255 (blue)"
paint_shot 76 80 6 paint-blue.png
read -r blue_r blue_g blue_b <<< "$(probe_rgb "$SHOT_DIR/paint-blue.png" 0 -60)"
echo "blue-painted patch RGB: $blue_r $blue_g $blue_b"
awk -v r="$blue_r" -v g="$blue_g" -v b="$blue_b" 'BEGIN{exit !(b - r > 25 && b - g > 25)}' \
    || fail "the blue-painted cube did not read blue-dominant (RGB $blue_r $blue_g $blue_b)"
# The control is sampled through translucent glass at a fixed pixel offset, so
# whatever stands behind it is part of the reading: the End sky read 135 97 153
# (purple) in run 50143279459, 69 78 69 in 0.2.12's run and 104 82 116 in
# 50387519117, where a single stone column at z=9 was too narrow/short for the
# sampled ray. A full wall behind the control makes the sample deterministic;
# the painted cubes' shots look the other way and are unaffected by it.
for y in $(seq 80 86); do
    for x in 75 76 77; do
        ctl setblock "$x" "$y" 9 minecraft:stone >/dev/null || fail "setblock control backdrop failed"
    done
done
paint_shot 76 80 10 paint-control.png
read -r control_r control_g control_b <<< "$(probe_rgb "$SHOT_DIR/paint-control.png" 0 -60)"
echo "unpainted control patch RGB: $control_r $control_g $control_b"
# The control is sampled through translucent glass, so its background is part of
# the reading: require it to be neither red- nor blue-dominant (the two tints the
# painted cube was just asserted for), not an absolute neutral band.
awk -v r="$control_r" -v g="$control_g" -v b="$control_b" 'BEGIN{exit !(!(r - g > 25 && r - b > 25) && !(b - r > 25 && b - g > 25))}' \
    || fail "the unpainted control read red- or blue-dominant (RGB $control_r $control_g $control_b); the tint assertion cannot distinguish"
if [ "$SELFTEST" = 1 ]; then
    # The inverted default-colour assertion: the painted block is claimed to
    # still read GlassSettings.DEFAULT (white). It is blue, so this must fail.
    [ "$blue_color" = "16777215" ] || fail "SELFTEST painter (selftest, must fail): the painted block read $blue_color, not the default white; the inverted assertion did not observe its false premise"
    fail "SELFTEST painter (selftest, must fail): the painted block read the default white as asserted"
fi
echo "the brush's colour is stored on the block entity and the cube draws it; the unpainted control stays neutral"
# Leave the world as it was: the later phases' rigs are not part of this family,
# and a leftover block-entity cube must not change their sampled scene.
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 76 80 10 minecraft:air >/dev/null
for y in $(seq 80 86); do
    for x in 75 76 77; do
        ctl setblock "$x" "$y" 9 minecraft:air >/dev/null
    done
done
ctl wait 2

# --------------------------------------- the colour-able shapes' own tint
# The ten non-cube colour-able shapes keep their colour in the same block
# entity, but their models are not vanilla's tinted path: the pin's block tint
# source cannot read a block entity, so `support::Colorable` draws each shape's
# own blockstate-selected models in `block_entity_submit` with the stored
# colour as the tint (`src/shape_draw.rs` over the generated
# `src/shape_models.rs`; the declarations carry `render_shape:
# ENTITYBLOCK_ANIMATED` so the static model is left out). The double slab is a
# full cube, so the same sampled patch as the cube phase above applies.
say "a painted colour-able shape draws its own model with the stored colour"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 "glassential:colorable_stained_glass_slab[type=double]" >/dev/null || fail "setblock the colour-able shape failed"
ctl setblock 76 80 10 "glassential:colorable_stained_glass_slab[type=double]" >/dev/null || fail "setblock the shape control failed"
ctl setblock 76 80 9 minecraft:stone >/dev/null || fail "setblock the shape control backdrop failed"
ctl setblock 76 81 9 minecraft:stone >/dev/null || fail "setblock the shape control backdrop failed"
ctl setblock 76 82 9 minecraft:stone >/dev/null || fail "setblock the shape control backdrop failed"
ctl wait 3
shape_control_color=$(block_data 76 80 10 Color)
[ "$shape_control_color" = "none" ] || fail "the unpainted shape control already carries Color=$shape_control_color"
give_brush 16711680
paint_at 76 80 6
shape_color=$(block_data 76 80 6 Color)
echo "after the red brush on the shape: Color=$shape_color"
[ "$shape_color" = "16711680" ] || fail "the shape block entity stored $shape_color, expected 16711680 (red)"
paint_shot 76 80 6 shape-red.png
read -r shape_r shape_g shape_b <<< "$(probe_rgb "$SHOT_DIR/shape-red.png" 0 -60)"
echo "red-painted shape patch RGB: $shape_r $shape_g $shape_b"
# On the 26.4.1 renderer the double slab's tinted patch reads 67 45 45
# (red-dominant by 22 over both channels), while the unpainted control stays
# neutral (r-g negative); a 12-point margin keeps the missing-tint failure
# while tolerating the slab's lighting/exposure.
awk -v r="$shape_r" -v g="$shape_g" -v b="$shape_b" 'BEGIN{exit !(r - g > 12 && r - b > 12)}' \
    || fail "the red-painted shape did not read red-dominant (RGB $shape_r $shape_g $shape_b)"
paint_shot 76 80 10 shape-control.png
read -r shape_cr shape_cg shape_cb <<< "$(probe_rgb "$SHOT_DIR/shape-control.png" 0 -60)"
echo "unpainted shape control patch RGB: $shape_cr $shape_cg $shape_cb"
awk -v r="$shape_cr" -v g="$shape_cg" -v b="$shape_cb" 'BEGIN{exit !(!(r - g > 25 && r - b > 25) && !(b - r > 25 && b - g > 25))}' \
    || fail "the unpainted shape control read red- or blue-dominant (RGB $shape_cr $shape_cg $shape_cb); the tint assertion cannot distinguish"
if [ "$SELFTEST" = shapes-tint ]; then
    # The inverted default-colour assertion: the painted shape is claimed to
    # still read GlassSettings.DEFAULT (white). It is red, so this must fail.
    [ "$shape_color" = "16777215" ] || fail "SELFTEST shapes-tint (selftest: must fail): the painted shape read $shape_color, not the default white; the inverted assertion did not observe its false premise"
    fail "SELFTEST shapes-tint (selftest: must fail): the painted shape read the default white as asserted"
fi
echo "the colour-able shapes draw their own models with the stored colour; the unpainted control stays neutral"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 76 80 10 minecraft:air >/dev/null
ctl setblock 76 80 9 minecraft:air >/dev/null
ctl setblock 76 81 9 minecraft:air >/dev/null
ctl setblock 76 82 9 minecraft:air >/dev/null
ctl wait 2

# ------------------------------------- the colour-able settings' light half
# Upstream stores `GlassSettings.light` (`LightMode` none/light/dark) on the
# same block entity, mirrors it into the `lit`/`dark` states and answers 15 from
# `ColorableGlassBlock.getLightEmission` for LIGHT. At this pin the emission is
# the `light_emission` Part hook, which the light engine asks only for a block
# declaring `dynamic_light` (all twelve colour-able declarations do); its answer
# is kept until the state changes, so the paint mirrors the mode into `lit` (the
# two cubes declare it) and also calls `LevelRef::check_light` (a shape has no
# state property to change). The rule is `src/light.rs`.
say "a brush carrying a light setting makes the painted block emit light"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the light-able glass failed"
# The control sits 36 blocks away: block light falls by one a block, so a
# neighbouring control would read the painted block's spill, not darkness.
ctl setblock 40 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the light control failed"
ctl wait 3
light_before=$(light_at 76 80 6)
control_before=$(light_at 40 80 6)
echo "before the light brush: block $light_before, control $control_before"
[ "$light_before" = "0" ] || fail "the unpainted colour-able block already emits $light_before"
[ "$control_before" = "0" ] || fail "the unpainted control already emits $control_before"
give_brush_with 'Color:16711680,Light:"light"'
paint_at 76 80 6
ctl wait 10
light_after=$(light_at 76 80 6)
control_after=$(light_at 40 80 6)
light_data=$(block_data 76 80 6 Light | tr -d '"')
echo "after the light brush: block $light_after (Light=$light_data), control $control_after"
[ "$light_data" = "light" ] || fail "the block entity stored Light=$light_data, expected light"
[ "$light_after" = "f" ] || fail "the painted block emits '$light_after', expected 'f' (15)"
[ "$control_after" = "0" ] || fail "the unpainted control emits $control_after, expected 0"
if [ "$SELFTEST" = light ]; then
    # The inverted assertion: the *control* is claimed to emit the painted level.
    [ "$control_after" = "$light_after" ] || fail "SELFTEST light (selftest: must fail): the unpainted control read $control_after, not the painted $light_after; the inverted assertion did not observe its false premise"
    fail "SELFTEST light (selftest: must fail): the control emitted the painted level as asserted"
fi
echo "the brush's light setting is stored on the block entity and the painted block emits 15; the unpainted control stays dark"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 40 80 6 minecraft:air >/dev/null
ctl wait 2

# --------------------------------- the colour-able shapes' light half
# The ten shapes declare the same `lit` state property as the two cubes
# (`ColorableGlass.addProperties` adds it to every colour-able class), so a
# paint's mirror is a real block-state edit and the light engine re-asks the
# `light_emission` Part for the new state. 0.2.16's measured gap: the shapes
# stored `Light` but had no state property, so `check_light` alone never
# refreshed the stored answer. The rig is the cube phase's: the painted block
# and an unpainted control 36 blocks away (block light falls one per block).
say "a brush carrying a light setting makes the painted colour-able shape emit light"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 "glassential:colorable_stained_glass_slab[type=double]" >/dev/null || fail "setblock the light-able shape failed"
ctl setblock 40 80 6 "glassential:colorable_stained_glass_slab[type=double]" >/dev/null || fail "setblock the shape light control failed"
ctl wait 3
shape_light_before=$(light_at 76 80 6)
shape_control_before=$(light_at 40 80 6)
echo "before the shape light brush: shape $shape_light_before, control $shape_control_before"
[ "$shape_light_before" = "0" ] || fail "the unpainted colour-able shape already emits $shape_light_before"
[ "$shape_control_before" = "0" ] || fail "the unpainted shape control already emits $shape_control_before"
give_brush_with 'Color:16711680,Light:"light"'
paint_at 76 80 6
ctl wait 10
shape_light_after=$(light_at 76 80 6)
shape_control_after=$(light_at 40 80 6)
shape_state=$(full_state 76 80 6)
shape_light_data=$(block_data 76 80 6 Light | tr -d '"')
echo "after the shape light brush: shape $shape_light_after (Light=$shape_light_data, $shape_state), control $shape_control_after"
[ "$shape_light_data" = "light" ] || fail "the shape block entity stored Light=$shape_light_data, expected light"
assert_prop "$shape_state" lit true
[ "$shape_light_after" = "f" ] || fail "the painted shape emits '$shape_light_after', expected 'f' (15)"
[ "$shape_control_after" = "0" ] || fail "the unpainted shape control emits $shape_control_after, expected 0"
if [ "$SELFTEST" = light-shape ]; then
    # The inverted assertion: the *control* is claimed to emit the painted level.
    [ "$shape_control_after" = "$shape_light_after" ] || fail "SELFTEST light-shape (selftest: must fail): the unpainted control read $shape_control_after, not the painted $shape_light_after; the inverted assertion did not observe its false premise"
    fail "SELFTEST light-shape (selftest: must fail): the control emitted the painted level as asserted"
fi
echo "the brush's light setting is stored on the shape block entity, its lit state mirrors it and the painted shape emits 15; the unpainted control stays dark"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 40 80 6 minecraft:air >/dev/null
ctl wait 2

# ------------------------------------------------------ the painter's GUI
# Upstream opens `GlassPainterScreen` on the brush's right click and its Apply
# sends the settings to the server, which stores them on the held brush
# (`GlassPainterItem`/`GlassPainterPacket`). Here the screen is the pin's mod
# screen (`mod_screen_open`), drawn and clicked by `support::PainterUi` over the
# pure layout in `src/painter.rs`; Apply sends `/glassential painter ...`, whose
# server half writes the brush's `minecraft:custom_data`. The control opens the
# same screen and presses Apply without touching a control: it must keep the
# brush's stored settings (not re-seed them to the defaults).
say "the painter's GUI edits the brush and Apply stores its settings"
item_field() { # KEY -> the value text of the newest SelectedItem reply, or "none"
    ctl command "data get entity @s SelectedItem" >/dev/null 2>&1 || true
    ctl wait 1 >/dev/null
    local value
    # Newest first; SNBT may put a space after the colon, and a long component
    # list could wrap, so every recent line is searched.
    value=$(ctl messages 8 | jq -r '.chat[]' | grep -oE "$1: *[^,}]*" | head -1 | cut -d: -f2- | tr -d '" ' || true)
    printf '%s\n' "${value:-none}"
}
open_painter() {
    # Nothing in reach along the crosshair: a click on a colour-able block would
    # paint instead of opening the screen.
    ctl look 0 -90 >/dev/null || fail "cannot look away before opening the painter"
    ctl wait 2 >/dev/null
    ctl use-item >/dev/null || fail "use-item did not use the brush"
    ctl wait 6 >/dev/null
    local screen
    screen=$(ctl screen | jq -r '.screen')
    [ "$screen" = "mod" ] || fail "the painter screen did not open (screen=$screen)"
}
ctl command "gamemode creative @s" >/dev/null
give_brush_with 'Color:16711680,Light:"none"'
open_painter
# The layout is src/painter.rs's: the hue slider's middle (126,59 -> hue 0.5),
# the field (62,31 -> saturation 0.5, value 0.9), the light button
# (centre 178,58) and Apply (centre 57,158).
ctl screenshot "$SHOT_DIR/painter-gui-open.png" >/dev/null || fail "the painter GUI screenshot failed"
ctl click-at 126 59 >/dev/null || fail "the hue click failed"
ctl wait 2 >/dev/null
ctl click-at 62 31 >/dev/null || fail "the colour field click failed"
ctl wait 2 >/dev/null
ctl click-at 178 58 >/dev/null || fail "the light toggle click failed"
ctl wait 2 >/dev/null
ctl screenshot "$SHOT_DIR/painter-gui-picked.png" >/dev/null || fail "the picked painter GUI screenshot failed"
ctl click-at 57 158 >/dev/null || fail "the Apply click failed"
ctl wait 6 >/dev/null
[ "$(ctl screen | jq -r '.screen')" = "playing" ] || fail "the painter screen did not close after Apply"
gui_color=$(item_field Color)
gui_light=$(item_field Light)
echo "after the GUI: Color=$gui_color Light=$gui_light"
# hue 0.5, saturation 0.5, value 0.9 -> 0x72E5E5 = 7529957.
[ "$gui_color" = "7529957" ] || fail "the GUI stored Color=$gui_color, expected 7529957 (hue 0.5 at half saturation, value 0.9)"
[ "$gui_light" = "light" ] || fail "the GUI stored Light=$gui_light, expected light"
# The GUI-configured brush paints: the block entity agrees with the brush.
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the GUI-painted glass failed"
paint_at 76 80 6
gui_block_color=$(block_data 76 80 6 Color)
gui_block_light=$(block_data 76 80 6 Light | tr -d '"')
echo "the GUI brush painted: block Color=$gui_block_color Light=$gui_block_light"
[ "$gui_block_color" = "7529957" ] || fail "the painted block stored Color=$gui_block_color, expected 7529957"
[ "$gui_block_light" = "light" ] || fail "the painted block stored Light=$gui_block_light, expected light"
paint_shot 76 80 6 painter-gui-tint.png
read -r gui_r gui_g gui_b <<< "$(probe_rgb "$SHOT_DIR/painter-gui-tint.png" 0 -60)"
echo "GUI-painted patch RGB: $gui_r $gui_g $gui_b"
# 0x72E5E5 is cyan: green and blue both dominate red.
awk -v r="$gui_r" -v g="$gui_g" -v b="$gui_b" 'BEGIN{exit !(g - r > 25 && b - r > 25)}' \
    || fail "the GUI-painted cube did not read hue-dominant (RGB $gui_r $gui_g $gui_b)"
ctl setblock 76 80 6 minecraft:air >/dev/null
# The no-click control: Apply without touching a control keeps the old settings.
give_brush_with 'Color:16711680,Light:"none"'
open_painter
ctl click-at 57 154 >/dev/null || fail "the control's Apply click failed"
ctl wait 6 >/dev/null
control_color=$(item_field Color)
control_light=$(item_field Light)
echo "the unclicked control brush: Color=$control_color Light=$control_light"
[ "$control_color" = "16711680" ] || fail "the unclicked brush changed its Colour to $control_color"
[ "$control_light" = "none" ] || fail "the unclicked brush changed its Light to $control_light"
if [ "$SELFTEST" = painter-gui ]; then
    # The inverted assertion: the unclicked brush is claimed to have changed.
    [ "$control_color" != "16711680" ] || fail "SELFTEST painter-gui (selftest: must fail): the unclicked brush kept Color=$control_color; the inverted assertion did not observe its false premise"
    fail "SELFTEST painter-gui (selftest: must fail): the unclicked brush changed as asserted"
fi
if [ "$SELFTEST" = painter-hsv ]; then
    # The inverted assertion: the HSV-picked brush is claimed to have kept its
    # previous colour (16711680) instead of the field's 4161407.
    [ "$gui_color" = "16711680" ] || fail "SELFTEST painter-hsv (selftest: must fail): the brush did not keep Color=16711680 (read $gui_color); the inverted assertion did not observe its false premise"
    fail "SELFTEST painter-hsv (selftest: must fail): the brush kept its previous colour as asserted"
fi
echo "the GUI stores the clicked settings on the brush, and an unclicked one keeps its own"
ctl wait 2

# ------------------------------------------------------ the painter's picker drag
# Upstream marks `draggingPicker`/`draggingHue` on press and follows
# `mouseDragged` (`GlassPainterScreen.java:304-362`), so one held click keeps
# painting and the release position is the stored one. `ctl drag-at` presses at
# the first GUI point, moves through the others and releases at the last.
say "the painter's field and hue slider follow a held drag"
give_brush_with 'Color:16711680,Light:"none"'
open_painter
# The hue slider: press its top (hue 0) and release at its middle (hue 0.5).
# One value per click would keep hue 0 (red); the release position is cyan.
ctl drag-at 126 24 126 40 126 59 >/dev/null || fail "the hue drag failed"
ctl wait 2 >/dev/null
ctl screenshot "$SHOT_DIR/painter-gui-drag.png" >/dev/null || fail "the dragged painter GUI screenshot failed"
ctl click-at 57 158 >/dev/null || fail "the Apply click after the hue drag failed"
ctl wait 6 >/dev/null
hue_drag_color=$(item_field Color)
echo "after the hue drag: Color=$hue_drag_color"
# hue 0.5, saturation 1, value 1 -> 0x00FFFF = 65535.
[ "$hue_drag_color" = "65535" ] || fail "the hue drag stored Color=$hue_drag_color, expected 65535 (the release hue, not the press)"
# The field: press its top-left (saturation 0, value 1 = white) and release at
# (62,31) (saturation 0.5, value 0.9), keeping hue 0.5 from the brush.
open_painter
ctl drag-at 12 24 40 27 62 31 >/dev/null || fail "the field drag failed"
ctl wait 2 >/dev/null
ctl click-at 57 158 >/dev/null || fail "the Apply click after the field drag failed"
ctl wait 6 >/dev/null
drag_color=$(item_field Color)
echo "after the field drag: Color=$drag_color"
# hue 0.5, saturation 0.5, value 0.9 -> 0x72E5E5 = 7529957.
[ "$drag_color" = "7529957" ] || fail "the field drag stored Color=$drag_color, expected 7529957 (the release position, not the press)"
if [ "$SELFTEST" = painter-drag ]; then
    # The inverted assertion: the drag is claimed to have stored the press position.
    [ "$drag_color" = "16777215" ] || fail "SELFTEST painter-drag (selftest: must fail): the drag stored Color=$drag_color, not the press position 16777215; the inverted assertion did not observe its false premise"
    fail "SELFTEST painter-drag (selftest: must fail): the drag stored the press position as asserted"
fi
echo "a held drag stores the release position, and a hue drag follows too"

# ------------------------------------------------------ the brush's eyedropper
# Upstream's shift+right-click copies a block into the brush
# (`GlassPainterItem.useOn`'s shift branch): from colour-able glass its whole
# `GlassSettings`, from any other block only a tint/map colour. The brush's
# `use_on` Part reads the block entity (or the state's `MapColor` id decoded to
# RGB through `block_state_map_color_rgba`) and writes the held brush through
# `ItemPlace::PlayerHand::edit` (`support::eyedrop`). Upstream's `BlockColors`
# tint handler (step 1) stays a gap: the pin's tint read is client-only.
say "the brush's eyedropper copies a painted block's settings on a sneak click"
sneak_at() { # X Y Z
    ctl tp "$1.5" 80 "$(( $3 + 2 )).5" >/dev/null || fail "tp for the sneak click failed"
    ctl wait 3
    ctl look-at "$1.5" "$2.5" "$3.5" >/dev/null || true
    ctl wait 2
    ctl interact "$1" "$2" "$3" --sneak >/dev/null || fail "sneak interact at $1 $2 $3 failed"
    ctl wait 4
}
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the eyedropper source failed"
give_brush_with 'Color:255,Light:"light",Redstone:7,Pass:"players",Invisible:1'
paint_at 76 80 6
src_color=$(block_data 76 80 6 Color)
src_light=$(block_data 76 80 6 Light | tr -d '"')
src_redstone=$(block_data 76 80 6 Redstone)
src_pass=$(block_data 76 80 6 Pass | tr -d '"')
echo "the eyedropper source: Color=$src_color Light=$src_light Redstone=$src_redstone Pass=$src_pass"
[ "$src_color" = "255" ] && [ "$src_light" = "light" ] && [ "$src_redstone" = "7" ] && [ "$src_pass" = "players" ] \
    || fail "the source block did not store the brush's settings (Color=$src_color Light=$src_light Redstone=$src_redstone Pass=$src_pass)"
give_brush_with 'Area:1b'   # unconfigured (no Color), but carrying an area flag
[ "$(item_field Color)" = "none" ] || fail "the eyedropper brush was already configured"
sneak_at 76 80 6
eye_color=$(item_field Color)
eye_light=$(item_field Light)
eye_redstone=$(item_field Redstone)
eye_pass=$(item_field Pass)
eye_area=$(item_field Area)
echo "after the eyedropper: Color=$eye_color Light=$eye_light Redstone=$eye_redstone Pass=$eye_pass Area=$eye_area"
[ "$eye_color" = "255" ] || fail "the eyedropper stored Color=$eye_color, expected 255"
[ "$eye_light" = "light" ] || fail "the eyedropper stored Light=$eye_light, expected light"
[ "$eye_redstone" = "7" ] || fail "the eyedropper stored Redstone=$eye_redstone, expected 7"
[ "$eye_pass" = "players" ] || fail "the eyedropper stored Pass=$eye_pass, expected players"
[ "$eye_area" = "1b" ] || fail "the eyedropper changed the brush's Area to $eye_area, expected 1b"
# The map-colour fallback on a non-colour-able block: upstream's step 2
# (`MapColor.col` when no `BlockColors` tint applies). `diamond_block` has map
# colour 0x5CDBD5 (6085589); `stone` has 0x707070 (7368816). The brush keeps its
# other settings (`Light`, `Redstone`, `Pass`, `Area`).
ctl setblock 76 80 10 minecraft:diamond_block >/dev/null || fail "setblock the eyedropper map-colour source failed"
sneak_at 76 80 10
map_color=$(item_field Color)
map_light=$(item_field Light)
map_redstone=$(item_field Redstone)
map_pass=$(item_field Pass)
map_area=$(item_field Area)
echo "after the diamond_block sneak click: Color=$map_color Light=$map_light Redstone=$map_redstone Pass=$map_pass Area=$map_area"
[ "$map_color" = "6085589" ] || fail "the eyedropper map-colour fallback stored Color=$map_color, expected 6085589 (0x5CDBD5)"
[ "$map_light" = "$eye_light" ] && [ "$map_redstone" = "$eye_redstone" ] && [ "$map_pass" = "$eye_pass" ] && [ "$map_area" = "$eye_area" ] \
    || fail "the map-colour fallback changed the brush's other settings (Light=$map_light Redstone=$map_redstone Pass=$map_pass Area=$map_area)"
ctl setblock 76 80 10 minecraft:stone >/dev/null || fail "setblock the eyedropper stone source failed"
sneak_at 76 80 10
stone_color=$(item_field Color)
echo "after the stone sneak click: Color=$stone_color"
[ "$stone_color" = "7368816" ] || fail "the eyedropper map-colour fallback stored Color=$stone_color, expected 7368816 (0x707070)"
# The control: `glass` has `MapColor.NONE` (0), so it copies nothing and never
# opens the painter screen (upstream's `use` passes while sneaking).
ctl setblock 76 80 10 minecraft:glass >/dev/null || fail "setblock the eyedropper control failed"
sneak_at 76 80 10
control_color=$(item_field Color)
echo "after the control sneak click: Color=$control_color"
[ "$control_color" = "7368816" ] || fail "the control sneak click changed the brush's Color to $control_color"
[ "$(ctl screen | jq -r '.screen')" = "playing" ] || fail "a sneak click opened the painter screen"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 76 80 10 minecraft:air >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 2
if [ "$SELFTEST" = eyedropper ]; then
    # The inverted assertion: the brush is claimed to have stayed unconfigured.
    [ "$eye_color" = "none" ] || fail "SELFTEST eyedropper (selftest: must fail): the brush read Color=$eye_color after the sneak click; the inverted assertion did not observe its false premise"
    fail "SELFTEST eyedropper (selftest: must fail): the brush stayed unconfigured as asserted"
fi
if [ "$SELFTEST" = eyedrop-map-color ]; then
    # The inverted assertion: the brush is claimed to have kept the colour-able glass's colour.
    [ "$map_color" = "255" ] || fail "SELFTEST eyedrop-map-color (selftest: must fail): the brush read Color=$map_color after the diamond_block sneak click; the inverted assertion did not observe its false premise"
    fail "SELFTEST eyedrop-map-color (selftest: must fail): the brush kept the colour-able glass's colour as asserted"
fi
echo "the eyedropper copied the block's settings into the brush, fell back to the map colour (diamond_block 6085589, stone 7368816), and kept its area flag; the glass control copied nothing"

# ------------------------------------------- the painter's redstone mirror
# Upstream's `ColorableGlass` answers `hasAnalogOutputSignal` true and
# `getAnalogOutputSignal` from the block entity's `GlassSettings.redstone`
# (`ColorableGlass.java:89-97`, `analogSignal`), so a comparator beside a painted
# block reads the brush's strength. The pin asks a Part for the same two answers
# (`support::Colorable`); `analog_output` is handed only a `LevelHost`, which
# cannot resolve a block entity from a position, so the Part keeps the handle
# the entity's own load notice and the paint click hand it (`support::ColorableRefs`)
# and reads the live saved data through it. The comparator faces the glass: its
# `facing` is the input side (`DiodeBlock.getInputSignal`), so the comparator west
# of the glass faces east and reads it.
say "a painted colour-able block answers a comparator with its stored redstone strength"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 14 glassential:colorable_stained_glass >/dev/null || fail "setblock the redstone-mirror block failed"
ctl setblock 76 80 18 glassential:colorable_stained_glass >/dev/null || fail "setblock the redstone-mirror control failed"
ctl setblock 75 80 14 "minecraft:comparator[facing=east]" >/dev/null || fail "setblock the comparator failed"
ctl setblock 75 80 18 "minecraft:comparator[facing=east]" >/dev/null || fail "setblock the control comparator failed"
ctl wait 4
give_brush_with 'Color:16777215,Redstone:7'
paint_at 76 80 14
mirror_stored=$(block_data 76 80 14 Redstone)
mirror_signal=$(block_data 75 80 14 OutputSignal)
control_signal=$(block_data 75 80 18 OutputSignal)
echo "after painting Redstone:7: block Redstone=$mirror_stored, comparator OutputSignal=$mirror_signal, unpainted control=$control_signal"
[ "$mirror_stored" = "7" ] || fail "the painted block stored Redstone=$mirror_stored, expected 7"
[ "$mirror_signal" = "7" ] || fail "the comparator beside the painted block read $mirror_signal, expected 7"
[ "$control_signal" = "0" ] || fail "the unpainted control's comparator read $control_signal, expected 0"
# A repaint changes no block state (lit is already false), so only the paint's
# output-signal neighbour update can reach the comparator; without it the
# comparator would keep the old strength.
give_brush_with 'Color:16777215,Redstone:3'
paint_at 76 80 14
repainted=$(block_data 75 80 14 OutputSignal)
echo "after repainting Redstone:3: comparator OutputSignal=$repainted"
[ "$repainted" = "3" ] || fail "the comparator kept $repainted after the repaint, expected 3"
if [ "$SELFTEST" = redstone-mirror ]; then
    # The inverted assertion: the unpainted control is claimed to mirror the painted strength.
    [ "$control_signal" = "$mirror_signal" ] || fail "SELFTEST redstone-mirror (selftest: must fail): the unpainted control read $control_signal, not the painted $mirror_signal; the inverted assertion did not observe its false premise"
    fail "SELFTEST redstone-mirror (selftest: must fail): the control mirrored the painted strength as asserted"
fi
echo "the comparator reads the painted strength (and its repaint) while the unpainted control reads 0"
ctl setblock 76 80 14 minecraft:air >/dev/null
ctl setblock 76 80 18 minecraft:air >/dev/null
ctl setblock 75 80 14 minecraft:air >/dev/null
ctl setblock 75 80 18 minecraft:air >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 2

# ------------------------------------------- the brush's whole-panel paint
# Upstream's `ColorableGlass.paint` reads the brush's `Area` flag
# (`GlassPainterItem.wholePanel`): with it, the face-connected panel of the same
# colour-able block is painted (up to 1024 cells), one block entity write per
# cell; without it, only the clicked cell. The pure walk is `src/paint.rs`
# (`panel`, `with_door_halves`); this phase proves the flag reaches it.
say "an Area brush paints the whole face-connected panel, a one-block brush only the click"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
for x in 77 78 79; do
    ctl setblock "$x" 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the panel cell $x failed"
    ctl setblock "$x" 80 10 glassential:colorable_stained_glass >/dev/null || fail "setblock the one-block cell $x failed"
done
ctl wait 4
give_brush_with 'Color:16711680,Area:1b'
paint_at 78 80 6
for x in 77 78 79; do
    cell=$(block_data "$x" 80 6 Color)
    echo "Area:1b cell $x: Color=$cell"
    [ "$cell" = "16711680" ] || fail "the Area brush left cell $x at Color=$cell, expected 16711680"
done
give_brush_with 'Color:255,Area:0b'
paint_at 78 80 10
single=$(block_data 78 80 10 Color)
west=$(block_data 77 80 10 Color)
east=$(block_data 79 80 10 Color)
echo "Area:0b: clicked Color=$single, west=$west, east=$east"
[ "$single" = "255" ] || fail "the one-block brush stored Color=$single, expected 255"
[ "$west" = "none" ] || fail "the one-block brush painted its west neighbour (Color=$west)"
[ "$east" = "none" ] || fail "the one-block brush painted its east neighbour (Color=$east)"
if [ "$SELFTEST" = whole-panel ]; then
    # The inverted assertion: the neighbour is claimed to have been painted too.
    [ "$west" != "none" ] || fail "SELFTEST whole-panel (selftest: must fail): the neighbour stayed unpainted (Color=$west); the inverted assertion did not observe its false premise"
    fail "SELFTEST whole-panel (selftest: must fail): the neighbour was painted as asserted"
fi
echo "the Area brush painted all three cells; the one-block brush painted only the clicked one"
# A door is two blocks, and upstream adds the other half of every painted door
# half after the walk: a one-block paint on the lower half must store on the
# upper one too, which is never aimed at.
ctl setblock 70 80 6 glassential:colorable_glass_door >/dev/null || fail "setblock the door's lower half failed"
ctl setblock 70 81 6 "glassential:colorable_glass_door[half=upper]" >/dev/null || fail "setblock the door's upper half failed"
ctl wait 3
give_brush_with 'Color:16711680'
paint_at 70 80 6
lower=$(block_data 70 80 6 Color)
upper=$(block_data 70 81 6 Color)
echo "door halves: lower Color=$lower, upper Color=$upper"
[ "$lower" = "16711680" ] || fail "the clicked door half stored Color=$lower, expected 16711680"
[ "$upper" = "16711680" ] || fail "the other door half stored Color=$upper, expected 16711680"
ctl setblock 70 80 6 minecraft:air >/dev/null
ctl setblock 70 81 6 minecraft:air >/dev/null
for x in 77 78 79; do
    ctl setblock "$x" 80 6 minecraft:air >/dev/null
    ctl setblock "$x" 80 10 minecraft:air >/dev/null
done
ctl command "clear @s" >/dev/null
ctl wait 2

# ------------------------------------- the painter's dark mode
# Upstream mirrors `GlassSettings.light` into the `lit`/`dark` block states
# (`ColorableGlass.withSettings`) and `ColorableGlassBlock.getLightBlock`
# answers 15 for either, so DARK is a light wall. The pin's only light hook is
# `light_emission` (what a cell emits, never what it absorbs), so the blocking
# half is recorded as a gap in notes.md; this phase proves the mode reaches the
# block entity and the painted face keeps its colour (the same tint path).
say "a brush carrying Light:dark stores the mode on the painted block"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the dark-mode glass failed"
ctl wait 3
give_brush_with 'Color:16711680,Light:"dark"'
paint_at 76 80 6
dark_data=$(block_data 76 80 6 Light | tr -d '"')
dark_light=$(light_at 76 80 6)
echo "after the dark brush: Light=$dark_data, block light=$dark_light"
[ "$dark_data" = "dark" ] || fail "the block entity stored Light=$dark_data, expected dark"
[ "$dark_light" = "0" ] || fail "the dark-painted block emits $dark_light, expected 0"
paint_shot 76 80 6 painter-dark.png
read -r dark_r dark_g dark_b <<< "$(probe_rgb "$SHOT_DIR/painter-dark.png" 0 -60)"
echo "dark-painted patch RGB: $dark_r $dark_g $dark_b"
awk -v r="$dark_r" -v g="$dark_g" -v b="$dark_b" 'BEGIN{exit !(r - g > 25 && r - b > 25)}' \
    || fail "the dark-painted cube did not read red-dominant (RGB $dark_r $dark_g $dark_b)"
if [ "$SELFTEST" = dark-mode ]; then
    # The inverted assertion: the block is claimed to read the un-darkened
    # mode (`none`). It reads `dark`, so this must fail. The light-blocking
    # half has no hook at this pin (notes.md), so no frame can prove it.
    [ "$dark_data" = "none" ] || fail "SELFTEST dark-mode (selftest: must fail): the painted block read Light=$dark_data, not the un-darkened none; the inverted assertion did not observe its false premise"
    fail "SELFTEST dark-mode (selftest: must fail): the painted block read the un-darkened none as asserted"
fi
echo "the brush's dark setting is stored on the block entity and the painted face keeps its colour"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 2

# ------------------------------------- the painter's pass-through collision
# Upstream `ColorableGlass.collisionShape` answers an empty collision for an
# entity the stored `PassMode` lets through (`GlassSettings.PassMode.lets`).
# The pin's `shapes_from_block_entity` lets a block entity publish its block's
# outline and collision (`BlockEntityRef::set_shapes`), and that collision is
# entity-agnostic: the player answer below is the faithful one, the other
# entity classes are recorded gaps in notes.md.
say "a Pass:all painted block lets a player fall through it; a Pass:none control is solid"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the pass-through glass failed"
ctl setblock 76 80 10 glassential:colorable_stained_glass >/dev/null || fail "setblock the pass-through control failed"
ctl wait 3
give_brush_with 'Color:16711680,Pass:"all"'
paint_at 76 80 6
pass_stored=$(block_data 76 80 6 Pass | tr -d '"')
give_brush_with 'Color:16711680,Pass:"none"'
paint_at 76 80 10
control_stored=$(block_data 76 80 10 Pass | tr -d '"')
echo "stored: pass block Pass=$pass_stored, control Pass=$control_stored"
[ "$pass_stored" = "all" ] || fail "the pass block stored Pass=$pass_stored, expected all"
[ "$control_stored" = "none" ] || fail "the control stored Pass=$control_stored, expected none"
player_y() { ctl state | jq -r '.player.position[1] // "null"'; }
# The arena floor's top face is y=80: from y=84 a player falls through the
# pass-through block to the floor (y=80) but lands on the solid control (y=81).
ctl tp 76.5 84 6.5 >/dev/null || fail "tp above the pass-through block failed"
ctl wait 30
pass_y=$(player_y)
ctl tp 76.5 84 10.5 >/dev/null || fail "tp above the pass-through control failed"
ctl wait 30
control_y=$(player_y)
echo "after the fall: pass-through y=$pass_y, control y=$control_y"
awk -v y="$pass_y" 'BEGIN{exit !(y < 80.5)}' || fail "the player did not fall through the Pass:all block (y=$pass_y)"
awk -v y="$control_y" 'BEGIN{exit !(y > 80.5)}' || fail "the player fell through the Pass:none control (y=$control_y): the differential cannot distinguish"
if [ "$SELFTEST" = pass-through ]; then
    # The inverted assertion: the control is claimed to have let the player
    # through too. It is solid, so this must fail.
    awk -v y="$control_y" 'BEGIN{exit !(y < 80.5)}' || fail "SELFTEST pass-through (selftest: must fail): the control held the player at y=$control_y; the inverted assertion did not observe its false premise"
    fail "SELFTEST pass-through (selftest: must fail): the control let the player through as asserted"
fi
echo "the pass-through painted block has no collision for the player; the Pass:none control is solid"
ctl setblock 76 80 6 minecraft:air >/dev/null
ctl setblock 76 80 10 minecraft:air >/dev/null
ctl command "clear @s" >/dev/null
ctl tp 0.5 80 2.5 >/dev/null
ctl wait 2

# -------------------------------------------------- clear-fluid connections
say "clear-fluid glass derives its six face connections from its own kind"
# Upstream's `BigGlassBlockEntity.getStateForPlacement`/`updateShape`: a face's boolean is
# true exactly when the block beside that face is the *same* block, so a player-placed run
# connects and a break disconnects again. Every block here is placed with `ctl place` (the
# placement hook), never `setblock`, which takes the state it is given. The run goes along
# +z with the player standing west of it: each target cell's floor face stays visible, and a
# placed pane never blocks the next placement's line of sight.
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl tp 62.5 80 3.5 >/dev/null
ctl wait 3
place_glass() { # x y z id
    local reply
    ctl give "$4" 1 >/dev/null || fail "cannot give $4"
    ctl wait 2
    ctl select "$4" >/dev/null || fail "cannot select $4"
    ctl wait 2
    reply=$(ctl place "$1" "$2" "$3" --item "$4" 2>&1) || { echo "place reply: $reply"; fail "cannot place $4 at $1 $2 $3"; }
    [ "$(block_state "$1" "$2" "$3")" = "$4" ] || fail "$4 did not land at $1 $2 $3"
}
place_glass 64 80 2 glassential:clear_fluid_glass
ctl wait 4
isolated=$(full_state 64 80 2)
for key in up down east west north south; do
    assert_prop "$isolated" "$key" false
done
echo "an isolated pane connects to nothing ($isolated)"
place_glass 64 80 3 glassential:clear_fluid_glass
ctl wait 4
assert_prop "$(full_state 64 80 2)" south true
assert_prop "$(full_state 64 80 2)" north false
assert_prop "$(full_state 64 80 3)" north true
assert_prop "$(full_state 64 80 3)" south false
echo "the second pane links both ways: 64,80,2.south=true, 64,80,3.north=true"
place_glass 64 80 4 glassential:clear_fluid_glass
ctl wait 4
assert_prop "$(full_state 64 80 3)" south true
assert_prop "$(full_state 64 80 3)" north true
assert_prop "$(full_state 64 80 2)" north false
echo "the middle pane of a three-run links on both sides"
place_glass 64 81 2 glassential:clear_fluid_glass
ctl wait 4
assert_prop "$(full_state 64 80 2)" up true
assert_prop "$(full_state 64 81 2)" down true
assert_prop "$(full_state 64 81 2)" south false
echo "a pane stacked above links up/down (the vertical axis, not just north/south)"
# The differential: `clear_fluid_fake_glass` is a different block, so it must link neither way.
place_glass 64 80 5 glassential:clear_fluid_fake_glass
ctl wait 4
assert_prop "$(full_state 64 80 4)" south false
assert_prop "$(full_state 64 80 5)" north false
echo "the fake glass beside the real one links neither way (a different block)"
# Breaking the end pane clears the middle one's face again.
ctl look-at-block 64 80 5 >/dev/null || true
ctl break 64 80 5 >/dev/null || fail "cannot break the fake glass"
ctl wait 2
ctl look-at-block 64 80 4 >/dev/null || true
ctl break 64 80 4 >/dev/null || fail "cannot break the third pane"
ctl wait 4
assert_prop "$(full_state 64 80 3)" south false
assert_prop "$(full_state 64 80 3)" north true
echo "breaking the end pane clears the middle one's south face and keeps its north link"

# ------------------------------------------------ clear-fluid fluid-face occlusion
# Upstream's two clear-fluid glasses answer getOcclusionShape with a 0.01-thick
# plate on every side whose neighbour fluid is in #glassential:clear_fluid_glass_fluids
# (its datagen fills that tag with #minecraft:water). The pin asks a BlockPart
# once per state, fluid and direction (should_hide_adjacent_fluid_face) and the
# mesher skips exactly the faces the answer hides; src/fluid.rs is the rule,
# support::FluidMask the glue. Three identical rigs (a fluid cell walled by
# stone except one face closed by the glass, the camera on the open side)
# sample one screen patch each: water must read like the stone behind it (the
# face is hidden), lava must read orange (untagged: its face is drawn, the
# control that the sampling sees a drawn fluid face), and air has no fluid face
# at all (the second control).
say "clear-fluid glass hides a water face beside it; a lava face stays drawn"
occl_rig() { # X FLUID
    ctl fill "$(( $1 - 1 ))" 80 6 "$(( $1 + 1 ))" 82 7 minecraft:stone >/dev/null || fail "occlusion rig walls $1 failed"
    ctl setblock "$1" 81 6 "$2" >/dev/null || fail "occlusion rig fluid $2 failed"
    ctl setblock "$1" 81 5 glassential:clear_fluid_glass >/dev/null || fail "occlusion rig glass $1 failed"
}
occl_shot() { # X PNG
    ctl tp "$1.5" 80 3.5 >/dev/null || fail "tp for the occlusion shot failed"
    ctl wait 3 >/dev/null
    ctl look-at "$1.5" 81.5 6.5 >/dev/null || true
    ctl wait 8 >/dev/null
    # Re-anchor before the shot: a creative player falls after a tp, so the
    # camera would otherwise be lower than the aimed height by now.
    ctl tp "$1.5" 80 3.5 >/dev/null || fail "tp re-anchor for the occlusion shot failed"
    ctl look-at "$1.5" 81.5 6.5 >/dev/null || true
    ctl wait 1 >/dev/null
    ctl screenshot "$SHOT_DIR/$2" >/dev/null || fail "occlusion screenshot $2 failed"
}
occl_rig 70 minecraft:water
occl_rig 72 minecraft:lava
occl_rig 74 minecraft:air
ctl wait 4
occl_shot 70 occl-water.png
occl_shot 72 occl-lava.png
occl_shot 74 occl-air.png
read -r ar ag ab <<< "$(probe_rgb "$SHOT_DIR/occl-air.png" 0 40)"
read -r wr wg wb <<< "$(probe_rgb "$SHOT_DIR/occl-water.png" 0 40)"
read -r lr lg lb <<< "$(probe_rgb "$SHOT_DIR/occl-lava.png" 0 40)"
echo "occlusion patch RGB: air $ar $ag $ab, water $wr $wg $wb, lava $lr $lg $lb"
# The lava control first: an untagged fluid face must be visible, or the water
# assertion cannot tell a hidden face from a blind sample. The check is
# differential (lava warm against the same rig's air patch) because the scene's
# absolute brightness depends on exposure: an absolute "orange" threshold read
# 167 76 15 on one run, 121 102 90 on the next and r-b 22 on a third, same code;
# only the air differential is stable.
air_warm=$(( ar - ab )); lava_warm=$(( lr - lb ))
# Strictly warmer only: the margin was 20 until the lava rig read 141 and the air
# rig 124 (r-b) on run 50473707250, 17 apart - the air rig's camera sees the
# neighbouring lava rig, so the background is warm too. The differential is the
# claim (a hidden lava face reads the neutral stone behind it, far below air).
awk -v w="$lava_warm" -v a="$air_warm" 'BEGIN{exit !(w > a)}' || fail "the lava control at the same rig did not read warm (lava r-b $lava_warm vs air r-b $air_warm; RGB $lr $lg $lb); the occlusion assertion cannot distinguish"
# The water face is hidden: the patch is not the water's blue. (A strict
# equality with the air rig's stone flaked on a hosted run whose aim shifted the
# patch onto the glass frame — 90 90 88, neutral, not blue; the hue test is what
# the drawn face would violate.)
awk -v r="$wr" -v b="$wb" 'BEGIN{exit !(b - r < 15)}' || fail "the water face beside clear-fluid glass was drawn (RGB $wr $wg $wb; blue-dominant), expected the stone behind"
if [ "$SELFTEST" = 1 ]; then
    awk -v r="$wr" -v b="$wb" 'BEGIN{exit !(b - r > 15)}' || fail "SELFTEST occlusion (selftest, must fail): the water face beside clear-fluid glass was hidden (RGB $wr $wg $wb); the inverted assertion did not observe its false premise"
    fail "SELFTEST occlusion (selftest, must fail): the water face read blue-dominant (RGB $wr $wg $wb) as asserted"
fi
echo "the water face is hidden, the lava face is drawn, and the air control is the baseline"

# ------------------------------------------------------ Fusion connected textures
# Every carried glass model is a Fusion connecting model over is_same_block and its
# texture a Fusion sheet (src/fusion.rs): a face joins its same-block neighbours and
# the simple template draws the frame only on the sides that do not join. Horizon
# renders them (horizon-client-render/src/fusion.rs), so this phase samples it.
# Scene: a 2x2 run of glass_ethereal against a stone wall and a lone block beside it.
# Each shot is aimed at the run's shared corner / the lone block's centre, and one
# horizontal row is scanned for the frame's opaque cyan (a joined side is transparent).
say "Fusion CTM: a 2x2 run joins at its seam, a lone block keeps its frame"
end "fill -12 79 12 -3 86 12 minecraft:white_concrete"
end "fill -12 80 13 -3 86 14 minecraft:air"
for fx in -9 -8; do
    for fy in 80 81; do
        end "setblock $fx $fy 13 glassential:glass_ethereal"
    done
done
end "setblock -4 80 13 glassential:glass_ethereal"
# The carried sheet itself: the simple template's alone tile is framed on every side
# and its all-joined tile is not, which is what the seam scan below reads.
python3 - "$PORT/assets/glassential/textures/block/ethereal.png" <<'PY' \
    || fail "the carried ethereal Fusion sheet is not the simple template's"
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGBA")
assert im.size == (64, 64), im.size
px = im.load()
assert all(px[i, 0][3] == 255 and px[0, i][3] == 255 for i in range(16)), "tile 0 is not framed"
assert all(px[16 + i, 0][3] == 0 and px[16, i][3] == 0 for i in range(16)), "tile 1 is framed"
PY
# The carried frame as a column count: over the columns in [X0, X1], the most
# cyan-dominant pixels one column has within 140 px of the crosshair. A frame line
# runs the block's full height there; the sheet's dots are a few pixels, so the
# count tells them apart (a bright neutral backdrop also pulls the translucent
# dots off the cyan hue).
cyan_column() { # PNG X0 X1 -> "MOST AT"
    python3 - "$1" "$2" "$3" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
px = im.load()
w, h = im.size
half = 140
best, at = 0, 0
for dx in range(int(sys.argv[2]), int(sys.argv[3]) + 1):
    x = w // 2 + dx
    if not 0 <= x < w:
        continue
    total = 0
    for y in range(max(0, h // 2 - half), min(h, h // 2 + half)):
        r, g, b = px[x, y]
        if (g + b) // 2 - r > 30:
            total += 1
    if total > best:
        best, at = total, dx
print(best, at)
PY
}
fusion_shot() { # X Y Z TX TY TZ PNG
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp for the Fusion shot failed"
    ctl wait 3 >/dev/null
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 8 >/dev/null
    # Re-anchor before the shot: a creative player falls after a tp.
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp re-anchor for the Fusion shot failed"
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 1 >/dev/null
    say "shot $7 from $(ctl state | jq -c '{dimension, position: .player.position, yaw, pitch}')"
    ctl screenshot "$SHOT_DIR/$7" >/dev/null || fail "Fusion screenshot $7 failed"
}
ctl wait 4
fusion_shot -8 80 16 -8 81 14 fusion-run.png
fusion_shot -3.5 80 16 -3.5 80.5 14 fusion-lone.png
read -r run_seam run_seam_at <<< "$(cyan_column "$SHOT_DIR/fusion-run.png" -20 20)"
read -r run_edge run_edge_at <<< "$(cyan_column "$SHOT_DIR/fusion-run.png" -300 -160)"
read -r lone_edge lone_edge_at <<< "$(cyan_column "$SHOT_DIR/fusion-lone.png" 80 160)"
echo "Fusion frame columns: run seam=$run_seam@$run_seam_at, run outer edge=$run_edge@$run_edge_at, lone edge=$lone_edge@$lone_edge_at"
# The lone block is the control that the scan sees frames at all: its four sides
# are open, so each draws a full-height frame.
[ "$lone_edge" -gt 90 ] || fail "the lone block's side carries no frame (cyan column $lone_edge); the seam assertion cannot distinguish"
# The run keeps its outer frame (a block away from the shared corner) ...
[ "$run_edge" -gt 90 ] || fail "the 2x2 run's outer frame is missing (cyan column $run_edge)"
# ... and draws none on the seam at the crosshair: a connected side is transparent.
[ "$run_seam" -lt 90 ] || fail "the 2x2 run's seam drew the frame (cyan column $run_seam at $run_seam_at); a connected side is transparent"
if [ "$SELFTEST" = fusion ]; then
    [ "$run_seam" -ge 90 ] || fail "SELFTEST fusion (selftest: must fail): the run's seam showed no frame (cyan column $run_seam); the inverted assertion did not observe its false premise"
    fail "SELFTEST fusion (selftest: must fail): the run's seam showed the frame (cyan column $run_seam) as asserted"
fi
echo "the seam between connected blocks carries no frame, and the lone block's sides do"

# --------------------------------------- Fusion CTM, the full layout
# stone_glass's sheet is the full template (8x6 tiles: the four sides and the
# corners, a corner drawn only where both sides beside it join), so the same 2x2
# run is the richer case: each face of the run joins two sides *and* the corner
# between them, while an L of two blocks joins the sides but not the corner.
# The sheet arrives cut to the template's grid (the carry drops the author's two
# padding rows, which the pin's tile cutter would refuse); the frame is neutral
# grey, so the scan counts neutral pixels of a frame lit by a glowstone wall,
# with the HUD hidden (f1) so the chat lines of the earlier phases cannot add.
say "Fusion CTM (full layout): a 2x2 run of stone glass joins at its seam, a lone block keeps its frame"
end "fill -12 79 12 -3 86 12 minecraft:glowstone"
end "fill -12 80 13 -3 86 14 minecraft:air"
for fx in -9 -8; do
    for fy in 80 81; do
        end "setblock $fx $fy 13 glassential:stone_glass"
    done
done
end "setblock -4 80 13 glassential:stone_glass"
# The carried sheet itself: cut to the layout's 8x6 grid, the full template's
# alone tile (0) is framed on every side and its every-side-and-corner tile (18,
# row 2 column 2) is not.
python3 - "$PORT/assets/glassential/textures/block/stone_glass.png" <<'PY' \
    || fail "the carried stone glass Fusion sheet is not the full template's 8x6 grid"
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGBA")
assert im.size == (8 * 16, 6 * 16), im.size
px = im.load()
assert all(px[i, 0][3] == 255 and px[0, i][3] == 255 for i in range(16)), "tile 0 is not framed"
x0, y0 = 2 * 16, 2 * 16
assert all(px[x0 + i, y0][3] == 0 and px[x0, y0 + i][3] == 0 for i in range(16)), "tile 18 is framed"
PY
neutral_column() { # PNG X0 X1 [HALF] -> "MOST AT": the most neutral frame pixels one column has
    python3 - "$1" "$2" "$3" "${4:-140}" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
px = im.load()
w, h = im.size
half = int(sys.argv[4])
best, at = 0, 0
for dx in range(int(sys.argv[2]), int(sys.argv[3]) + 1):
    x = w // 2 + dx
    if not 0 <= x < w:
        continue
    total = 0
    for y in range(max(0, h // 2 - half), min(h, h // 2 + half)):
        r, g, b = px[x, y]
        # The stone frame is neutral grey at mid brightness; the glowstone wall
        # is saturated, the sheet's dots pale cyan, the sky and the block
        # outline dark.
        if max(r, g, b) - min(r, g, b) <= 24 and 60 <= max(r, g, b) <= 220:
            total += 1
    if total > best:
        best, at = total, dx
print(best, at)
PY
}
ctl command "clear @s" >/dev/null
ctl key f1 tap >/dev/null || fail "cannot hide the HUD for the Fusion shots"
ctl wait 4
fusion_shot -8 80 16 -8 81 14 fusion-full-run.png
fusion_shot -3.5 80 16 -3.5 80.5 14 fusion-full-lone.png
ctl key f1 tap >/dev/null || fail "cannot show the HUD again after the Fusion shots"
read -r frun_seam frun_seam_at <<< "$(neutral_column "$SHOT_DIR/fusion-full-run.png" -20 20)"
read -r frun_edge frun_edge_at <<< "$(neutral_column "$SHOT_DIR/fusion-full-run.png" -300 -160)"
read -r flone_edge flone_edge_at <<< "$(neutral_column "$SHOT_DIR/fusion-full-lone.png" 80 160)"
echo "Fusion full-layout frame columns: run seam=$frun_seam@$frun_seam_at, run outer edge=$frun_edge@$frun_edge_at, lone edge=$flone_edge@$flone_edge_at"
# The lone block's four sides are open, so each draws a full-height frame: the
# control that the scan sees frames at all.
[ "$flone_edge" -gt 90 ] || fail "the lone stone glass block's side carries no frame (column $flone_edge); the seam assertion cannot distinguish"
# The run keeps its outer frame (a block away from the shared corner) ...
[ "$frun_edge" -gt 90 ] || fail "the stone glass 2x2 run's outer frame is missing (column $frun_edge)"
# ... and draws none on the seam at the crosshair: a connected side is transparent.
[ "$frun_seam" -lt 90 ] || fail "the stone glass 2x2 run's seam drew the frame (column $frun_seam at $frun_seam_at); a connected side is transparent"
if [ "$SELFTEST" = fusion-full ]; then
    [ "$frun_seam" -ge 90 ] || fail "SELFTEST fusion-full (selftest: must fail): the run's seam showed no frame (column $frun_seam); the inverted assertion did not observe its false premise"
    fail "SELFTEST fusion-full (selftest: must fail): the run's seam showed the frame (column $frun_seam) as asserted"
fi
echo "the full layout's seam between connected stone glass carries no frame, and the lone block's sides do"

# --------------------------------------- Fusion CTM, the pieced layout
# gravity/ice/iron glass carry Fusion's pieced template: five tiles, one per quarter
# of the face. A quarter joins the side above or below it and the side beside it, and
# draws the inside-corner tile only when the corner between them joins too. The frame
# scan runs on iron glass: its alone tile is an opaque grey frame around a transparent
# interior, so a neutral-pixel column count separates the frame from the saturated
# glowstone wall behind it (the full-layout scan above). Ice glass is the same layout
# but its sheet is translucent over its whole face and its frame only a hue shift of
# its interior -- measured in game as 11 pale pixels at the face edge, below any honest
# threshold -- so it is placed and read back (the parsed facts) without a visual claim.
# The shots use the same close framing as the other Fusion phases: measured against the
# known 2.5-block stone-glass cube, this renderer's effective focal is ~38 px, so one
# block is ~245 px and one texel ~15 px on screen.
say "Fusion CTM (pieced layout): a 2x2 run of iron glass joins at its seam, a lone block keeps its frame"
end "fill -12 79 12 -3 86 12 minecraft:glowstone"
end "fill -12 80 13 -3 86 14 minecraft:air"
for fx in -9 -8; do
    for fy in 80 81; do
        end "setblock $fx $fy 13 glassential:ice_glass"
    done
done
end "setblock -4 80 13 glassential:ice_glass"
# The parsed facts: the ice run's four blocks and the lone one read back.
for fx in -9 -8; do
    for fy in 80 81; do
        got=$(block_state "$fx" "$fy" 13)
        [ "$got" = "glassential:ice_glass" ] || fail "the pieced ice run block $fx $fy 13 reads '$got', expected glassential:ice_glass"
    done
done
got=$(block_state -4 80 13)
[ "$got" = "glassential:ice_glass" ] || fail "the lone pieced ice block reads '$got', expected glassential:ice_glass"
# Both carried sheets are the pieced template's 5x1 grid: ice covers its whole
# face (every texel drawn, its frame the only fully opaque ones), while iron frames
# its edge and leaves its interior (and the inside-corner tile) clear -- which is
# what the neutral column scan reads in game.
python3 - "$PORT/assets/glassential/textures/block/ice_glass.png" \
    "$PORT/assets/glassential/textures/block/iron_glass.png" <<'PY' \
    || fail "a carried Fusion sheet is not the pieced template's"
import sys
from PIL import Image
ice = Image.open(sys.argv[1]).convert("RGBA")
iron = Image.open(sys.argv[2]).convert("RGBA")
assert ice.size == (5 * 16, 16), ice.size
assert iron.size == (5 * 16, 16), iron.size
assert all(ice.getpixel((x, y))[3] > 0 for x in range(80) for y in range(16)), "ice does not cover its face"
assert all(iron.getpixel((0, y))[3] > 0 for y in range(16)), "iron's alone tile is not framed"
assert all(iron.getpixel((16, y))[3] == 0 for y in range(16)), "iron's inside-corner tile is framed"
PY
# The scan's subject: the same run and lone block in iron glass.
for fx in -9 -8; do
    for fy in 80 81; do
        end "setblock $fx $fy 13 glassential:iron_glass"
    done
done
end "setblock -4 80 13 glassential:iron_glass"
for fx in -9 -8; do
    for fy in 80 81; do
        got=$(block_state "$fx" "$fy" 13)
        [ "$got" = "glassential:iron_glass" ] || fail "the scanned pieced run block $fx $fy 13 reads '$got', expected glassential:iron_glass"
    done
done
got=$(block_state -4 80 13)
[ "$got" = "glassential:iron_glass" ] || fail "the scanned lone pieced block reads '$got', expected glassential:iron_glass"
ctl command "clear @s" >/dev/null
ctl key f1 tap >/dev/null || fail "cannot hide the HUD for the pieced Fusion shots"
ctl wait 4
fusion_shot -8 80 16 -8 81 14 fusion-pieced-run.png
fusion_shot -3.5 80 16 -3.5 80.5 14 fusion-pieced-lone.png
ctl key f1 tap >/dev/null || fail "cannot show the HUD again after the pieced Fusion shots"
read -r prun_seam prun_seam_at <<< "$(neutral_column "$SHOT_DIR/fusion-pieced-run.png" -30 30)"
read -r prun_edge prun_edge_at <<< "$(neutral_column "$SHOT_DIR/fusion-pieced-run.png" -300 -160)"
read -r plone_edge plone_edge_at <<< "$(neutral_column "$SHOT_DIR/fusion-pieced-lone.png" 80 160)"
echo "Fusion pieced-layout frame columns: run seam=$prun_seam@$prun_seam_at, run outer edge=$prun_edge@$prun_edge_at, lone edge=$plone_edge@$plone_edge_at"
# The lone block's four sides are open, so each draws a full-height frame: the
# control that the scan sees frames at all.
[ "$plone_edge" -gt 90 ] || fail "the lone iron glass block's side carries no frame (column $plone_edge); the seam assertion cannot distinguish"
# The run keeps its outer frame (one block away from the shared corner) ...
[ "$prun_edge" -gt 90 ] || fail "the iron glass 2x2 run's outer frame is missing (column $prun_edge)"
# ... and draws none on the seam at the crosshair: a connected side is transparent.
[ "$prun_seam" -lt 90 ] || fail "the iron glass 2x2 run's seam drew the frame (column $prun_seam at $prun_seam_at); a connected side is transparent"
if [ "$SELFTEST" = fusion-pieced ]; then
    [ "$prun_seam" -ge 90 ] || fail "SELFTEST fusion-pieced (selftest: must fail): the run's seam showed no frame (column $prun_seam); the inverted assertion did not observe its false premise"
    fail "SELFTEST fusion-pieced (selftest: must fail): the run's seam showed the frame (column $prun_seam) as asserted"
fi
echo "the pieced layout's seam between connected iron glass carries no frame, and the lone block's sides do"

# --------------------------------------- Fusion CTM, the corner rule
# The full template draws a corner only where the corner joins (src/fusion.rs::reduce):
# at the shared corner of a 2x2 run every face has both sides and the corner, at an L's
# shared corner both sides join but the corner does not, so the L draws its corner
# frame where the 2x2 draws none.
say "Fusion CTM (corner rule): the 2x2's inner corner joins, the L's corner is framed"
end "fill -12 79 12 -3 86 12 minecraft:glowstone"
end "fill -12 80 13 -3 86 14 minecraft:air"
for fx in -9 -8; do
    for fy in 80 81; do
        end "setblock $fx $fy 13 glassential:stone_glass"
    done
done
ctl command "clear @s" >/dev/null
ctl key f1 tap >/dev/null || fail "cannot hide the HUD for the corner shots"
ctl wait 4
fusion_shot -8 80 16 -8 81 14 fusion-corner-2x2.png
end "setblock -8 81 13 minecraft:air"
ctl wait 2
fusion_shot -8 80 16 -8 81 14 fusion-corner-L.png
ctl key f1 tap >/dev/null || fail "cannot show the HUD again after the corner shots"
read -r c2r c2g c2b <<< "$(probe_rgb "$SHOT_DIR/fusion-corner-2x2.png" 0 0 7)"
read -r clr clg clb <<< "$(probe_rgb "$SHOT_DIR/fusion-corner-L.png" 0 0 7)"
echo "Fusion shared-corner patches (+/-7 px): 2x2=$c2r $c2g $c2b, L=$clr $clg $clb"
# One texel is ~15 px at this framing, so the +/-7 patch covers a quarter of each of the
# four faces' corner texels: the L reads about three quarters of the grey frame, the 2x2
# none of it (its corner joins, so the wall shows through the transparent interior).
spread() { awk -v r="$1" -v g="$2" -v b="$3" 'BEGIN{m=(r>g?r:g); m=(m>b?m:b); n=(r<g?r:g); n=(n<b?n:b); print m-n}'; }
l_spread=$(spread "$clr" "$clg" "$clb")
c_spread=$(spread "$c2r" "$c2g" "$c2b")
[ "$c_spread" -gt 50 ] || fail "the 2x2's inner corner is not the sheet's interior (spread $c_spread; RGB $c2r $c2g $c2b); the corner assertion cannot distinguish"
[ "$l_spread" -lt 24 ] || fail "the L's corner is not the frame's grey (spread $l_spread; RGB $clr $clg $clb)"
[ $((c_spread - l_spread)) -gt 40 ] || fail "the corner patches do not differ by the frame's grey (2x2 spread $c_spread, L spread $l_spread)"
if [ "$SELFTEST" = fusion-corner ]; then
    [ "$c_spread" -lt 24 ] || fail "SELFTEST fusion-corner (selftest: must fail): the 2x2's inner corner did not read the frame's grey as asserted (spread $c_spread); the inverted assertion did not observe its false premise"
    fail "SELFTEST fusion-corner (selftest: must fail): the 2x2's inner corner read the frame's grey (spread $c_spread) as asserted"
fi
echo "the 2x2's inner corner joins and the L's corner is framed"

# Back where the occlusion phase left the player: the next phases probe blocks at
# x=0..140, whose chunks load around the player.
ctl tp 74.5 80 3.5 >/dev/null


say "luminous glass and the four lamps emit 15; ethereal and stone glass emit 0"
for i in "${!LUMINOUS[@]}"; do
    ctl setblock "$((i * 20))" 100 20 "glassential:${LUMINOUS[$i]}" >/dev/null || fail "setblock ${LUMINOUS[$i]} failed"
done
ctl setblock 120 100 20 glassential:glass_ethereal >/dev/null
ctl setblock 140 100 20 glassential:stone_glass >/dev/null
ctl wait 10
for i in "${!LUMINOUS[@]}"; do
    got=$(light_at "$((i * 20))" 100 20)
    [ "$got" = "f" ] || fail "${LUMINOUS[$i]} light is '$got', expected 'f' (15)"
done
[ "$(light_at 120 100 20)" = "0" ] || fail "glass_ethereal emits light"
[ "$(light_at 140 100 20)" = "0" ] || fail "stone_glass emits light"
echo "6/6 luminous glasses emit 15; the two controls emit 0"

say "tinted ethereal glass blocks light where plain glass passes it"
ctl setblock 0 110 18 minecraft:glowstone >/dev/null
ctl setblock 0 111 18 minecraft:glass >/dev/null
ctl setblock 20 110 18 minecraft:glowstone >/dev/null
ctl setblock 20 111 18 glassential:glass_dark_ethereal >/dev/null
ctl setblock 40 110 18 minecraft:glowstone >/dev/null
ctl setblock 40 111 18 glassential:glass_dark_ethereal_reverse >/dev/null
ctl wait 10
through=$(light_at 0 111 18)
blocked=$(light_at 20 111 18)
blocked_reverse=$(light_at 40 111 18)
echo "in plain glass=$through, in dark ethereal=$blocked, in reverse=$blocked_reverse"
[ "$through" != "0" ] || fail "the glowstone did not shine into plain glass (control broken)"
[ "$blocked" = "0" ] || fail "glass_dark_ethereal passed light ($blocked)"
[ "$blocked_reverse" = "0" ] || fail "glass_dark_ethereal_reverse passed light ($blocked_reverse)"
echo "dark ethereal blocks the glowstone's light (plain glass reads $through)"

say "the vanilla tags carry the glasses; the convention tags are in the built table"
# The command parser knows vanilla tag ids; a mod's own new tag ids are not in
# its prepared registry at the pin (recorded gap), so the `c:` tags are read
# from the content build's `block-tags.json` below.
for spec in "7:minecraft:impermeable:TAG_IMPERMEABLE" "12:minecraft:mineable/pickaxe:TAG_PICKAXE"; do
    x=${spec%%:*}; rest=${spec#*:}; tag=${rest%:*}; msg=${rest##*:}
    ctl command "execute in minecraft:the_end if block $x 80 0 #$tag run say $msg" >/dev/null
done
ctl command "execute in minecraft:the_end if block 0 79 0 #minecraft:impermeable run say TAG_STONE_IMPERMEABLE" >/dev/null
ctl command "execute in minecraft:the_end if block 2 80 0 #minecraft:mineable/pickaxe run say TAG_ETHEREAL_PICKAXE" >/dev/null
ctl wait 3
messages=$(ctl messages 60 | jq -r '.chat[]')
for msg in TAG_IMPERMEABLE TAG_PICKAXE; do
    echo "$messages" | grep -q "$msg" || fail "missing $msg"
done
for msg in TAG_STONE_IMPERMEABLE TAG_ETHEREAL_PICKAXE; do
    if echo "$messages" | grep -q "$msg"; then
        fail "$msg matched a block that is not in the tag"
    fi
done
TAGS=$(find "$SCRATCH/game/.horizon-cache/mod-content" -maxdepth 2 -name block-tags.json 2>/dev/null | head -1)
[ -n "$TAGS" ] && [ -f "$TAGS" ] || fail "no block-tags.json under $SCRATCH/game/.horizon-cache/mod-content (the pin stores it in a per-content digest folder)"
jq -e '."c:glass_blocks" | fromjson | .values | length == 26' "$TAGS" >/dev/null || fail "c:glass_blocks does not list 26 glasses"
jq -e '."c:glass_blocks/tinted" | fromjson | .values | length == 5' "$TAGS" >/dev/null || fail "c:glass_blocks/tinted does not list 5 glasses"
jq -e '."c:glass_blocks/tinted" | fromjson | .values | index("glassential:glass_ethereal") == null' "$TAGS" >/dev/null || fail "glass_ethereal is in c:glass_blocks/tinted"
echo "tags: #minecraft:impermeable and #minecraft:mineable/pickaxe at runtime (with stone/ethereal negatives); c:glass_blocks (26) and c:glass_blocks/tinted (5) in the built table"

# ------------------------------------------------ redstone + smart glass
say "redstone glass is a signal source; a plain Glassential glass is not"
# A vanilla redstone lamp beside the glass is the probe: it is lit exactly when
# the block it touches gives it a signal.
ctl setblock 0 80 10 minecraft:redstone_lamp >/dev/null
ctl setblock 1 80 10 glassential:glass_redstone >/dev/null
ctl setblock 4 80 10 minecraft:redstone_lamp >/dev/null
ctl setblock 5 80 10 glassential:glass_ethereal >/dev/null
ctl setblock 8 80 10 minecraft:redstone_lamp >/dev/null
ctl setblock 9 80 10 glassential:glass_redstone_tinted >/dev/null
ctl wait 10
probe_plain=$(full_state 0 80 10)
probe_ethereal=$(full_state 4 80 10)
probe_tinted=$(full_state 8 80 10)
echo "lamp beside redstone glass: $probe_plain"
echo "lamp beside ethereal glass: $probe_ethereal"
echo "lamp beside tinted redstone glass: $probe_tinted"
assert_prop "$probe_plain" lit true
assert_prop "$probe_tinted" lit true
assert_prop "$probe_ethereal" lit false
if [ "$NEGATIVE" = signal ]; then
    say "negative: the lamp beside redstone glass must read dark (a false assertion)"
    assert_prop "$probe_plain" lit false
    fail "NEGATIVE=signal did not observe the false assertion (the lamp was lit)"
fi
ctl setblock 1 80 10 minecraft:air >/dev/null
ctl wait 10
assert_prop "$(full_state 0 80 10)" lit false
echo "removing redstone glass darkens the lamp again"
echo "redstone glass powers the lamp; ethereal glass (the control) does not"

say "smart glass frosts its whole connected panel when a signal touches it"
# A three-block run, a signal block at one end, and an isolated pane.
for x in 20 21 22; do
    ctl setblock "$x" 80 10 glassential:smart_glass >/dev/null || fail "setblock smart glass $x failed"
done
ctl setblock 26 80 10 glassential:smart_glass >/dev/null || fail "setblock isolated smart glass failed"
ctl wait 6
for x in 20 21 22 26; do
    assert_prop "$(full_state "$x" 80 10)" powered false
done
echo "unpowered: the panel and the isolated pane are clear"
ctl setblock 19 80 10 minecraft:redstone_block >/dev/null || fail "setblock redstone block failed"
ctl wait 8
for x in 20 21 22; do
    assert_prop "$(full_state "$x" 80 10)" powered true
done
assert_prop "$(full_state 26 80 10)" powered false
echo "powered: all three panes of the run frost; the isolated pane stays clear"
ctl setblock 19 80 10 minecraft:air >/dev/null || fail "removing the redstone block failed"
ctl wait 8
for x in 20 21 22; do
    assert_prop "$(full_state "$x" 80 10)" powered false
done
echo "the signal removed: the panel clears again"

# ------------------------------------- the smart-glass panel's 1024-cell cap
# Upstream's collectPanel stops at MAX_PANEL_SIZE (1024) cells; this port leaves
# a larger connected component alone rather than writing a start-dependent
# subset of it (src/panel.rs MAX_SCAN/within_scan). A 1024-cell slab frosts end
# to end; a 1025-cell one is left untouched, so its far cell stays clear. The
# 1024 slab is the differential proving the far cell is read where it can frost.
say "the smart-glass panel is handled up to 1024 cells; a 1025-cell component is left alone"
# Each panel is removed before the next is built: a large panel's dirty cells never
# drain while it stands (every tick re-marks the starts it skipped), so a later
# panel would be starved by sort order and never rebuilt.
panel_shot() { # X Y Z TX TY TZ PNG
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp for $7 failed"
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 8
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp re-anchor for $7 failed"
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 1
    ctl screenshot "$SHOT_DIR/$7" >/dev/null || fail "screenshot $7 failed"
}
ctl command "gamemode creative @s" >/dev/null
ctl setblock 36 99 17 minecraft:stone >/dev/null || fail "the 1024 panel viewing platform failed"
ctl setblock 37 105 17 minecraft:stone >/dev/null || fail "the 1025 panel viewing platform failed"
ctl key f1 tap >/dev/null || fail "cannot hide the HUD for the panel-cap shots"
# 1024 cells: the component is walked whole and frosts end to end.
ctl fill 0 100 -14 31 100 17 glassential:smart_glass >/dev/null || fail "fill the 1024-cell panel failed"
ctl wait 20
ctl setblock -1 100 -14 minecraft:redstone_block >/dev/null || fail "power the 1024-cell panel failed"
ctl wait 10
cap_near=$(full_state 0 100 -14)
cap_far=$(full_state 31 100 17)
echo "1024-cell panel: near $cap_near, far $cap_far"
assert_prop "$cap_near" powered true
assert_prop "$cap_far" powered true
panel_shot 36.5 100 17.5 32 100.5 17.5 panel-cap-1024.png
ctl fill 0 100 -14 31 100 17 minecraft:air >/dev/null || fail "remove the 1024-cell panel failed"
ctl setblock -1 100 -14 minecraft:air >/dev/null || fail "remove the 1024-cell panel source failed"
ctl wait 10
# 1025 cells: one past the cap, the component is left alone - near and far clear.
ctl fill 0 106 -14 31 106 17 glassential:smart_glass >/dev/null || fail "fill the 1025-cell panel failed"
ctl setblock 32 106 17 glassential:smart_glass >/dev/null || fail "setblock the 1025th cell failed"
ctl wait 20
ctl setblock -1 106 -14 minecraft:redstone_block >/dev/null || fail "power the 1025-cell panel failed"
ctl wait 10
cap_over_near=$(full_state 0 106 -14)
cap_over=$(full_state 32 106 17)
echo "1025-cell panel: near $cap_over_near, far $cap_over"
assert_prop "$cap_over_near" powered false
assert_prop "$cap_over" powered false
panel_shot 37.5 106 17.5 33 106.5 17.5 panel-cap-1025.png
cap_over_powered=$(prop "$cap_over" powered)
if [ "$SELFTEST" = panel-cap ]; then
    [ "$cap_over_powered" = "true" ] || fail "SELFTEST panel-cap (selftest: must fail): the 1025-cell panel did not frost (far cell powered=$cap_over_powered); the inverted assertion did not observe its false premise"
    fail "SELFTEST panel-cap (selftest: must fail): the 1025-cell panel frosted as asserted"
fi
ctl fill 0 106 -14 31 106 17 minecraft:air >/dev/null || fail "remove the 1025-cell panel failed"
ctl setblock 32 106 17 minecraft:air >/dev/null || fail "remove the 1025th cell failed"
ctl setblock -1 106 -14 minecraft:air >/dev/null || fail "remove the 1025-cell panel source failed"
ctl wait 10
# The small panel is the differential: the same signal path frosts a panel well under the cap.
ctl fill 70 110 -10 74 110 -10 glassential:smart_glass >/dev/null || fail "fill the small panel failed"
ctl wait 5
ctl setblock 69 110 -10 minecraft:redstone_block >/dev/null || fail "power the small panel failed"
ctl wait 10
cap_small=$(full_state 74 110 -10)
echo "small panel far cell: $cap_small"
assert_prop "$cap_small" powered true
ctl key f1 tap >/dev/null || fail "cannot show the HUD again after the panel-cap shots"

# ------------------------------------------------------ per-entity collision
# Upstream's ethereal family overrides getCollisionShape per entity: ethereal
# and fake clear-fluid glass let players pass while every other entity
# collides, the reversed twins the other way round, and ghostly and gravity
# glass let every entity pass while queries without an entity keep the
# ordinary shape. The port expresses that as the content schema's
# collision_context_shapes (the rule is src/collide.rs). Each probe drops an
# entity from y=83 onto the probe cell at y=80: it rests at 81 on a colliding
# block and reaches 80 (the arena floor) when it passes.
say "per-entity collision: the ethereal family by entity class"
ctl command "gamemode survival @s" >/dev/null
ctl command "effect give @s minecraft:resistance 9999 4 true" >/dev/null
ctl command "kill @e[type=minecraft:cow]" >/dev/null 2>&1 || true
ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
LAST_Y=null
player_y() { ctl state | jq -r '.player.position[1] // "null"'; }
player_fall() { # X Z LABEL [Z-OFFSET]
    local x=$1 z=$2 label=$3 dz=${4:-0} tx tz
    tx=$(awk -v x="$x" 'BEGIN{print x + 0.5}')
    tz=$(awk -v z="$z" -v d="$dz" 'BEGIN{print z + 0.5 + d}')
    ctl tp "$tx" 83 "$tz" >/dev/null || fail "tp above $label failed"
    ctl wait 40 >/dev/null
    LAST_Y=$(player_y)
    [ "$LAST_Y" != "null" ] || fail "no player position reading at $label"
    echo "player over $label: y=$LAST_Y"
}
passes() { awk -v y="$LAST_Y" 'BEGIN{exit !(y < 80.9)}'; }
collides() { awk -v y="$LAST_Y" 'BEGIN{exit !(y > 80.9)}'; }
platform() { # X Z BLOCK
    ctl fill "$(( $1 - 1 ))" 80 "$(( $2 - 1 ))" "$(( $1 + 1 ))" 80 "$(( $2 + 1 ))" "glassential:$3" >/dev/null \
        || fail "fill $3 platform failed"
}
entity_y() { # TYPE X Z
    ctl entities 64 "$1" | jq -r --argjson x "$2" --argjson z "$3" \
        '[.entities[] | select(.pos[0] >= $x and .pos[0] < ($x + 1) and .pos[2] >= $z and .pos[2] < ($z + 1))] | first | (.pos[1] // "none")'
}
mob_fall() { # X Z LABEL TYPE
    ctl command "kill @e[type=minecraft:$4]" >/dev/null 2>&1 || true
    # A 1x1 shaft above the 3x3 platform so the mob cannot wander off it between
    # the fall and the read (measured flake: a cow stepped off the ethereal
    # platform and the probe found none at the cell, 49980750803).
    ctl fill "$(( $1 - 1 ))" 81 "$(( $2 - 1 ))" "$(( $1 + 1 ))" 84 "$(( $2 + 1 ))" minecraft:glass >/dev/null \
        || fail "mob shaft walls over $3 failed"
    ctl fill "$1" 81 "$2" "$1" 84 "$2" minecraft:air >/dev/null || fail "mob shaft air over $3 failed"
    ctl summon "$4" "$(awk -v x="$1" 'BEGIN{print x + 0.5}')" 83 "$(awk -v z="$2" 'BEGIN{print z + 0.5}')" >/dev/null \
        || fail "summon $4 above $3 failed"
    ctl wait 40 >/dev/null
    LAST_Y=$(entity_y "$4" "$1" "$2")
    { [ "$LAST_Y" != "none" ] && [ -n "$LAST_Y" ]; } || fail "no $4 at $3 after the fall"
    echo "$4 above $3: y=$LAST_Y"
}

# Ethereal: a player passes, a cow and an item collide.
ctl setblock 20 80 -10 glassential:glass_ethereal >/dev/null || fail "setblock glass_ethereal (collision) failed"
ctl wait 2
player_fall 20 -10 glass_ethereal
passes || fail "the player did not pass through glass_ethereal (y=$LAST_Y)"
# Reversed: a player collides, a cow passes.
ctl setblock 24 80 -10 glassential:glass_ethereal_reverse >/dev/null || fail "setblock glass_ethereal_reverse failed"
ctl wait 2
player_fall 24 -10 glass_ethereal_reverse
collides || fail "the player passed through glass_ethereal_reverse (y=$LAST_Y)"
# Ghostly: everyone passes.
ctl setblock 28 80 -10 glassential:glass_ghostly >/dev/null || fail "setblock glass_ghostly failed"
ctl wait 2
player_fall 28 -10 glass_ghostly
passes || fail "the player did not pass through glass_ghostly (y=$LAST_Y)"
# Fake clear-fluid glass: a player passes.
ctl setblock 32 80 -10 glassential:clear_fluid_fake_glass >/dev/null || fail "setblock clear_fluid_fake_glass failed"
ctl wait 2
player_fall 32 -10 clear_fluid_fake_glass
passes || fail "the player did not pass through clear_fluid_fake_glass (y=$LAST_Y)"
# Gravity glass: everyone passes (its ordinary shape stays for placement).
ctl setblock 36 80 -10 glassential:gravity_glass >/dev/null || fail "setblock gravity_glass failed"
ctl wait 2
player_fall 36 -10 gravity_glass
passes || fail "the player did not pass through gravity_glass (y=$LAST_Y)"
# The shape families carry the same classes: a pane, a trapdoor and a door.
ctl setblock 40 80 -10 glassential:glass_ethereal_pane >/dev/null || fail "setblock glass_ethereal_pane failed"
ctl wait 2
player_fall 40 -10 glass_ethereal_pane
passes || fail "the player did not pass through glass_ethereal_pane (y=$LAST_Y)"
ctl setblock 44 80 -10 "glassential:ghostly_trapdoor[facing=north,half=top,open=false,powered=false,waterlogged=false]" >/dev/null \
    || fail "setblock ghostly_trapdoor failed"
ctl wait 2
player_fall 44 -10 ghostly_trapdoor
passes || fail "the player did not pass through ghostly_trapdoor (y=$LAST_Y)"
ctl setblock 48 80 -10 "glassential:ethereal_door[facing=north,half=lower,hinge=left,open=false,powered=false]" >/dev/null \
    || fail "setblock ethereal_door failed"
ctl wait 2
[ "$(block_state 48 80 -10)" = "glassential:ethereal_door" ] || fail "the ethereal door did not stay placed"
player_fall 48 -10 ethereal_door -0.4
passes || fail "the player did not pass through ethereal_door (y=$LAST_Y)"

# A non-player living entity is the living class.
platform 20 -10 glass_ethereal
mob_fall 20 -10 glass_ethereal cow
collides || fail "the cow passed through glass_ethereal (y=$LAST_Y)"
platform 24 -10 glass_ethereal_reverse
mob_fall 24 -10 glass_ethereal_reverse cow
passes || fail "the cow did not pass through glass_ethereal_reverse (y=$LAST_Y)"
echo "a living entity: collides on ethereal (only players pass), passes on the reverse twin"

# The dropped item is the item class: item movement does carry it.
item_fall() { # X Z LABEL
    ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
    ctl command "summon minecraft:item $(awk -v x="$1" 'BEGIN{print x + 0.5}') 83 $(awk -v z="$2" 'BEGIN{print z + 0.5}') {Item:{id:\"minecraft:stone\",count:1},PickupDelay:32767s}" >/dev/null \
        || fail "summon item above $3 failed"
    ctl wait 40 >/dev/null
    LAST_Y=$(entity_y item "$1" "$2")
    { [ "$LAST_Y" != "none" ] && [ -n "$LAST_Y" ]; } || fail "no item at $3 after the fall"
    echo "item above $3: y=$LAST_Y"
}
ctl setblock 52 80 -10 minecraft:stone >/dev/null || fail "setblock stone (item control) failed"
item_fall 52 -10 "stone (control)"
collides || fail "the item passed through stone (y=$LAST_Y): the item probe cannot observe a collision"
item_fall 20 -10 glass_ethereal
collides || fail "the item passed through glass_ethereal (y=$LAST_Y)"
item_fall 24 -10 glass_ethereal_reverse
passes || fail "the item did not pass through glass_ethereal_reverse (y=$LAST_Y)"
item_fall 28 -10 glass_ghostly
passes || fail "the item did not pass through glass_ghostly (y=$LAST_Y)"
item_fall 36 -10 gravity_glass
passes || fail "the item did not pass through gravity_glass (y=$LAST_Y)"
echo "ethereal: player passes, item collides; reverse: player collides, item passes; ghostly/gravity: player and item pass; fake glass: player passes; pane/trapdoor/door: player passes"

# ------------------------------------------------------ gravity glass falls
# Upstream GravityGlassBlock.entityInside (server only): a downward motion
# below -0.10 is clamped to it, a positive fall distance is cut to a fifth and
# a living entity gets 6 ticks of slow falling. The collision is empty for
# every entity (0.2.9), so an entity really passes through and the rule
# re-applies every tick inside; src/gravity.rs is the rule, support::Gravity
# the glue. Motion, fall distance and effects are read back through /data.
say "gravity glass: an item passes where plain glass holds it, and its fall is clamped"
ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
ctl command "kill @e[type=minecraft:cow]" >/dev/null 2>&1 || true
ctl wait 2
ctl setblock 56 80 -14 minecraft:glass >/dev/null || fail "setblock plain glass (gravity differential) failed"
ctl setblock 60 80 -14 glassential:gravity_glass >/dev/null || fail "setblock gravity glass (differential) failed"
ctl command "summon minecraft:item 56.5 83 -13.5 {Item:{id:\"minecraft:stone\",count:1},PickupDelay:32767s}" >/dev/null || fail "summon item on plain glass failed"
ctl command "summon minecraft:item 60.5 83 -13.5 {Item:{id:\"minecraft:stone\",count:1},PickupDelay:32767s}" >/dev/null || fail "summon item on gravity glass failed"
ctl wait 40
plain_y=$(entity_y item 56 -14)
gravity_y=$(entity_y item 60 -14)
echo "item after 40 ticks: on plain glass y=$plain_y, on gravity glass y=$gravity_y"
{ [ "$plain_y" != "none" ] && [ -n "$plain_y" ]; } || fail "no item resting on plain glass"
{ [ "$gravity_y" != "none" ] && [ -n "$gravity_y" ]; } || fail "no item under gravity glass"
awk -v p="$plain_y" -v g="$gravity_y" 'BEGIN{exit !(p > 80.5 && g < 80.5)}' \
    || fail "gravity glass did not let the item through (plain $plain_y, gravity $gravity_y)"
echo "plain glass lands the item (y=$plain_y), gravity glass lets it reach the floor (y=$gravity_y)"

say "gravity glass clamps a falling item's speed"
ctl fill 20 80 -14 20 119 -14 glassential:gravity_glass >/dev/null || fail "fill gravity column failed"
ctl wait 4
ctl command "summon minecraft:item 20.5 110 -13.5 {Item:{id:\"minecraft:stone\",count:1},PickupDelay:32767s}" >/dev/null || fail "summon clamped item failed"
ctl command "summon minecraft:item 24.5 110 -13.5 {Item:{id:\"minecraft:stone\",count:1},PickupDelay:32767s}" >/dev/null || fail "summon air-control item failed"
ctl wait 15
# /data replies go to chat, and `ctl messages` is newest first: the reply is
# the newest line. A missing reply fails loudly instead of dying in a pipeline.
data_get() { # TARGET FIELD
    ctl command "data get entity $1 $2" >/dev/null 2>&1 || true
    ctl wait 1 >/dev/null
    ctl messages 4 | jq -r '.chat[]' | head -1
}
data_value() { # TARGET FIELD -> the value text
    local line
    line=$(data_get "$1" "$2")
    case "$line" in
        *"has the following entity data: "*) printf '%s\n' "${line#*has the following entity data: }" ;;
        *) fail "no /data reply for $2 on $1 (newest chat: $line)" ;;
    esac
}
vector_y() { echo "$1" | tr -d '[]d ' | cut -d, -f2; }
scalar() { echo "$1" | tr -d 'd'; }
gy=$(vector_y "$(data_value "@e[type=minecraft:item,x=20,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" Motion)")
ay=$(vector_y "$(data_value "@e[type=minecraft:item,x=24,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" Motion)")
echo "after 15 ticks: inside gravity Motion.y=$gy; in air Motion.y=$ay"
awk -v v="$gy" 'BEGIN{exit !(v >= -0.11 && v <= -0.09)}' || fail "gravity glass did not clamp Motion.y ($gy)"
awk -v v="$ay" 'BEGIN{exit !(v < -0.3)}' || fail "the air control was not falling faster ($ay); the clamp assertion cannot distinguish"
echo "the item's fall is clamped inside gravity glass, and the air control falls freely"

say "gravity glass keeps a fifth of the fall distance, not a reset to zero"
gfd=$(scalar "$(data_value "@e[type=minecraft:item,x=20,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" fall_distance)")
afd=$(scalar "$(data_value "@e[type=minecraft:item,x=24,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" fall_distance)")
echo "after 15 ticks: inside fall_distance=$gfd; in air fall_distance=$afd"
# The exact fifth for an item too: the host's fall-distance setter writes
# mobs, players and guests only (Target::Mob | Player | Guest), so the tick
# post writes the cut into the saved field with a data merge command instead
# (support.rs). The band is the cut's fixed point (src/gravity.rs).
awk -v v="$gfd" 'BEGIN{exit !(v > 0.001 && v < 0.2)}' || fail "gravity glass did not cut the item's fall distance to a fifth ($gfd)"
awk -v v="$afd" 'BEGIN{exit !(v > 0.5)}' || fail "the air control item's fall distance is not accumulated ($afd); the cut assertion cannot distinguish"
echo "the item's fall distance is a fifth inside gravity glass, and the air control accumulates"

say "a living entity inside gravity glass gets slow falling"
ctl fill 28 80 -14 28 119 -14 glassential:gravity_glass >/dev/null || fail "fill gravity column (cow) failed"
ctl wait 4
ctl summon cow 28.5 105 -13.5 >/dev/null || fail "summon cow in gravity glass failed"
ctl summon cow 32.5 105 -13.5 >/dev/null || fail "summon control cow failed"
ctl wait 5
cow_effects=$(data_get "@e[type=minecraft:cow,x=28,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" active_effects)
air_cow_effects=$(data_get "@e[type=minecraft:cow,x=32,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" active_effects)
echo "cow in gravity glass: $cow_effects"
echo "cow in air: $air_cow_effects"
echo "$cow_effects" | grep -q "minecraft:slow_falling" || fail "the cow inside gravity glass has no slow falling ($cow_effects)"
[ "$(echo "$cow_effects" | grep -o 'minecraft:slow_falling' | wc -l)" -eq 1 ] || fail "the cow's slow falling stacked into several instances ($cow_effects); vanilla addEffect merges them"
if echo "$air_cow_effects" | grep -q "minecraft:slow_falling"; then fail "the air control cow has slow falling ($air_cow_effects)"; fi
echo "the cow inside gets slow falling; the air cow does not"

say "gravity glass keeps a fifth of the cow's fall distance, not a reset to zero"
# The exact fifth is restored at the tick post for mobs (the host's setter
# writes Target::Mob); the cut's fixed point (src/gravity.rs
# settled_fall_distance) for a cow's per-tick fall is well under 0.2, while a
# reset reads exactly 0 and the air control reads its accumulated fall.
cow_fd=$(scalar "$(data_value "@e[type=minecraft:cow,x=28,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" fall_distance)")
air_cow_fd=$(scalar "$(data_value "@e[type=minecraft:cow,x=32,y=80,z=-14,dx=1,dy=45,dz=1,limit=1]" fall_distance)")
echo "cow inside fall_distance=$cow_fd; in air fall_distance=$air_cow_fd"
awk -v v="$cow_fd" 'BEGIN{exit !(v > 0.001 && v < 0.2)}' || fail "gravity glass did not cut the cow's fall distance to a fifth ($cow_fd)"
awk -v v="$air_cow_fd" 'BEGIN{exit !(v > 0.3)}' || fail "the air control cow's fall distance is not accumulated ($air_cow_fd)"
echo "the cow's fall distance is a fifth inside gravity glass, and the air cow accumulates"

say "the player half: the fall cut and slow falling, against the air control"
ctl command "gamemode survival @s" >/dev/null
ctl command "effect give @s minecraft:resistance 9999 4 true" >/dev/null
ctl fill 36 80 -14 36 119 -14 glassential:gravity_glass >/dev/null || fail "fill gravity column (player) failed"
ctl wait 4
ctl tp 36.5 100 -13.5 >/dev/null || fail "tp into the gravity column failed"
ctl wait 2
start_y=$(player_y)
ctl wait 10
end_y=$(player_y)
pfd=$(scalar "$(data_value @s fall_distance)")
pfx=$(data_get @s active_effects)
drop=$(awk -v a="$start_y" -v b="$end_y" 'BEGIN{print a - b}')
echo "player inside gravity: y $start_y -> $end_y (dropped $drop), fall_distance=$pfd effects=$pfx"
awk -v d="$drop" 'BEGIN{exit !(d < 3.0)}' || fail "the player was not held by the clamp (dropped $drop)"
# Upstream's exact fifth: the recurrence settles near fall*0.2/0.8 (< 0.05 here),
# while a reset reads exactly 0 and no cut reads the air's several blocks.
awk -v v="$pfd" 'BEGIN{exit !(v > 0.001 && v < 0.2)}' || fail "the player's fall distance was not cut to a fifth ($pfd)"
echo "$pfx" | grep -q "minecraft:slow_falling" || fail "the player inside gravity glass has no slow falling ($pfx)"
# Family inversion: a SELFTEST=gravity-cut run asserts the reset premise and must fail.
if [ "$SELFTEST" = 1 ] || [ "$SELFTEST" = gravity-cut ]; then
    selftest_marker="(selftest, must fail)"
    [ "$SELFTEST" = 1 ] || selftest_marker="(selftest: must fail)"
    awk -v v="$pfd" 'BEGIN{exit !(v == 0.0)}' || fail "SELFTEST gravity-cut $selftest_marker: the player's fall distance read $pfd, not the reset to 0; the inverted assertion did not observe its false premise"
    fail "SELFTEST gravity-cut $selftest_marker: the player's fall distance was reset to 0 as the inverted assertion claims"
fi
if [ "$SELFTEST" = 1 ]; then
    awk -v d="$drop" 'BEGIN{exit !(d > 5.0)}' || fail "SELFTEST gravity (selftest, must fail): the player inside gravity glass dropped only $drop; the inverted assertion did not observe its false premise"
    fail "SELFTEST gravity (selftest, must fail): the player dropped $drop inside gravity glass as asserted"
fi
# Wait the inside slow falling out on the ground first, so the control is a
# clean fall (measured: a control taken 2 ticks after leaving fell at the
# lingering slow-falling rate, 2.61 blocks).
ctl tp 0.5 80 2.5 >/dev/null
ctl wait 10 >/dev/null
ctl tp 40.5 110 -13.5 >/dev/null || fail "tp for the player air control failed"
ctl wait 2
air_start=$(player_y)
ctl wait 10
air_end=$(player_y)
afd=$(scalar "$(data_value @s fall_distance)")
afx=$(data_get @s active_effects)
air_drop=$(awk -v a="$air_start" -v b="$air_end" 'BEGIN{print a - b}')
echo "player in air: y $air_start -> $air_end (dropped $air_drop), fall_distance=$afd effects=$afx"
awk -v d="$air_drop" 'BEGIN{exit !(d > 4.0)}' || fail "the free-falling player did not drop ($air_drop); the clamp assertion cannot distinguish"
awk -v v="$afd" 'BEGIN{exit !(v > 2.0)}' || fail "the free-falling player's fall distance is not accumulated ($afd)"
if echo "$afx" | grep -q "minecraft:slow_falling"; then fail "the air control player has slow falling ($afx)"; fi
echo "the player half observes the fall cut and slow falling, and the air control observes neither"
# The air control's fall distance is still on the player: land under slow
# falling (zero fall damage) before clearing the effects, and assert the
# health, so a rough landing is loud rather than a later phase's flake.
ctl command "effect give @s minecraft:slow_falling 10 0 true" >/dev/null
ctl tp 0.5 80 2.5 >/dev/null
ctl wait 5 >/dev/null
ctl command "effect clear @s" >/dev/null
ctl command "gamemode creative @s" >/dev/null
ctl wait 2
health_after=$(ctl state | jq -r '.player.health // "null"')
awk -v h="$health_after" 'BEGIN{exit !(h+0 >= 10)}' || fail "the player is hurt after the gravity probes (health $health_after)"

if [ "$SELFTEST" = 1 ]; then
    # Invert the ethereal player-passes assertion: a player must be stopped.
    player_fall 20 -10 glass_ethereal
    collides || fail "SELFTEST collision: the player fell through glass_ethereal (y=$LAST_Y); the inverted assertion did not observe its false premise"
    fail "SELFTEST collision: the player was stopped by glass_ethereal (y=$LAST_Y) as asserted"
fi
ctl command "kill @e[type=minecraft:cow]" >/dev/null 2>&1 || true
ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
ctl command "effect clear @s" >/dev/null
ctl command "gamemode creative @s" >/dev/null
ctl tp 0.5 80 2.5 >/dev/null

# ------------------------------------------------------------- one-way glass
# Upstream: opaque_face defaults NORTH, placement aims it opposite the
# look, clicking a face with a block item re-aims it there and stores that
# block as the mimic; the baked model draws the mimic on the opaque face and
# glass elsewhere (static per state, backface-culled from behind). The pin
# cannot load the custom model, so the block entity renderer draws the same
# cube (src/support.rs OneWay).
say "one-way glass binds opaque_face on both variants"
for id in one_way_glass tinted_one_way_glass; do
    ctl setblock 62 81 16 "glassential:$id[opaque_face=east]" >/dev/null || fail "setblock $id[opaque_face=east] failed"
    ctl wait 2
    assert_prop "$(full_state 62 81 16)" opaque_face east
    ctl setblock 62 81 16 "glassential:$id[opaque_face=down]" >/dev/null || fail "setblock $id[opaque_face=down] failed"
    ctl wait 2
    assert_prop "$(full_state 62 81 16)" opaque_face down
    ctl setblock 62 81 16 minecraft:air >/dev/null
done
echo "one-way binds: both variants take opaque_face=east/down"

# The placement default: a fresh placement takes the face OPPOSITE the
# placer's nearest looking direction (src/oneway.rs placement_opaque, unit
# tested; this is its first in-game read). The look is set explicitly and read
# back from `ctl state`, and asserted in its sector - the expected face
# follows from that sector, never from the placed state.
say "one-way placement default: opaque_face is opposite the nearest look"
ctl command "clear @s" >/dev/null
ctl give glassential:one_way_glass 8 >/dev/null || fail "cannot give one-way glass for the placement phase"
ctl wait 2
ctl select glassential:one_way_glass >/dev/null || fail "cannot select the one-way glass"
ctl wait 2
placement_aim() { # SECTOR(down|east)
    read -r PLACE_YAW PLACE_PITCH <<< "$(ctl state | jq -r '[.player.yaw, .player.pitch] | @tsv')"
    case $1 in
        down) awk -v p="$PLACE_PITCH" 'BEGIN{exit !(p > 45)}' || fail "the placement aim pitch $PLACE_PITCH is not a down look" ;;
        east) awk -v y="$PLACE_YAW" 'BEGIN{ y = (y % 360 + 360) % 360; exit !(y > 225 && y < 315) }' || fail "the placement aim yaw $PLACE_YAW is not an east look" ;;
    esac
}
place_default() { # LOOK_X LOOK_Y LOOK_Z X Y Z SECTOR EXPECTED_FACE
    # The look is set first and given to the server (several ticks) before the raw
    # click: `ctl place` aims and clicks in one task, and the measured server-side
    # placement then used the rotation from BEFORE the aim (a down aim placed
    # opaque_face=east on run 51021726570).
    ctl look-at "$1" "$2" "$3" >/dev/null || fail "cannot look at $1 $2 $3"
    ctl wait 4
    ctl mouse right click >/dev/null || fail "cannot right-click at $1 $2 $3"
    ctl wait 2
    placement_aim "$7"
    PLACE_STATE=$(full_state "$4" "$5" "$6")
    echo "placement aim yaw=$PLACE_YAW pitch=$PLACE_PITCH -> $PLACE_STATE (expected opaque_face=$8)"
    assert_prop "$PLACE_STATE" opaque_face "$8"
    ctl setblock "$4" "$5" "$6" minecraft:air >/dev/null
}
# Looking down: one floor cell is a hole with its support one block lower, so
# the aim at that support is steeply down (the ray passes through the hole).
ctl tp 70.5 80 14.5 >/dev/null || fail "tp for the placement phase failed"
ctl setblock 71 79 14 minecraft:air >/dev/null || fail "dig the placement hole failed"
ctl setblock 71 78 14 minecraft:stone >/dev/null || fail "setblock the placement support failed"
ctl wait 4
place_default 71.5 79 14.5 71 79 14 down up
# Looking east: a support block east of the target, seen through it and
# clicked on its west face (a face behind the support would be unclickable).
ctl setblock 71 81 14 minecraft:stone >/dev/null || fail "setblock the east placement support failed"
ctl tp 68.5 80 14.5 >/dev/null || fail "tp for the east placement failed"
ctl wait 4
place_default 71 81.5 14.5 70 81 14 east west
if [ "$SELFTEST" = oneway-placement ]; then
    # The inverted assertion: the face equals the look direction (east).
    [ "$(prop "$PLACE_STATE" opaque_face)" = "east" ] || fail "SELFTEST oneway-placement (selftest: must fail): the east placement read opaque_face=$(prop "$PLACE_STATE" opaque_face), not the look direction east; the inverted assertion did not observe its false premise"
    fail "SELFTEST oneway-placement (selftest: must fail): the face equalled the look direction as asserted"
fi
ctl setblock 71 81 14 minecraft:air >/dev/null
ctl setblock 71 78 14 minecraft:air >/dev/null
ctl setblock 71 79 14 minecraft:stone >/dev/null
echo "one-way placement: looking down places opaque_face=up, looking east places west"

# The mimic is drawn on the opaque face only from the side that face points
# to; from the far side the block is see-through. The draw is double-sided, so
# the renderer culls the mimic against the camera (src/oneway.rs). Per face:
# the probe at P, a 3x3x3 diamond wall five cells out on the face's side, and
# one camera spot on each side, each shot read back by hue.
oneway_red() { local r=$1 g=$2 b=$3; [ "$r" -gt 8 ] && [ "$r" -ge $((2 * g)) ] && [ "$r" -ge $((2 * b)) ]; }
oneway_shoot() { # TP_X TP_Y TP_Z LOOK_X LOOK_Y LOOK_Z PNG
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp for one-way shot $7 failed"
    ctl wait 2
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 3
    # Re-anchor before the shot: a creative player falls after a tp, so the camera
    # would otherwise be off the aimed height by now.
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp re-anchor for one-way shot $7 failed"
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 1
    ctl screenshot "$SHOT_DIR/$7" >/dev/null || fail "one-way screenshot $7 failed"
}
ow_x=60; ow_y=100; ow_z=10
ow_look="$ow_x.5 $ow_y.5 $ow_z.5"
oneway_pair() { # VARIANT FACE MIMIC_PNG THROUGH_PNG -> OW_MIMIC_RGB, OW_THROUGH_RGB
    ctl setblock "$ow_x" "$ow_y" "$ow_z" "glassential:$1[opaque_face=$2]" >/dev/null || fail "setblock $1[$2] failed"
    ctl wait 2
    ctl command "data merge block $ow_x $ow_y $ow_z {Mimic:\"minecraft:red_wool\"}" >/dev/null || fail "data merge the mimic for $2 failed"
    ctl wait 4
    oneway_shoot $mimic_tp $ow_look "$3"
    oneway_shoot $through_tp $ow_look "$4"
    OW_MIMIC_RGB=$(probe_rgb "$SHOT_DIR/$3" 0 -80)
    OW_THROUGH_RGB=$(probe_rgb "$SHOT_DIR/$4" 0 -60)
}
say "one-way: each of the six opaque faces draws the mimic from its side and is see-through from the far side"
for face in down up north south west east; do
    case $face in
        down)  wall="$ow_x $((ow_y - 5)) $ow_z"; mimic_tp="$ow_x.5 $((ow_y - 2)) $ow_z.5"; through_tp="$ow_x.5 $((ow_y + 1)) $ow_z.5" ;;
        up)    wall="$ow_x $((ow_y + 5)) $ow_z"; mimic_tp="$ow_x.5 $((ow_y + 1)) $ow_z.5"; through_tp="$ow_x.5 $((ow_y - 2)) $ow_z.5" ;;
        north) wall="$ow_x $ow_y $((ow_z - 5))"; mimic_tp="$ow_x.5 $((ow_y - 1)) $((ow_z - 2)).5"; through_tp="$ow_x.5 $((ow_y - 1)) $((ow_z + 2)).5" ;;
        south) wall="$ow_x $ow_y $((ow_z + 5))"; mimic_tp="$ow_x.5 $((ow_y - 1)) $((ow_z + 2)).5"; through_tp="$ow_x.5 $((ow_y - 1)) $((ow_z - 2)).5" ;;
        west)  wall="$((ow_x - 5)) $ow_y $ow_z"; mimic_tp="$((ow_x - 2)).5 $((ow_y - 1)) $ow_z.5"; through_tp="$((ow_x + 2)).5 $((ow_y - 1)) $ow_z.5" ;;
        east)  wall="$((ow_x + 5)) $ow_y $ow_z"; mimic_tp="$((ow_x + 2)).5 $((ow_y - 1)) $ow_z.5"; through_tp="$((ow_x - 2)).5 $((ow_y - 1)) $ow_z.5" ;;
    esac
    read -r wx wy wz <<< "$wall"
    ctl command "fill $((wx - 1)) $((wy - 1)) $((wz - 1)) $((wx + 1)) $((wy + 1)) $((wz + 1)) minecraft:diamond_block" >/dev/null || fail "fill the diamond wall for $face failed"
    oneway_pair one_way_glass "$face" "oneway-$face-mimic.png" "oneway-$face-through.png"
    read -r mr mg mb <<< "$OW_MIMIC_RGB"
    read -r tr tg tb <<< "$OW_THROUGH_RGB"
    echo "one-way $face: mimic side RGB $mr $mg $mb, far side RGB $tr $tg $tb"
    oneway_red "$mr" "$mg" "$mb" || fail "one-way[$face]: the mimic side ($mr $mg $mb) is not the red wool mimic"
    if oneway_red "$tr" "$tg" "$tb"; then fail "one-way[$face]: the far side drew the mimic ($tr $tg $tb); it must be see-through"; fi
    [ "$tg" -gt 12 ] || fail "one-way[$face]: the far side ($tr $tg $tb) is too dark to prove the diamond wall shows through"
    if [ "$SELFTEST" = oneway-faces ]; then
        oneway_red "$tr" "$tg" "$tb" || fail "SELFTEST oneway-faces (selftest: must fail): the far side of $face did not draw the mimic (RGB $tr $tg $tb); the inverted assertion did not observe its false premise"
        fail "SELFTEST oneway-faces (selftest: must fail): the far side of $face drew the mimic as asserted"
    fi
    plain_sum=$((tr + tg + tb))
    oneway_pair tinted_one_way_glass "$face" "tinted-$face-mimic.png" "tinted-$face-through.png"
    read -r tmr tmg tmb <<< "$OW_MIMIC_RGB"
    read -r ttr ttg ttb <<< "$OW_THROUGH_RGB"
    tinted_sum=$((ttr + ttg + ttb))
    echo "tinted one-way $face: mimic side RGB $tmr $tmg $tmb, far side RGB $ttr $ttg $ttb (plain far-side sum $plain_sum, tinted sum $tinted_sum)"
    oneway_red "$tmr" "$tmg" "$tmb" || fail "tinted one-way[$face]: the mimic side ($tmr $tmg $tmb) is not the red wool mimic"
    if oneway_red "$ttr" "$ttg" "$ttb"; then fail "tinted one-way[$face]: the far side drew the mimic ($ttr $ttg $ttb)"; fi
    [ "$ttg" -gt "$ttr" ] || fail "tinted one-way[$face]: the far side ($ttr $ttg $ttb) does not keep the diamond wall's cool hue"
    [ "$tinted_sum" -lt "$plain_sum" ] || fail "tinted one-way[$face]: the tinted glass side (sum $tinted_sum) is not darker than plain glass (sum $plain_sum) against the same wall"
    ctl setblock "$ow_x" "$ow_y" "$ow_z" minecraft:air >/dev/null
    ctl command "fill $((wx - 1)) $((wy - 1)) $((wz - 1)) $((wx + 1)) $((wy + 1)) $((wz + 1)) minecraft:air" >/dev/null
done
echo "one-way: 6/6 opaque faces draw the mimic from their side and stay see-through from the far side; the tinted variant's glass side is darker than the plain one"

# The click rules: a block item sets the clicked face and its mimic, a stick
# changes neither, another one-way glass is refused and places nothing.
say "one-way click rules: block item sets face+mimic, stick changes neither, one-way refused"
ctl setblock 66 81 16 "glassential:one_way_glass[opaque_face=north]" >/dev/null || fail "setblock one-way probe failed"
ctl setblock 69 81 16 minecraft:diamond_block >/dev/null || fail "setblock diamond block beyond one-way failed"
ctl command "data merge block 66 81 16 {Mimic:\"minecraft:diamond_block\"}" >/dev/null || fail "seed the one-way mimic failed"
ctl tp 68.5 80 16.5 >/dev/null
ctl wait 4
ctl give minecraft:stick 1 >/dev/null || fail "cannot give a stick"
ctl wait 2
ctl select minecraft:stick >/dev/null || fail "cannot select the stick"
ctl wait 2
ctl interact 66 81 16 east >/dev/null || fail "cannot click the one-way east face with a stick"
ctl wait 2
assert_prop "$(full_state 66 81 16)" opaque_face north
stick_mimic=$(block_data 66 81 16 Mimic)
echo "after the stick click: $(full_state 66 81 16), Mimic=$stick_mimic"
case "$stick_mimic" in *diamond_block*) ;; *) fail "the stick click changed the mimic ($stick_mimic)" ;; esac
ctl give minecraft:red_wool 1 >/dev/null || fail "cannot give red wool for the disguise"
ctl wait 2
ctl select minecraft:red_wool >/dev/null || fail "cannot select red wool"
ctl wait 2
ctl interact 66 81 16 east >/dev/null || fail "cannot click the one-way east face with red wool"
ctl wait 2
probe_state=$(full_state 66 81 16)
wool_mimic=$(block_data 66 81 16 Mimic)
echo "after the red wool click: $probe_state, Mimic=$wool_mimic"
assert_prop "$probe_state" opaque_face east
case "$wool_mimic" in *red_wool*) ;; *) fail "the red wool click stored no red wool mimic ($wool_mimic)" ;; esac
ctl give glassential:one_way_glass 1 >/dev/null || fail "cannot give a one-way glass"
ctl wait 2
ctl select glassential:one_way_glass >/dev/null || fail "cannot select a one-way glass"
ctl wait 2
ctl interact 66 81 16 east >/dev/null || fail "cannot click the one-way east face with another one-way glass"
ctl wait 2
refused_state=$(full_state 66 81 16)
refused_mimic=$(block_data 66 81 16 Mimic)
echo "after the one-way click: $refused_state, Mimic=$refused_mimic, 67 81 16=$(block_state 67 81 16)"
assert_prop "$refused_state" opaque_face east
case "$refused_mimic" in *red_wool*) ;; *) fail "the refused one-way click changed the mimic ($refused_mimic)" ;; esac
# Upstream's FAIL refuses the mimic (the recursion guard); vanilla's item
# useOn may still place the held glass beside it, so only a foreign block is
# a failure here. The cell is cleared for the shots.
case "$(block_state 67 81 16)" in
    minecraft:air|glassential:one_way_glass) ;;
    *) fail "the refused one-way click left '$(block_state 67 81 16)' at 67 81 16" ;;
esac
ctl setblock 67 81 16 minecraft:air >/dev/null
teleport_look() { # x y z tx ty tz
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp for one-way shot failed"
    ctl wait 3
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 8
    # Re-anchor before the shot: a creative player falls after a tp, so the camera
    # would otherwise be several blocks lower than the aimed height by now.
    ctl tp "$1" "$2" "$3" >/dev/null || fail "tp re-anchor for one-way shot failed"
    ctl look-at "$4" "$5" "$6" >/dev/null || true
    ctl wait 1
    ctl state | jq -c '{pos:.player.position, dim:.dimension}'
    ctl state | jq -c '.. | objects | select(.yaw? or .pitch?) | {yaw, pitch}'
}
teleport_look 68.5 80 16.5 66.5 81.5 16.5
ctl screenshot "$SHOT_DIR/oneway-east.png" >/dev/null || fail "one-way east screenshot failed"
read -r er eg eb <<< "$(probe_rgb "$SHOT_DIR/oneway-east.png" 0 -80)"
echo "one-way east (mimic side) centre RGB: $er $eg $eb"
if [ "$SELFTEST" = 1 ]; then
    [ "$eg" -gt "$er" ] || fail "SELFTEST one-way: east centre was not cyan-dominant (RGB $er $eg $eb); the inverted assertion did not observe its false premise"
    fail "SELFTEST one-way: east centre read cyan-dominant (RGB $er $eg $eb) as asserted"
fi
# Red wool: red-dominant whatever the light does (the BE draws at the block's own light).
# The hue is the identity of the mimic face; the absolute brightness varies with exposure
# (measured 34 9 7 at 0.2.8 and 17 4 4 at 0.2.9 on the same face).
oneway_red "$er" "$eg" "$eb" || fail "east centre ($er $eg $eb) is not the red wool mimic face"
teleport_look 64.5 80 16.5 69.5 81.5 16.5
ctl screenshot "$SHOT_DIR/oneway-west.png" >/dev/null || fail "one-way west screenshot failed"
# Sample above the crosshair: the crosshair is drawn at the centre, and the
# chat overlay runs up the lower-left, both of which would dominate a centre
# patch; the diamond block spans this offset at this camera distance.
read -r wr wg wb <<< "$(probe_rgb "$SHOT_DIR/oneway-west.png" 0 -40)"
echo "one-way west (through glass) centre RGB: $wr $wg $wb"
# The diamond beyond the glass: cool (cyan/blue), never the red mimic.
[ "$wg" -gt 15 ] && [ "$wg" -gt "$wr" ] && [ "$wb" -gt "$wr" ] || fail "west centre ($wr $wg $wb) does not show the diamond block through the glass"
echo "one-way: east face disguised as red wool, west side transparent to the diamond block beyond"

# --------------------------------------------------------------------- stairs
# The two colorable stairs copy the oak stairs class: shape is derived from
# the neighbours at the same half. A straight stair reads shape=straight; an
# L corner derives inner/outer shapes on the corner blocks (echoed in full
# below so the exact derived values are in the log). Recipes craft in the
# shape phase's table run (craft_shapes covers all 96 carried shape recipes).
say "colorable stairs bind straight, and L corners derive inner/outer shapes"
for id in colorable_glass_stairs colorable_stained_glass_stairs; do
    ctl setblock 62 80 16 "glassential:$id[facing=south,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock stair $id failed"
    ctl wait 2
    st=$(full_state 62 80 16)
    echo "stair bind $id: $st"
    assert_prop "$st" facing south; assert_prop "$st" half bottom; assert_prop "$st" waterlogged false
done
ctl setblock 66 80 16 "glassential:colorable_glass_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock straight stair (L probe) failed"
ctl wait 4
straight_stair=$(full_state 66 80 16)
echo "straight stair: $straight_stair"
if [ "$SELFTEST" = 1 ]; then
    assert_prop "$straight_stair" shape inner_left
    fail "SELFTEST straight-stair: the straight stair read shape=inner_left as asserted"
fi
assert_prop "$straight_stair" shape straight
sprop() { echo "$1" | grep -o "$2=[a-z_]*" | head -1 | cut -d= -f2; }
# Outer corner: a stair facing east with a south-facing stair in front of it
# (east neighbour) derives outer_right (measured run 49724043514).
ctl setblock 66 80 16 "glassential:colorable_glass_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock outer corner A failed"
ctl setblock 67 80 16 "glassential:colorable_glass_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock outer corner B failed"
ctl wait 4
outer_stair=$(full_state 66 80 16)
echo "outer corner (east stair, south-facing in front): $outer_stair"
[ "$(sprop "$outer_stair" shape)" = "outer_right" ] || fail "east stair with south-facing front neighbour read shape=$(sprop "$outer_stair" shape), expected outer_right"
# Inner corner: a stair facing east with a north-facing stair behind it
# (west neighbour) derives inner_left (measured run 49729771932).
ctl setblock 70 80 16 "glassential:colorable_glass_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock inner corner A failed"
ctl setblock 69 80 16 "glassential:colorable_glass_stairs[facing=north,half=bottom,shape=straight,waterlogged=false]" >/dev/null || fail "setblock inner corner B failed"
ctl wait 4
inner_stair=$(full_state 70 80 16)
echo "inner corner (east stair, north-facing behind): $inner_stair"
[ "$(sprop "$inner_stair" shape)" = "inner_left" ] || fail "east stair with north-facing behind neighbour read shape=$(sprop "$inner_stair" shape), expected inner_left"
echo "stairs: straight binds, outer_right and inner_left corners derive exact"

# ------------------------------------------------------------- wood + dyed
say "wood-glass and dyed doors/trapdoors bind their template states"
WOOD_DOORS="oak_glass_door spruce_glass_door birch_glass_door acacia_glass_door jungle_glass_door dark_oak_glass_door crimson_glass_door warped_glass_door iron_glass_door mangrove_glass_door bamboo_glass_door cherry_glass_door"
WOOD_TRAPDOORS="oak_glass_trapdoor spruce_glass_trapdoor birch_glass_trapdoor acacia_glass_trapdoor jungle_glass_trapdoor dark_oak_glass_trapdoor crimson_glass_trapdoor warped_glass_trapdoor iron_glass_trapdoor mangrove_glass_trapdoor bamboo_glass_trapdoor cherry_glass_trapdoor"
DYED_DOORS="black_glass_door blue_glass_door brown_glass_door cyan_glass_door gray_glass_door green_glass_door light_blue_glass_door light_gray_glass_door lime_glass_door magenta_glass_door orange_glass_door pink_glass_door purple_glass_door red_glass_door white_glass_door yellow_glass_door"
DYED_TRAPDOORS="black_glass_trapdoor blue_glass_trapdoor brown_glass_trapdoor cyan_glass_trapdoor gray_glass_trapdoor green_glass_trapdoor light_blue_glass_trapdoor light_gray_glass_trapdoor lime_glass_trapdoor magenta_glass_trapdoor orange_glass_trapdoor pink_glass_trapdoor purple_glass_trapdoor red_glass_trapdoor white_glass_trapdoor yellow_glass_trapdoor"
wood_i=0
wood_xy() { echo "$(( -14 + (wood_i % 16) * 2 )) $(( 100 + (wood_i / 16) * 8 ))"; }
for id in $WOOD_DOORS $DYED_DOORS; do
    read -r sx sy <<< "$(wood_xy)"; wood_i=$((wood_i + 1))
    ctl setblock "$sx" "$sy" 18 "glassential:$id[facing=south,half=lower,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock door $id (lower) failed"
    ctl setblock "$sx" "$((sy + 1))" 18 "glassential:$id[facing=south,half=upper,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock door $id (upper) failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 18)
    assert_prop "$st" facing south; assert_prop "$st" half lower; assert_prop "$st" hinge left; assert_prop "$st" open false
    assert_prop "$(full_state "$sx" "$((sy + 1))" 18)" half upper
done
echo "28/28 wood+dyed doors bind facing/half/hinge/open in both halves"
for id in $WOOD_TRAPDOORS $DYED_TRAPDOORS; do
    read -r sx sy <<< "$(wood_xy)"; wood_i=$((wood_i + 1))
    ctl setblock "$sx" "$sy" 18 "glassential:$id[facing=south,open=false,half=bottom,powered=false,waterlogged=false]" >/dev/null || fail "setblock trapdoor $id failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 18)
    assert_prop "$st" facing south; assert_prop "$st" half bottom; assert_prop "$st" open false; assert_prop "$st" waterlogged false
done
echo "28/28 wood+dyed trapdoors bind facing/open/half/waterlogged"

say "a wood door opens and a dyed trapdoor opens on interact"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl tp 64.5 80 16.5 >/dev/null
ctl wait 3
ctl setblock 66 80 18 "glassential:oak_glass_door[facing=south,half=lower,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock oak_glass_door probe failed"
ctl setblock 66 81 18 "glassential:oak_glass_door[facing=south,half=upper,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock oak_glass_door upper probe failed"
ctl wait 4
ctl look-at-block 66 80 18 >/dev/null || true
ctl interact 66 80 18 >/dev/null || fail "cannot interact with the oak glass door"
ctl wait 4
assert_prop "$(full_state 66 80 18)" open true
assert_prop "$(full_state 66 81 18)" open true
echo "the wood-glass door opens in both halves on interact"
ctl setblock 68 80 18 "glassential:red_glass_trapdoor[facing=south,open=false,half=bottom,powered=false,waterlogged=false]" >/dev/null || fail "setblock red_glass_trapdoor probe failed"
ctl wait 4
dyed_state=$(full_state 68 80 18)
echo "dyed trapdoor before interact: $dyed_state"
if [ "$SELFTEST" = 1 ]; then
    assert_prop "$dyed_state" open true
    fail "SELFTEST closed-dyed-trapdoor: the closed trapdoor read open=true as asserted"
fi
assert_prop "$dyed_state" open false
ctl tp 66.5 80 17.5 >/dev/null
ctl wait 3
ctl look-at-block 68 80 18 >/dev/null || true
ctl wait 2
trap_reply=$(ctl interact 68 80 18 2>&1) || { echo "trapdoor interact reply: $trap_reply"; fail "cannot interact with the red glass trapdoor"; }
echo "trapdoor interact reply: $trap_reply"
ctl wait 4
assert_prop "$(full_state 68 80 18)" open true
echo "the dyed trapdoor opens on interact"
echo "wood+dyed: 56 binds, door and dyed trapdoor open"


# --------------------------------------------------------------------- shapes
# The 38 functional shapes (11 panes, 3 slabs, 12 doors, 12 trapdoors) copy
# their vanilla templates' classes, so the template states bind exactly and
# placement behaviour (pane connection, door/trapdoor opening, slab type)
# comes from the class. Every recipe is crafted in the table below.
say "panes, slabs, doors and trapdoors bind their template states"
SHAPE_PANES="glass_dark_ethereal_pane glass_dark_ethereal_reverse_pane glass_ethereal_pane glass_ethereal_reverse_pane glass_redstone_pane glass_redstone_tinted_pane glass_ghostly_pane glass_light_pane glass_light_tinted_pane colorable_glass_pane colorable_stained_glass_pane"
SHAPE_SLABS="colorable_glass_slab colorable_stained_glass_slab glass_slab"
SHAPE_DOORS="glass_door dark_ethereal_door dark_ethereal_reverse_door ethereal_door ethereal_reverse_door light_door redstone_door ghostly_door obsidian_door tinted_glass_door colorable_glass_door colorable_stained_glass_door"
SHAPE_TRAPDOORS="glass_trapdoor dark_ethereal_trapdoor dark_ethereal_reverse_trapdoor ethereal_trapdoor ethereal_reverse_trapdoor redstone_trapdoor ghostly_trapdoor light_trapdoor obsidian_trapdoor tinted_glass_trapdoor colorable_glass_trapdoor colorable_stained_glass_trapdoor"
shape_i=0
shape_xy() { # -> "x y" on a sparse grid above the platform
    echo "$(( -14 + (shape_i % 16) * 2 )) $(( 84 + (shape_i / 16) * 8 ))"
}
for id in $SHAPE_PANES; do
    read -r sx sy <<< "$(shape_xy)"; shape_i=$((shape_i + 1))
    ctl setblock "$sx" "$sy" 14 "glassential:$id[north=true,south=false,east=false,west=true,waterlogged=false]" >/dev/null || fail "setblock pane $id failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 14)
    assert_prop "$st" north true; assert_prop "$st" west true; assert_prop "$st" waterlogged false
done
echo "11/11 panes bind north/west/waterlogged states"
for id in $SHAPE_SLABS; do
    read -r sx sy <<< "$(shape_xy)"; shape_i=$((shape_i + 1))
    ctl setblock "$sx" "$sy" 14 "glassential:$id[type=bottom,waterlogged=false]" >/dev/null || fail "setblock slab $id failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 14)
    assert_prop "$st" type bottom; assert_prop "$st" waterlogged false
    ctl setblock "$sx" "$sy" 14 "glassential:$id[type=double,waterlogged=false]" >/dev/null || fail "setblock double slab $id failed"
    ctl wait 2
    assert_prop "$(full_state "$sx" "$sy" 14)" type double
done
echo "3/3 slabs bind bottom and double types"
for id in $SHAPE_DOORS; do
    read -r sx sy <<< "$(shape_xy)"; shape_i=$((shape_i + 1))
    ctl setblock "$sx" "$sy" 14 "glassential:$id[facing=south,half=lower,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock door $id (lower) failed"
    ctl setblock "$sx" "$((sy + 1))" 14 "glassential:$id[facing=south,half=upper,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock door $id (upper) failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 14)
    assert_prop "$st" facing south; assert_prop "$st" half lower; assert_prop "$st" hinge left; assert_prop "$st" open false
    assert_prop "$(full_state "$sx" "$((sy + 1))" 14)" half upper
done
echo "12/12 doors bind facing/half/hinge/open in both halves"
for id in $SHAPE_TRAPDOORS; do
    read -r sx sy <<< "$(shape_xy)"; shape_i=$((shape_i + 1))
    ctl setblock "$sx" "$sy" 14 "glassential:$id[facing=south,open=false,half=bottom,powered=false,waterlogged=false]" >/dev/null || fail "setblock trapdoor $id failed"
    ctl wait 2
    st=$(full_state "$sx" "$sy" 14)
    assert_prop "$st" facing south; assert_prop "$st" half bottom; assert_prop "$st" open false; assert_prop "$st" waterlogged false
done
echo "12/12 trapdoors bind facing/open/half/waterlogged"

say "a placed pane connects to its neighbour; doors and trapdoors open; a placed slab is bottom"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl tp 64.5 80 12.5 >/dev/null
ctl wait 3
place_glass 68 80 12 glassential:glass_light_pane
ctl wait 4
isolated_pane=$(full_state 68 80 12)
echo "isolated placed pane: $isolated_pane"
if [ "$SELFTEST" = 1 ]; then
    assert_prop "$isolated_pane" north true
    fail "SELFTEST flat-pane: the isolated pane was connected (north=true) as asserted"
fi
for key in north south east west; do assert_prop "$isolated_pane" "$key" false; done
place_glass 68 80 13 glassential:glass_light_pane
ctl wait 4
assert_prop "$(full_state 68 80 13)" north true
assert_prop "$(full_state 68 80 12)" south true
echo "the second placed pane connects both ways (flat pane connects only when sided)"
# Doors/trapdoors are setblock-placed for the interact leg: `ctl place`
# needs a visible face within reach of the player, which a two-high door
# cell does not offer from the rig's standing spot (measured: "no visible
# face to place … against"). The opening itself is the template class's.
ctl setblock 66 80 15 "glassential:light_door[facing=south,half=lower,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock light door (interact probe) failed"
ctl setblock 66 81 15 "glassential:light_door[facing=south,half=upper,hinge=left,open=false,powered=false]" >/dev/null || fail "setblock light door upper failed"
ctl wait 4
door_state=$(full_state 66 80 15)
echo "light door lower before interact: $door_state"
assert_prop "$door_state" half lower
assert_prop "$door_state" open false
ctl look-at-block 66 80 15 >/dev/null || true
ctl interact 66 80 15 >/dev/null || fail "cannot interact with the light door"
ctl wait 4
assert_prop "$(full_state 66 80 15)" open true
assert_prop "$(full_state 66 81 15)" open true
echo "the door opens in both halves on interact"
ctl setblock 68 80 15 "glassential:light_trapdoor[facing=south,open=false,half=bottom,powered=false,waterlogged=false]" >/dev/null || fail "setblock light trapdoor (interact probe) failed"
ctl wait 4
assert_prop "$(full_state 68 80 15)" half bottom
assert_prop "$(full_state 68 80 15)" open false
ctl look-at-block 68 80 15 >/dev/null || true
ctl interact 68 80 15 >/dev/null || fail "cannot interact with the light trapdoor"
ctl wait 4
assert_prop "$(full_state 68 80 15)" open true
echo "the trapdoor opens on interact"
place_glass 67 80 14 glassential:glass_slab
ctl wait 4
assert_prop "$(full_state 67 80 14)" type bottom
echo "the placed slab is a bottom slab"

say "craft every carried shape recipe in the table (output and consumption)"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 6 80 12 minecraft:crafting_table >/dev/null
ctl wait 5
python3 "$PORT/tools/craft_shapes.py" "$SOCK" "$CTL" 6 80 12 "$PORT/data/glassential/recipe" || fail "the shape recipe check failed"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 3
echo "shapes: 38 states bind, placed pane connects, door/trapdoor open, slab bottoms, every recipe crafts"

# ------------------------------------------------------------- item tooltips
# Upstream appends a hover line per block class. The lava lamp's line is
# "Natural lantern, burns like magma"; the glowstone lamp's is "Emits light";
# stone glass (SimpleGlassBlock) has none, so its hover is the control. Each
# item is given alone (hotbar slot 0), hovered in the survival inventory and
# screenshotted in this same run; the parsed assertion counts the dark
# tooltip-box pixels in the band only a two-line box reaches, and the frames
# are read-opened against it after the run (mirror protocol).
say "item tooltips: the lava lamp shows its burn line, the glowstone its light line, stone glass neither"
SHOT_DIR=${SHOT_DIR:-$SCRATCH}
mkdir -p "$SHOT_DIR"
tooltip_dark() { # tooltip_dark PNG GOX GOY GW GH -> dark pixels in the tooltip band
    python3 - "$1" "$2" "$3" "$4" "$5" <<'PY'
import sys
from PIL import Image
path, gox, goy, gw, gh = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
im = Image.open(path).convert("RGB")
w, h = im.size
scale = w / gw if gw else 1.0
# The band only a two-line tooltip box reaches: below the name line. The
# box anchors at the hovered slot and grows downward (read-opened frames,
# runs 49697638542 name-only vs 49699298558 with the burn line visible under
# "Lava Lamp"): a one-line box ends around goy+145 GUI, the extra line
# carries the box to about goy+160, into this band.
x0, x1 = int((gox + 24) * scale), int((gox + 240) * scale)
y0, y1 = int((goy + 150) * scale), int((goy + 168) * scale)
px = im.load()
dark = 0
for yy in range(max(y0, 0), min(y1, h)):
    for xx in range(max(x0, 0), min(x1, w)):
        r, g, b = px[xx, yy]
        if r < 90 and g < 90 and b < 90:
            dark += 1
print(dark)
PY
}
tooltip_shot() { # item png  (sets DARK)
    ctl command "gamemode survival @s" >/dev/null
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "cannot give $1 for its tooltip"
    ctl wait 3 >/dev/null
    ctl open-inventory >/dev/null || fail "open-inventory failed for $1"
    ctl wait 10 >/dev/null
    local ui gw gh gox goy
    ui=$(ctl ui)
    gw=$(jq -r '.gui_size[0] | floor' <<<"$ui")
    gh=$(jq -r '.gui_size[1] | floor' <<<"$ui")
    [ -n "$gw" ] && [ "$gw" != "null" ] || fail "no GUI size to place the hover: $ui"
    gox=$(( (gw - 176) / 2 ))
    goy=$(( (gh - 166) / 2 ))
    ctl scroll-at $((gox + 17)) $((goy + 151)) 0 >/dev/null || fail "hover over $1 failed"
    ctl wait 20 >/dev/null
    ctl screenshot "$SHOT_DIR/$2" >/dev/null || fail "tooltip screenshot $2 failed"
    DARK=$(tooltip_dark "$SHOT_DIR/$2" "$gox" "$goy" "$gw" "$gh")
    echo "tooltip $1 frame $2: dark-band pixels=$DARK"
    ctl close >/dev/null 2>&1 || true
    ctl wait 4 >/dev/null
}
tooltip_shot glassential:glass_lava_lamp tooltip-lava.png
LAVA_DARK=$DARK
tooltip_shot glassential:glass_glowstone_lamp tooltip-glowstone.png
GLOW_DARK=$DARK
tooltip_shot glassential:stone_glass tooltip-stone.png
STONE_DARK=$DARK
# The band holds static panel pixels in every frame (identical counts on the
# red run, read-opened), so the assertion is the differential: a two-line
# tooltip box extends up into the band and darkens it past the control's
# name-only box. SELFTEST inverts it onto the stone glass.
if [ "$SELFTEST" = 1 ]; then
    [ "$STONE_DARK" -gt "$LAVA_DARK" ] || fail "SELFTEST tooltip: stone glass band did not exceed the lava lamp's (stone=$STONE_DARK lava=$LAVA_DARK); the inverted assertion did not observe its false premise"
    fail "SELFTEST tooltip: stone glass shows the lava tooltip band past the lava lamp (stone=$STONE_DARK lava=$LAVA_DARK) as asserted"
fi
[ "$LAVA_DARK" -gt "$STONE_DARK" ] || fail "lava lamp hover band ($LAVA_DARK) did not exceed the stone glass control ($STONE_DARK); the burn line is missing"
[ "$GLOW_DARK" -gt "$STONE_DARK" ] || fail "glowstone lamp hover band ($GLOW_DARK) did not exceed the stone glass control ($STONE_DARK); the light line is missing"
ctl command "gamemode creative @s" >/dev/null
echo "tooltips: lava and glowstone lamps show their lines; stone glass (control) shows none"

if [ "$COUNTERFACTUAL" = 1 ]; then
    # ------------------------------------------------------- differential
    if [ -n "$CONTROL_GAME" ]; then
        say "counterfactual: restart on the control game (no Glassential package)"
        ctl quit >/dev/null 2>&1 || true
        sleep 2
        start_in "$CONTROL_WORLD" "$CONTROL_GAME"
    fi
    say "counterfactual: mine vanilla glass and tinted glass"
    ctl command "gamemode survival @s" >/dev/null
    ctl command "clear @s" >/dev/null
    ctl give minecraft:diamond_pickaxe 1 >/dev/null
    ctl wait 2
    ctl select minecraft:diamond_pickaxe >/dev/null
    ctl wait 2
    ctl setblock 0 80 -6 minecraft:glass >/dev/null
    ctl setblock 1 80 -6 minecraft:tinted_glass >/dev/null
    ctl command "tp @s 0.5 80 -4.5" >/dev/null
    ctl wait 10
    ctl look-at-block 0 80 -6 >/dev/null || true
    broken=$(ctl break 0 80 -6) || { echo "break reply: $broken"; fail "cannot break vanilla glass"; }
    echo "$broken" | jq -c '{scenario:"vanilla glass without silk",block,block_before,drops}'
    [ "$(echo "$broken" | jq -r '.block')" = "minecraft:air" ] || fail "vanilla glass did not break"
    vanilla_glass=$(echo "$broken" | jq -r '.drops["minecraft:glass"] // 0')
    glassential=$(echo "$broken" | jq -r '[((.drops // {}) | keys[] | select(startswith("glassential:")))] | length')
    [ "$vanilla_glass" -eq 0 ] || fail "vanilla glass dropped $vanilla_glass without silk touch"
    [ "$glassential" -eq 0 ] || fail "vanilla glass dropped $glassential Glassential items"
    echo "vanilla glass without silk touch dropped nothing (vanilla loot)"

    ctl look-at-block 1 80 -6 >/dev/null || true
    broken=$(ctl break 1 80 -6) || { echo "break reply: $broken"; fail "cannot break vanilla tinted glass"; }
    echo "$broken" | jq -c '{scenario:"vanilla tinted glass without silk",block,block_before,drops}'
    [ "$(echo "$broken" | jq -r '.block')" = "minecraft:air" ] || fail "vanilla tinted glass did not break"
    tinted=$(echo "$broken" | jq -r '.drops["minecraft:tinted_glass"] // 0')
    glassential=$(echo "$broken" | jq -r '[((.drops // {}) | keys[] | select(startswith("glassential:")))] | length')
    if [ "$NEGATIVE" = 1 ]; then
        [ "$glassential" -ge 1 ] || fail "NEGATIVE run did not observe the false assertion (Glassential drops=$glassential)"
        fail "NEGATIVE run: expected to fail, but vanilla tinted glass reported a Glassential drop"
    fi
    [ "$tinted" -ge 1 ] || fail "vanilla tinted glass dropped $tinted of itself without silk touch"
    [ "$glassential" -eq 0 ] || fail "vanilla tinted glass dropped $glassential Glassential items"
    echo "vanilla tinted glass without silk touch dropped itself, never a Glassential block"

    say "silk touch makes vanilla glass drop itself"
    ctl command "enchant @s minecraft:silk_touch" >/dev/null
    ctl wait 3
    ctl setblock 0 80 -6 minecraft:glass >/dev/null
    ctl wait 5
    ctl look-at-block 0 80 -6 >/dev/null || true
    broken=$(ctl break 0 80 -6) || { echo "break reply: $broken"; fail "cannot break vanilla glass with silk"; }
    echo "$broken" | jq -c '{scenario:"vanilla glass with silk",block,block_before,drops}'
    vanilla_glass=$(echo "$broken" | jq -r '.drops["minecraft:glass"] // 0')
    [ "$vanilla_glass" -ge 1 ] || fail "vanilla glass with silk touch dropped $vanilla_glass of itself"
    echo "COUNTERFACTUAL PASS: vanilla glass needs silk touch, vanilla tinted glass drops itself, and neither drops a Glassential item"

    say "wrong-name controls still fail"
    if ctl give glassential:not_a_glass 1 >/dev/null 2>&1; then
        fail "give glassential:not_a_glass succeeded"
    fi
    ctl setblock 6 80 5 glassential:bogus_glass >/dev/null 2>&1 || true
    [ "$(block_state 6 80 5)" = "minecraft:air" ] || fail "glassential:bogus_glass became a block"
    echo "unknown glass ids are refused"
    echo "PASS: counterfactual differential"
    exit 0
fi

# -------------------------------------------------------------- lava lamps
# Upstream CustomGlassBlock.stepOn: hotFloor 1.0 to a living entity unless it
# steps carefully; tick(): water above becomes a downward bubble column after
# the 20-tick scheduled tick its neighbour update schedules for an UP change
# to water. Only the two lava lamps carry that class; the glowstone lamps are
# TooltipGlassBlock upstream and the stone glass is plain content, so both are
# the differentials. The player stands on each block in survival (creative
# takes no damage) and health is read through `ctl state`.
say "lava lamps burn a living entity standing on them; glowstone lamp and stone glass do not"
hp() { ctl state | jq -r '.player.health // "null"'; }
ctl command "gamemode survival @s" >/dev/null
ctl command "gamerule natural_health_regeneration false" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 40 80 10 glassential:glass_lava_lamp >/dev/null || fail "setblock glass_lava_lamp (burn probe) failed"
ctl setblock 52 80 10 glassential:glass_lava_lamp_tinted >/dev/null || fail "setblock glass_lava_lamp_tinted failed"
ctl setblock 44 80 10 glassential:glass_glowstone_lamp >/dev/null || fail "setblock glass_glowstone_lamp (control) failed"
ctl setblock 48 80 10 glassential:stone_glass >/dev/null || fail "setblock stone_glass (control) failed"
ctl wait 5
burn_probe() { # x id  (sets HB HA; every ctl line is silenced so only the
    #            health numbers reach the comparisons. HB is read after a
    #            short settle on the probe cell, so a burn tick from the
    #            previous lamp (between the read and the teleport) cannot
    #            leak into this probe's window.)
    ctl tp "$1.5" 81 10.5 >/dev/null || fail "tp onto $2 failed"
    ctl wait 5 >/dev/null
    HB=$(hp)
    [ "$HB" != "null" ] || fail "no player health reading before standing on $2"
    ctl wait 100 >/dev/null
    HA=$(hp)
    echo "standing on $2 at x=$1: health $HB -> $HA"
}
burn_probe 40 glassential:glass_lava_lamp
awk -v a="$HA" -v b="$HB" 'BEGIN{exit !(a+0<b+0)}' || fail "glass_lava_lamp did not hurt a standing player (health $HB -> $HA)"
burn_probe 52 glassential:glass_lava_lamp_tinted
awk -v a="$HA" -v b="$HB" 'BEGIN{exit !(a+0<b+0)}' || fail "glass_lava_lamp_tinted did not hurt a standing player (health $HB -> $HA)"
for pair in "44 glassential:glass_glowstone_lamp" "48 glassential:stone_glass"; do
    read -r x id <<< "$pair"
    burn_probe "$x" "$id"
    awk -v a="$HA" -v b="$HB" 'BEGIN{exit !(a+0==b+0)}' || fail "$id hurt a standing player (health $HB -> $HA); only the lava lamps burn"
done
echo "lava lamps burn (1.0 hotFloor per hurt); glowstone lamp and stone glass leave health untouched"

say "water above a lava lamp becomes a downward bubble column after its scheduled tick"
ctl setblock 56 80 10 glassential:glass_lava_lamp >/dev/null || fail "setblock lava lamp (bubble probe) failed"
ctl setblock 56 81 10 minecraft:water >/dev/null || fail "setblock water above lava lamp failed"
ctl wait 60
bubble=$(full_state 56 81 10)
echo "above the lava lamp: $bubble"
[ "$(block_state 56 81 10)" = "minecraft:bubble_column" ] || fail "water above glass_lava_lamp did not become a bubble column ($bubble)"
assert_prop "$bubble" drag true
ctl setblock 60 80 10 glassential:glass_glowstone_lamp >/dev/null || fail "setblock glowstone lamp (bubble control) failed"
ctl setblock 60 81 10 minecraft:water >/dev/null || fail "setblock water above glowstone lamp failed"
ctl wait 60
echo "above the glowstone lamp: $(full_state 60 81 10)"
[ "$(block_state 60 81 10)" = "minecraft:water" ] || fail "glowstone lamp grew a bubble column; only lava lamps do"
echo "the lava lamp's bubble column drags down; the glowstone lamp (control) schedules nothing"

# ------------------------------------------------------------------- drops
say "mine without silk touch: our glasses drop nothing, vanilla tinted glass does"
ctl command "gamemode survival @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl give minecraft:diamond_pickaxe 1 >/dev/null
ctl wait 2
ctl select minecraft:diamond_pickaxe >/dev/null
ctl wait 2
ctl setblock 0 80 -6 glassential:glass_light >/dev/null
ctl setblock 1 80 -6 minecraft:glass >/dev/null
ctl setblock 2 80 -6 glassential:glass_light_tinted >/dev/null
ctl setblock 3 80 -6 minecraft:tinted_glass >/dev/null
ctl setblock 4 80 -6 glassential:glass_ethereal >/dev/null
ctl setblock 5 80 -6 glassential:obsidian_glass >/dev/null
ctl command "tp @s 2.5 80 -4.5" >/dev/null
ctl wait 10
for pair in "0:glassential:glass_light:0" "1:minecraft:glass:0" "2:glassential:glass_light_tinted:0" "3:minecraft:tinted_glass:1" "4:glassential:glass_ethereal:0" "5:glassential:obsidian_glass:0"; do
    x=${pair%%:*}; rest=${pair#*:}; item=${rest%:*}; want=${rest##*:}
    ctl look-at-block "$x" 80 -6 >/dev/null || true
    broken=$(ctl break "$x" 80 -6) || { echo "break reply: $broken"; fail "cannot break $item"; }
    echo "$broken" | jq -c --arg item "$item" '{scenario:("no silk: " + $item),block,block_before,drops}'
    [ "$(echo "$broken" | jq -r '.block')" = "minecraft:air" ] || fail "$item did not break"
    got=$(echo "$broken" | jq -r --arg i "$item" '.drops[$i] // 0')
    [ "$got" -eq "$want" ] || fail "$item without silk dropped $got, expected $want"
done
echo "without silk: our four glasses and the vanilla glass control drop 0; vanilla tinted glass drops 1 (differential)"

say "with silk touch every glass drops itself"
ctl command "enchant @s minecraft:silk_touch" >/dev/null
ctl wait 3
for pair in "0:glassential:glass_light" "1:minecraft:glass" "2:glassential:glass_light_tinted" "3:minecraft:tinted_glass" "4:glassential:glass_ethereal" "5:glassential:obsidian_glass"; do
    x=${pair%%:*}; item=${pair#*:}
    ctl setblock "$x" 80 -6 "$item" >/dev/null
done
ctl wait 5
for pair in "0:glassential:glass_light" "1:minecraft:glass" "2:glassential:glass_light_tinted" "3:minecraft:tinted_glass" "4:glassential:glass_ethereal" "5:glassential:obsidian_glass"; do
    x=${pair%%:*}; item=${pair#*:}
    ctl look-at-block "$x" 80 -6 >/dev/null || true
    broken=$(ctl break "$x" 80 -6) || { echo "break reply: $broken"; fail "cannot break $item with silk"; }
    echo "$broken" | jq -c --arg item "$item" '{scenario:("silk: " + $item),block,block_before,drops}'
    got=$(echo "$broken" | jq -r --arg i "$item" '.drops[$i] // 0')
    [ "$got" -ge 1 ] || fail "$item with silk dropped $got of itself"
done
echo "with silk: all six drop themselves"

# ------------------------------------------------------------------- recipe
say "craft the luminous, tinted-luminous, ethereal and reverse recipes"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl setblock 6 80 4 minecraft:crafting_table >/dev/null
ctl wait 5
python3 "$PORT/tools/craft_check.py" "$SOCK" "$CTL" 6 80 4 || fail "the Glassential recipe check failed"
say "craft every carried full-cube recipe in the table (jar oracle, output and consumption)"
python3 "$PORT/tools/craft_recipes.py" "$SOCK" "$CTL" 6 80 4 "$PORT/data/glassential/recipe" "$SELFTEST" "$SHOT_DIR" || fail "the cube recipe parity check failed"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 3

# --------------------------------------------------------------- item side
say "all 24 block items are give-able"
for id in "${GLASSES[@]}"; do
    ctl give "glassential:${id}" 1 >/dev/null || fail "give glassential:${id} failed"
done
ctl give glassential:glass_painter 1 >/dev/null || fail "give glassential:glass_painter failed"
ctl wait 10
for id in "${GLASSES[@]}"; do
    [ "$(count_item "glassential:${id}")" -ge 1 ] || fail "glassential:${id} is missing"
done
[ "$(count_item glassential:glass_painter)" -ge 1 ] || fail "glassential:glass_painter is missing"
echo "24/24 block items are give-able, and the brush too"

# The pin builds the content root per mod set (`mod-content/<stamp>/`,
# `mod_content::resource_root`), so the merged tab table is one level below
# `mod-content`; an older in-place root (`mod-content/creative-inventory.json`)
# still matches at depth 1. The game writes the tables during startup, before
# `wait-ready`, but wait for it in bounded steps anyway rather than racing a
# slow build. `-print -quit` avoids `find | head` (a SIGPIPE would trip
# `pipefail`).
creative_file() {
    find "$SCRATCH/game/.horizon-cache/mod-content" -maxdepth 2 \
        -name creative-inventory.json -print -quit 2>/dev/null || true
}
CREATIVE=""
for _ in $(seq 1 30); do
    CREATIVE=$(creative_file)
    if [ -n "$CREATIVE" ]; then
        break
    fi
    sleep 1
done
if [ -n "$CREATIVE" ] && [ -f "$CREATIVE" ]; then
    listed=$(jq '[.tabs[] | select(.type == "CATEGORY") | select(.id | startswith("glassential:glassential_tab")) | .items[]] | length' "$CREATIVE")
    [ "$listed" = 123 ] || fail "the two Glassential tabs list $listed items, expected 123 (24 cubes + 96 shapes + 2 one-way + the brush)"
    for id in "${GLASSES[@]}"; do
        grep -q "glassential:${id}" "$CREATIVE" || fail "the creative tabs miss glassential:${id}"
    done
    for id in glass_light_pane colorable_glass_slab glass_slab light_door obsidian_trapdoor tinted_glass_door; do
        grep -q "glassential:${id}" "$CREATIVE" || fail "the creative tabs miss shape glassential:${id}"
    done
    jq -e '.tabs[] | select(.title == "Glassential Renewed - Functional")' "$CREATIVE" >/dev/null || fail "the functional tab title is missing"
    jq -e '.tabs[] | select(.title == "Glassential Renewed - Blocks")' "$CREATIVE" >/dev/null || fail "the blocks tab title is missing"
    echo "the two creative tabs list 123 entries (24 cubes + 96 shapes + 2 one-way + the brush) with their titles"
else
    roots=$(find "$SCRATCH/game/.horizon-cache/mod-content" -maxdepth 1 -mindepth 1 2>/dev/null | tr '\n' ' ')
    fail "no creative-inventory.json under $SCRATCH/game/.horizon-cache/mod-content (entries: ${roots:-none})"
fi

say "the block items place"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl tp 10.5 80 5.5 >/dev/null
for pair in "8 80 6 glassential:glass_ethereal" "9 80 6 glassential:glass_glowstone_lamp" "10 80 6 glassential:clear_fluid_glass"; do
    read -r x y z item <<< "$pair"
    ctl give "$item" 1 >/dev/null || fail "cannot give $item"
    ctl wait 2
    ctl select "$item" >/dev/null || fail "cannot select $item"
    ctl wait 2
    reply=$(ctl place "$x" "$y" "$z" --item "$item" 2>&1) || { echo "place reply: $reply"; fail "cannot place $item"; }
    ctl wait 3
    got=$(block_state "$x" "$y" "$z")
    [ "$got" = "$item" ] || fail "placed $item reads '$got'"
done
echo "3/3 block items placed"

say "wrong-name controls fail"
if ctl give glassential:not_a_glass 1 >/dev/null 2>&1; then
    fail "give glassential:not_a_glass succeeded"
fi
# The one-way pair used to be deferred; it is declared now, so its items exist.
ctl give glassential:one_way_glass 1 >/dev/null || fail "give glassential:one_way_glass failed"
ctl give glassential:tinted_one_way_glass 1 >/dev/null || fail "give glassential:tinted_one_way_glass failed"
echo "the one-way pair is give-able (it is no longer deferred)"
ctl setblock 6 80 5 glassential:bogus_glass >/dev/null 2>&1 || true
[ "$(block_state 6 80 5)" = "minecraft:air" ] || fail "glassential:bogus_glass became a block"
ctl setblock 7 80 5 "glassential:glass_light[powered=true]" >/dev/null 2>&1 || true
[ "$(block_state 7 80 5)" = "minecraft:air" ] || fail "glass_light accepted a state it does not declare"
echo "unknown ids and undeclared states are refused"

echo "PASS: 153 states bind, 6/6 luminous glasses emit 15, dark ethereal blocks light, the brush paints colour-able glass and its block entity stores the colour while the cube draws it, a brush carrying a light setting makes the painted block emit 15 while the unpainted control stays dark, a Light:dark brush stores dark, emits 0 and keeps the painted face's colour, a Pass:all painted block lets a player fall through while a Pass:none control is solid, redstone glass powers a lamp while ethereal glass does not, smart glass frosts its signal-touched panel and clears it, a 1024-cell panel frosts end to end while a 1025-cell one is left alone, one-way glass places opposite the look, draws its mimic on all six opaque faces while the far side stays see-through (the tinted variant darker than the plain one) and its click rules hold, clear-fluid glass derives its six face connections from its own kind, every glass needs silk touch while vanilla tinted glass does not, the five basic recipes and all 28 full-cube recipes craft, the brush's eyedropper copies a painted block's whole settings and falls back to a non-colour-able block's map colour while a MapColor.NONE block copies nothing, the brush and 24 block items give and the two tabs list 123, the block items place, and unknown ids are refused"
