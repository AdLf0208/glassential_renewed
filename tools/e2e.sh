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
#      removing the signal clears the panel;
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
#      click on the blue swatch and the light toggle then Apply stores
#      `Color=255, Light="light"` in the brush's custom data (read with
#      `data get entity @s SelectedItem`), the brush paints a colour-able cube
#      whose block entity agrees and whose frame reads blue-dominant, and a
#      brush opened and Applied without clicks keeps its own settings;
#      SELFTEST=painter-gui asserts the unclicked brush changed and must fail
#      (src/painter.rs, support::PainterUi);
#   2h6. the brush's eyedropper: a sneak click on a painted colour-able block
#      copies its whole settings set into an unconfigured brush (read with
#      `data get entity @s SelectedItem`) while keeping the brush's area flag,
#      a sneak click on stone copies nothing and opens no screen;
#      SELFTEST=eyedropper asserts the brush stayed unconfigured and must fail
#      (src/painter.rs eyedropped, support::eyedrop);
#   2h7. the painter's redstone mirror: a brush carrying `Redstone:7` paints a
#      colour-able block and a comparator beside it reads `OutputSignal=7`
#      while an unpainted control's comparator reads 0; repainting the same
#      block with `Redstone:3` updates the comparator (the paint asks the level
#      for an output-signal neighbour update); SELFTEST=redstone-mirror asserts
#      the control mirrors the painted strength and must fail (src/analog.rs,
#      support::Colorable over support::ColorableRefs);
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
#   2d. the two lava lamps burn a living entity standing on them (hotFloor
#      1.0) while the glowstone lamp and stone glass (controls) do not, and
#      water above a lava lamp becomes a downward bubble column after the
#      scheduled tick while the glowstone lamp's water stays water;
#   3. every glass drops itself only with silk touch: without it
#      glass_light/glass_light_tinted/glass_ethereal/obsidian_glass drop
#      nothing, while vanilla tinted glass drops itself (the differential);
#      with silk touch all of them drop themselves;
#   4. the luminous, tinted-luminous, ethereal and reverse recipes craft, and
#      the stick controls leave the result empty;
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

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
# The control binary is the shared one at the campaign pin (same protocol as a launcher build).
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-7ec3f5b/horizon-ctl}
# No default: only a launcher-built game carries this package's code.
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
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
probe_rgb() { # probe_rgb PNG DX DY -> "r g b" averaged over 21x21 at the centre + (DX, DY)
    # Never the exact centre: the crosshair is drawn there and would dominate it.
    python3 - "$1" "$2" "$3" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
cx, cy = w // 2 + int(sys.argv[2]), h // 2 + int(sys.argv[3])
px = im.load()
rs = gs = bs = n = 0
for yy in range(cy - 10, cy + 11):
    for xx in range(cx - 10, cx + 11):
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
# pass-through collision, the painter's GUI and the eyedropper stay gaps.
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
awk -v r="$shape_r" -v g="$shape_g" -v b="$shape_b" 'BEGIN{exit !(r - g > 25 && r - b > 25)}' \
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
# The layout is src/painter.rs's: swatch 11 (blue) centre, the light button, Apply.
ctl screenshot "$SHOT_DIR/painter-gui-open.png" >/dev/null || fail "the painter GUI screenshot failed"
ctl click-at 88 56 >/dev/null || fail "the blue swatch click failed"
ctl wait 2 >/dev/null
ctl click-at 73 82 >/dev/null || fail "the light toggle click failed"
ctl wait 2 >/dev/null
ctl screenshot "$SHOT_DIR/painter-gui-picked.png" >/dev/null || fail "the picked painter GUI screenshot failed"
ctl click-at 57 154 >/dev/null || fail "the Apply click failed"
ctl wait 6 >/dev/null
[ "$(ctl screen | jq -r '.screen')" = "playing" ] || fail "the painter screen did not close after Apply"
gui_color=$(item_field Color)
gui_light=$(item_field Light)
echo "after the GUI: Color=$gui_color Light=$gui_light"
# PALETTE[11] is the dye blue 0x3C44AA = 3949738.
[ "$gui_color" = "3949738" ] || fail "the GUI stored Color=$gui_color, expected 3949738 (the blue swatch)"
[ "$gui_light" = "light" ] || fail "the GUI stored Light=$gui_light, expected light"
# The GUI-configured brush paints: the block entity agrees with the brush.
ctl setblock 76 80 6 glassential:colorable_stained_glass >/dev/null || fail "setblock the GUI-painted glass failed"
paint_at 76 80 6
gui_block_color=$(block_data 76 80 6 Color)
gui_block_light=$(block_data 76 80 6 Light | tr -d '"')
echo "the GUI brush painted: block Color=$gui_block_color Light=$gui_block_light"
[ "$gui_block_color" = "3949738" ] || fail "the painted block stored Color=$gui_block_color, expected 3949738"
[ "$gui_block_light" = "light" ] || fail "the painted block stored Light=$gui_block_light, expected light"
paint_shot 76 80 6 painter-gui-tint.png
read -r gui_r gui_g gui_b <<< "$(probe_rgb "$SHOT_DIR/painter-gui-tint.png" 0 -60)"
echo "GUI-painted patch RGB: $gui_r $gui_g $gui_b"
awk -v r="$gui_r" -v g="$gui_g" -v b="$gui_b" 'BEGIN{exit !(b - r > 25 && b - g > 25)}' \
    || fail "the GUI-painted cube did not read blue-dominant (RGB $gui_r $gui_g $gui_b)"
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
echo "the GUI stores the clicked settings on the brush, and an unclicked one keeps its own"
ctl wait 2

# ------------------------------------------------------ the brush's eyedropper
# Upstream's shift+right-click copies a block into the brush
# (`GlassPainterItem.useOn`'s shift branch): from colour-able glass its whole
# `GlassSettings`, from any other block only a tint/map colour. The port keeps
# the colour-able half: the brush's `use_on` Part reads the block entity and
# writes the held brush through `ItemPlace::PlayerHand::edit`
# (`support::eyedrop`); the tint/map-colour fallback is a recorded gap.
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
# The control: a sneak click on a block that is no colour-able glass copies nothing and
# never opens the painter screen (upstream's `use` passes while sneaking).
ctl setblock 76 80 10 minecraft:stone >/dev/null || fail "setblock the eyedropper control failed"
sneak_at 76 80 10
control_color=$(item_field Color)
echo "after the control sneak click: Color=$control_color"
[ "$control_color" = "255" ] || fail "the control sneak click changed the brush's Color to $control_color"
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
echo "the eyedropper copied the block's settings into the brush and kept its area flag; the stone control copied nothing"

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
# cube (src/support.rs OneWay). Scene: the probe at 66 81 16, level with the
# eye, its east face disguised as red wool, a diamond block three east of it;
# the east shot must read the mimic, the west shot must read the diamond
# through the glass.
say "one-way glass binds opaque_face, disguises a face, and renders per side"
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
ctl setblock 66 81 16 "glassential:one_way_glass[opaque_face=north]" >/dev/null || fail "setblock one-way probe failed"
ctl setblock 69 81 16 minecraft:diamond_block >/dev/null || fail "setblock diamond block beyond one-way failed"
ctl wait 4
echo "probe before disguise: $(full_state 66 81 16)"
ctl tp 68.5 80 16.5 >/dev/null
ctl wait 3
ctl give minecraft:red_wool 1 >/dev/null || fail "cannot give red wool for disguise"
ctl wait 2
ctl select minecraft:red_wool >/dev/null || fail "cannot select red wool"
ctl wait 2
ctl look-at 66.5 81.5 16.5 >/dev/null || true
ctl wait 2
reply=$(ctl interact 66 81 16 2>&1) || { echo "one-way interact reply: $reply"; fail "cannot disguise the one-way face"; }
ctl wait 4
probe_state=$(full_state 66 81 16)
echo "probe after disguise interact: $probe_state"
assert_prop "$probe_state" opaque_face east
# The saved mimic, read server-side through /data (the render half is the shots).
ctl command "data get block 66 81 16 Mimic" >/dev/null
ctl wait 2
stored=$(ctl messages 10 | jq -r '.chat[]')
echo "stored mimic: $stored"
echo "$stored" | grep -q "red_wool" || fail "the block entity did not store the red wool mimic ($stored)"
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
read -r er eg eb <<< "$(probe_rgb "$SHOT_DIR/oneway-east.png" 0 80)"
echo "one-way east (mimic side) centre RGB: $er $eg $eb"
if [ "$SELFTEST" = 1 ]; then
    [ "$eg" -gt "$er" ] || fail "SELFTEST one-way: east centre was not cyan-dominant (RGB $er $eg $eb); the inverted assertion did not observe its false premise"
    fail "SELFTEST one-way: east centre read cyan-dominant (RGB $er $eg $eb) as asserted"
fi
# Red wool: red-dominant whatever the light does (the BE draws at the block's own light).
# The hue is the identity of the mimic face; the absolute brightness varies with exposure
# (measured 34 9 7 at 0.2.8 and 17 4 4 at 0.2.9 on the same face).
[ "$er" -gt 10 ] && [ "$er" -ge $((2 * eg)) ] && [ "$er" -ge $((2 * eb)) ] || fail "east centre ($er $eg $eb) is not the red wool mimic face"
teleport_look 64.5 80 16.5 69.5 81.5 16.5
ctl screenshot "$SHOT_DIR/oneway-west.png" >/dev/null || fail "one-way west screenshot failed"
# Sample beside the crosshair, not 80 px below it: the diamond block spans the
# crosshair, and a vertical offset at this camera height falls short of it.
read -r wr wg wb <<< "$(probe_rgb "$SHOT_DIR/oneway-west.png" 30 0)"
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

echo "PASS: 153 states bind, 6/6 luminous glasses emit 15, dark ethereal blocks light, the brush paints colour-able glass and its block entity stores the colour while the cube draws it, a brush carrying a light setting makes the painted block emit 15 while the unpainted control stays dark, redstone glass powers a lamp while ethereal glass does not, smart glass frosts its signal-touched panel and clears it, clear-fluid glass derives its six face connections from its own kind, every glass needs silk touch while vanilla tinted glass does not, the five recipes craft, the brush and 24 block items give and the two tabs list 123, the block items place, and unknown ids are refused"
