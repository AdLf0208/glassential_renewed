#!/usr/bin/env python3
"""Generate `src/shape_models.rs` from the ten colour-able shapes' blockstates.

The ten colour-able non-cube shapes keep their colour in the shared
`colorable_glass` block entity, but the pin's block tint source cannot read a
block entity, so their models are drawn by the block entity renderer instead
(`BlockEntitySubmitEvent`): each state's own model parts, with the stored
colour as the tint. This script turns the carried blockstate JSONs into the
static Rust table the renderer walks:

- `FORMS`: every distinct (model file, x turn, y turn, uvlock) the blockstates
  name. Plain (no turns, no uvlock) forms are registered as standalone model
  ids; the rest as `StandaloneModelForm::Rotated` forms, so the blockstate
  baker's own rotation and UV locking apply.
- `SHAPES`: per block, the parts to draw: a form index and the `when`
  conditions (a multipart entry's, or a variant key's whole property list).
- `EXPECTED`: every state the blockstate distinguishes, with the model list a
  literal reading of the JSON selects for it. The unit test compares the Rust
  matcher against it, so a hand edit of the table or a matcher regression
  fails without the JSON being re-read at test time.

Run from the port root:

    python3 tools/gen_shape_models.py

It is deterministic: the same carried JSONs produce the same file.
"""

from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

# The ten non-cube colour-able shapes; the two full cubes draw with `draw.cube`.
SHAPES = [
    "colorable_glass_pane",
    "colorable_stained_glass_pane",
    "colorable_glass_slab",
    "colorable_stained_glass_slab",
    "colorable_glass_stairs",
    "colorable_stained_glass_stairs",
    "colorable_glass_door",
    "colorable_stained_glass_door",
    "colorable_glass_trapdoor",
    "colorable_stained_glass_trapdoor",
]


def quarter_turn(degrees) -> int:
    assert degrees in (0, 90, 180, 270), f"a blockstate turn is a quarter turn, got {degrees}"
    return degrees // 90


def apply_of(entry: dict) -> dict:
    apply = entry["apply"]
    # A list applies several models with the same conditions; the carried
    # blockstates name one model per entry, so a list is refused rather than
    # silently flattened.
    assert isinstance(apply, dict), f"a multipart apply list is not handled: {entry}"
    return apply


def when_of(entry: dict) -> dict[str, str]:
    when = entry.get("when", {})
    for value in when.values():
        assert isinstance(value, str), f"an OR/AND condition is not handled: {entry}"
    return when


def form_of(model: str, apply: dict) -> tuple[str, tuple[int, int, int], bool]:
    return (
        model,
        (quarter_turn(apply.get("x", 0)), quarter_turn(apply.get("y", 0)), 0),
        bool(apply.get("uvlock", False)),
    )


def form_id(model: str, turns: tuple[int, int, int], uvlock: bool) -> str:
    if turns == (0, 0, 0) and not uvlock:
        return model
    path = model.split(":", 1)[1]
    suffix = f"_x{turns[0] * 90}_y{turns[1] * 90}" + ("_uv" if uvlock else "")
    return f"glassential:shape/{path}{suffix}"


def selected(blockstate: dict, props: dict[str, str]) -> list[str]:
    """The models a literal blockstate reader draws for `props`, in file order,
    each as `model@x,y,z` with `+uv` when the rotation locks UVs."""
    out: list[str] = []

    def draw(apply: dict) -> None:
        turns = (quarter_turn(apply.get("x", 0)), quarter_turn(apply.get("y", 0)), 0)
        suffix = "+uv" if apply.get("uvlock", False) else ""
        out.append(f"{apply['model']}@{turns[0]},{turns[1]},{turns[2]}{suffix}")

    if "variants" in blockstate:
        for key, entry in blockstate["variants"].items():
            wanted = dict(pair.split("=") for pair in key.split(","))
            if all(props.get(k) == v for k, v in wanted.items()):
                for e in entry if isinstance(entry, list) else [entry]:
                    draw(e)
    else:
        for entry in blockstate["multipart"]:
            if all(props.get(k) == v for k, v in when_of(entry).items()):
                draw(apply_of(entry))
    return out


def property_values(blockstate: dict) -> dict[str, list[str]]:
    """Every property the blockstate names, with the values it distinguishes."""
    values: dict[str, list[str]] = {}

    def add(props: dict[str, str]) -> None:
        for key, value in props.items():
            values.setdefault(key, [])
            if value not in values[key]:
                values[key].append(value)

    if "variants" in blockstate:
        for key in blockstate["variants"]:
            add(dict(pair.split("=") for pair in key.split(",")))
    else:
        for entry in blockstate["multipart"]:
            add(when_of(entry))
    return {k: sorted(v) for k, v in values.items()}


