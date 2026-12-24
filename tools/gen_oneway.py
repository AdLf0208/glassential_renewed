#!/usr/bin/env python3
"""Generate the one-way glass content (slice 9) from the upstream tree.

`one_way_glass` and `tinted_one_way_glass` (`GlassentialBlocks.java:185-193`)
are the last block family: upstream bakes a custom model per state
(`glassential:one_way_loader`, `OneWayBakedModel`) that swaps the
`opaque_face` side's quads for the mimic block model's. The pin cannot load a
custom baked model, so the static model draws nothing
(`render_shape: ENTITYBLOCK_ANIMATED`) and the port's block entity renderer
draws the cube instead (`src/support.rs`, `OneWay`).

Written from the upstream tree:

- `data/glassential/horizon/block/<id>.json`: the glass template (tinted for
  the tinted variant, which blocks light as upstream's `getLightBlock` does),
  hardness 0.3 and `occludes: false` (upstream's `strength(0.3F).noOcclusion()`),
  the six-value `opaque_face` enum defaulting NORTH, the animated render shape;
- `assets/glassential/blockstates/<id>.json`: all six variants on the empty model;
- `assets/glassential/models/block/<id>.json`: no elements, the glass particle;
- `assets/glassential/models/item/<id>.json`: upstream's (the vanilla glass
  model, so the icon is the glass texture);
- `assets/glassential/items/<id>.json`: the 26.3 item definition;
- `data/glassential/recipe/<id>.json`: upstream's shaped recipe in 26.3 form;
- `data/glassential/loot_table/blocks/<id>.json`: the silk-touch pool
  (`GlassentialBlockLoot.dropWhenSilkTouch`);
- tags (`impermeable`, `c:glass_blocks`, and `c:glass_blocks/tinted` for the
  tinted one), the functional creative tab and the lang names + tooltip keys.

Usage:
    python3 tools/gen_oneway.py [--upstream DIR] [--out DIR]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

# id, template, glass model (vanilla), tab
ONEWAY = [
    ("one_way_glass", "minecraft:glass", "minecraft:block/glass", "functional"),
    (
        "tinted_one_way_glass",
        "minecraft:tinted_glass",
        "minecraft:block/tinted_glass",
        "functional",
    ),
]

FACES = ["down", "up", "north", "south", "west", "east"]


def load_json(path: Path):
    return json.loads(path.read_text())


def dump_json(path: Path, payload) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2) + "\n")


def convert_recipe(payload):
    def convert(node):
        if isinstance(node, dict):
            if set(node) == {"item"}:
                return node["item"]
            if set(node) == {"tag"}:
                return "#" + node["tag"]
            return {k: convert(v) for k, v in node.items()}
        if isinstance(node, list):
            return [convert(item) for item in node]
        return node

    return convert(payload)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--upstream",
        type=Path,
        default=Path(__file__).resolve().parents[2] / "_shared" / "upstream" / "glassential" / "repo",
    )
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    up = args.upstream / "src/main/resources"
    out = args.out
    assert (up / "assets/glassential/blockstates").is_dir(), f"no upstream tree at {up}"

    upstream_lang = load_json(up / "assets/glassential/lang/en_us.json")
    lang_path = out / "assets/glassential/lang/en_us.json"
    lang = json.loads(lang_path.read_text())

    for shape_id, template, glass_model, tab in ONEWAY:
        full = f"glassential:{shape_id}"
        # Declaration: upstream's properties, the real state, the BE renderer's shape.
        declaration = {
            "template": template,
            "properties": {
                "hardness": 0.3,
                "occludes": False,
                "render_shape": "ENTITYBLOCK_ANIMATED",
            },
            "state_properties": {
                "opaque_face": {"type": "enum", "values": FACES},
            },
            "default_state": {"opaque_face": "north"},
            "item": True,
        }
        dump_json(out / "data/glassential/horizon/block" / f"{shape_id}.json", declaration)
        # Blockstate: every variant on the empty model (the BE draws the cube).
        dump_json(
            out / "assets/glassential/blockstates" / f"{shape_id}.json",
            {
                "variants": {
                    f"opaque_face={face}": {"model": f"glassential:block/{shape_id}"}
                    for face in FACES
                }
            },
        )
        # No static geometry; the particle is the glass the BE draws.
        dump_json(
            out / "assets/glassential/models/block" / f"{shape_id}.json",
            {"textures": {"particle": glass_model}, "elements": []},
        )
        # Upstream's item model (the vanilla glass model).
        item_src = up / "assets/glassential/models/item" / f"{shape_id}.json"
        assert item_src.exists(), f"missing upstream item model {shape_id}"
        dump_json(
            out / "assets/glassential/models/item" / f"{shape_id}.json",
            load_json(item_src),
        )
        dump_json(
            out / "assets/glassential/items" / f"{shape_id}.json",
            {"model": {"type": "minecraft:model", "model": f"glassential:item/{shape_id}"}},
        )
        # Recipe: upstream's one shaped recipe for this result, in 26.3 string form.
        recipe_src = up / "data/glassential/recipe" / f"{shape_id}.json"
        assert recipe_src.exists(), f"missing upstream recipe {shape_id}"
        dump_json(
            out / "data/glassential/recipe" / f"{shape_id}.json",
            convert_recipe(load_json(recipe_src)),
        )
        # Loot: upstream's dropWhenSilkTouch pool.
        dump_json(
            out / "data/glassential/loot_table/blocks" / f"{shape_id}.json",
            {
                "type": "minecraft:block",
                "pools": [
                    {
                        "condition": "minecraft:tool/can_silk_touch",
                        "entries": [{"type": "minecraft:item", "name": full}],
                        "rolls": 1,
                    }
                ],
                "random_sequence": f"glassential:blocks/{shape_id}",
            },
        )
        # Lang: the block name and its two tooltip lines (upstream's class lines).
        for key in (
            f"block.glassential.{shape_id}",
            "tooltip.glassential.one_way",
            "tooltip.glassential.one_way.hint",
        ):
            assert key in upstream_lang, f"no upstream lang for {key}"
            lang[key] = upstream_lang[key]

    dump_json(lang_path, lang)

    def extend_tag(relative: str, ids: list[str]) -> None:
        path = out / relative
        payload = load_json(path) if path.exists() else {"values": []}
        values = payload.setdefault("values", [])
        for block_id in ids:
            tagged = f"glassential:{block_id}"
            if tagged not in values:
                values.append(tagged)
        dump_json(path, payload)

    every = [shape_id for shape_id, *_ in ONEWAY]
    tinted = [shape_id for shape_id, template, *_ in ONEWAY if "tinted" in template]
    extend_tag("data/minecraft/tags/block/impermeable.json", every)
    extend_tag("data/c/tags/block/glass_blocks.json", every)
    extend_tag("data/c/tags/block/glass_blocks/tinted.json", tinted)

    tabs = {"functional": "glassential_tab", "blocks": "glassential_tab_misc"}
    for tab_name, wanted in tabs.items():
        path = out / "data/glassential/horizon/creative_tab" / f"{wanted}.json"
        payload = load_json(path)
        items = payload.setdefault("items", [])
        for shape_id, _template, _glass, tab in ONEWAY:
            if tab == tab_name:
                tagged = f"glassential:{shape_id}"
                if tagged not in items:
                    items.append(tagged)
        dump_json(path, payload)

    print(f"generated {len(ONEWAY)} one-way glasses")


if __name__ == "__main__":
    main()