def rust_str(text: str) -> str:
    return json.dumps(text)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    out = args.out
    blockstates = out / "assets/glassential/blockstates"

    forms: dict[tuple[str, tuple[int, int, int], bool], int] = {}
    shapes: list[tuple[str, list[tuple[int, list[tuple[str, str]]]]]] = []
    expected: list[tuple[str, str]] = []
    for shape in SHAPES:
        block = f"glassential:{shape}"
        payload = json.loads((blockstates / f"{shape}.json").read_text())
        parts: list[tuple[int, list[tuple[str, str]]]] = []
        if "variants" in payload:
            for key, entry in payload["variants"].items():
                props = [tuple(pair.split("=")) for pair in key.split(",")]
                entries = entry if isinstance(entry, list) else [entry]
                for e in entries:
                    form = form_of(e["model"], e)
                    index = forms.setdefault(form, len(forms))
                    parts.append((index, props))
        else:
            for entry in payload["multipart"]:
                apply = apply_of(entry)
                form = form_of(apply["model"], apply)
                index = forms.setdefault(form, len(forms))
                parts.append((index, sorted(when_of(entry).items())))
        shapes.append((block, parts))
        values = property_values(payload)
        # Every colour-able shape declares a `lit` boolean (the state mirror
        # of the stored light mode). The blockstate names no lit condition on
        # purpose: a variant condition is a partial match, so the same parts
        # already apply at both values, while a duplicated lit=true variant
        # would make the block entity renderer draw every part twice (it
        # draws each matching part, unlike the game's replacing variant
        # selection). Enumerating lit proves both values select the same
        # models.
        values.setdefault("lit", ["false", "true"])
        for combo in itertools.product(*values.values()):
            props = dict(zip(values.keys(), combo))
            key = ",".join(f"{k}={v}" for k, v in sorted(props.items()))
            expected.append((f"{block}[{key}]", ",".join(selected(payload, props))))

    # `forms` keeps insertion order (the blockstate walk above); `ordered` is
    # the file order. A part names its form by its insertion index, so the two
    # tables must be crossed through `insertion`, not by indexing `ordered`.
    insertion = list(forms)
    ordered = sorted(forms.items(), key=lambda item: form_id(item[0][0], item[0][1], item[0][2]))
    index_of = {form: new for new, (form, _) in enumerate(ordered)}

    lines: list[str] = []
    lines.append("// Generated by tools/gen_shape_models.py from the ten colour-able shapes'")
    lines.append("// blockstates. Do not edit by hand: change the blockstate (or the generator)")
    lines.append("// and re-run it. The unit tests compare the matcher against EXPECTED, the")
    lines.append("// literal reading of the same JSONs.")
    lines.append("")
    lines.append("/// One baked model the ten shapes draw, as `standalone_models` registers it.")
    lines.append("pub struct Form {")
    lines.append("    /// The id resolved through `RenderAssets::model`.")
    lines.append("    pub id: &'static str,")
    lines.append("    /// The block model file it bakes.")
    lines.append("    pub model: &'static str,")
    lines.append("    /// Quarter turns about X, Y, Z: the blockstate's `x`/`y` over 90.")
    lines.append("    pub turns: [u8; 3],")
    lines.append("    /// Whether the blockstate locks the UVs to the resulting face.")
    lines.append("    pub uvlock: bool,")
    lines.append("}")
    lines.append("")
    lines.append("/// One part of a shape's state: drawn when every condition matches.")
    lines.append("pub struct Part {")
    lines.append("    /// Index into [`FORMS`].")
    lines.append("    pub form: usize,")
    lines.append("    /// Property conditions, all of which must hold (empty: always).")
    lines.append("    pub when: &'static [(&'static str, &'static str)],")
    lines.append("}")
    lines.append("")
    lines.append("/// One colour-able shape: its block id and the parts its states select from.")
    lines.append("pub struct Shape {")
    lines.append("    pub block: &'static str,")
    lines.append("    pub parts: &'static [Part],")
    lines.append("}")
    lines.append("")
    lines.append("/// Every distinct model the ten shapes' blockstates name.")
    lines.append("#[rustfmt::skip]")
    lines.append("pub const FORMS: &[Form] = &[")
    for (model, turns, uvlock), _ in ordered:
        lines.append("    Form {")
        lines.append(f"        id: {rust_str(form_id(model, turns, uvlock))},")
        lines.append(f"        model: {rust_str(model)},")
        lines.append(f"        turns: {list(turns)},")
        lines.append(f"        uvlock: {str(uvlock).lower()},")
        lines.append("    },")
    lines.append("];")
    lines.append("")
    lines.append("/// The ten shapes, each with the parts its blockstate can select.")
    lines.append("#[rustfmt::skip]")
    lines.append("pub const SHAPES: &[Shape] = &[")
    for block, parts in shapes:
        lines.append("    Shape {")
        lines.append(f"        block: {rust_str(block)},")
        lines.append("        parts: &[")
        for index, when in parts:
            form = insertion[index]
            when_text = ", ".join(
                f"({rust_str(k)}, {rust_str(v)})" for k, v in sorted(when)
            )
            lines.append(f"            Part {{ form: {index_of[form]}, when: &[{when_text}] }},")
        lines.append("        ],")
        lines.append("    },")
    lines.append("];")
    lines.append("")
    lines.append("/// Every state the ten blockstates distinguish, with the parts a literal")
    lines.append("/// reading of the JSON selects for it: `id[props]` and the parts as")
    lines.append("/// `model@x,y,z` quarter turns (plus `+uv` when the rotation locks UVs),")
    lines.append("/// comma-joined in file order. The matcher's test compares against it.")
    lines.append("#[rustfmt::skip]")
    lines.append("pub const EXPECTED: &[(&str, &str)] = &[")
    for state, models in expected:
        lines.append(f"    ({rust_str(state)}, {rust_str(models)}),")
    lines.append("];")

    target = out / "src/shape_models.rs"
    target.write_text("\n".join(lines) + "\n")
    print(f"wrote {target}: {len(ordered)} forms, {len(shapes)} shapes, {len(expected)} states")


if __name__ == "__main__":
    main()
