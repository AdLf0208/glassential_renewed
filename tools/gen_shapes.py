#!/usr/bin/env python3
"""Generate the Glassential shape content (slice 6) from the upstream tree.

The 94 shapes — 11 panes, 3 slabs, 12 functional doors/trapdoors,
12 wood-glass doors/trapdoors and 16 dyed door/trapdoor pairs —
registered in `GlassentialBlocks.java` (panes :306-326, slabs :332-348,
doors :214-232/:334-342/:377, trapdoors :260-276/:336-344/:398). 

Copied byte for byte from the upstream 1.21.1 checkout: blockstates, block
models (following `glassential:` parents transitively), item models, and
the textures those models reference. Rewritten:

- `data/glassential/horizon/block/<id>.json` template declarations;
- `data/glassential/recipe/<id>.json` in 26.3 string form, taken from the
  upstream recipe whose result is the shape;
- loot tables: slabs in the vanilla slab form (type=double drops 2),
  everything else the slice-1 silk-touch pool (`GlassentialBlockLoot.java`
  uses `createSlabItemTable` for slabs, `dropWhenSilkTouch` otherwise);
- tags (`impermeable` += panes+slabs, new `c:glass_panes`,
  `minecraft:doors`, `minecraft:trapdoors`), the two creative tabs (by
  upstream's `isSimpleBlock` flag), and the shapes' lang names;
- `assets/glassential/items/<id>.json` 26.3 item definitions.

Usage:
    python3 tools/gen_shapes.py [--upstream DIR] [--out DIR]
"""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

from gen_content import carry_texture

# id, template, tab ("functional" | "blocks"), extra block properties
PROTECTED = {"hardness": 1.0, "explosion_resistance": 1200.0, "requires_tool": True}
SLAB_PROPS = {"hardness": 0.3, "explosion_resistance": 0.3}

SHAPES = [
    # Panes (all functional; light panes emit 15).
    ("glass_dark_ethereal_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_dark_ethereal_reverse_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_ethereal_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_ethereal_reverse_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_redstone_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_redstone_tinted_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_ghostly_pane", "minecraft:glass_pane", "functional", {}),
    ("glass_light_pane", "minecraft:glass_pane", "functional", {"light": 15}),
    ("glass_light_tinted_pane", "minecraft:glass_pane", "functional", {"light": 15}),
    ("colorable_glass_pane", "minecraft:glass_pane", "functional", {}),
    ("colorable_stained_glass_pane", "minecraft:glass_pane", "functional", {}),
    # Slabs (stone_slab class; glass hardness/resistance).
    ("colorable_glass_slab", "minecraft:stone_slab", "functional", SLAB_PROPS),
    ("colorable_stained_glass_slab", "minecraft:stone_slab", "functional", SLAB_PROPS),
    ("glass_slab", "minecraft:stone_slab", "blocks", SLAB_PROPS),
    # Doors (oak class; obsidian copies the iron class + protected props).
    ("glass_door", "minecraft:oak_door", "blocks", {}),
    ("dark_ethereal_door", "minecraft:oak_door", "functional", {}),
    ("dark_ethereal_reverse_door", "minecraft:oak_door", "functional", {}),
    ("ethereal_door", "minecraft:oak_door", "functional", {}),
    ("ethereal_reverse_door", "minecraft:oak_door", "functional", {}),
    ("light_door", "minecraft:oak_door", "functional", {"light": 15}),
    ("redstone_door", "minecraft:oak_door", "functional", {}),
    ("ghostly_door", "minecraft:oak_door", "functional", {}),
    ("obsidian_door", "minecraft:iron_door", "functional", PROTECTED),
    ("colorable_glass_door", "minecraft:oak_door", "functional", {}),
    ("colorable_stained_glass_door", "minecraft:oak_door", "functional", {}),
    ("tinted_glass_door", "minecraft:oak_door", "blocks", {}),
    # Trapdoors (same split).
    ("glass_trapdoor", "minecraft:oak_trapdoor", "blocks", {}),
    ("dark_ethereal_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("dark_ethereal_reverse_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("ethereal_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("ethereal_reverse_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("redstone_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("ghostly_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("light_trapdoor", "minecraft:oak_trapdoor", "functional", {"light": 15}),
    ("obsidian_trapdoor", "minecraft:iron_trapdoor", "functional", PROTECTED),
    ("colorable_glass_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("colorable_stained_glass_trapdoor", "minecraft:oak_trapdoor", "functional", {}),
    ("tinted_glass_trapdoor", "minecraft:oak_trapdoor", "blocks", {}),
]

# Wood-glass doors/trapdoors (`GlassentialBlocks.java:234-302`): each copies
# its own wood's door/trapdoor class (iron included), all in the blocks tab.
WOODS = [
    "oak", "spruce", "birch", "acacia", "jungle", "dark_oak", "crimson", "warped",
    "iron", "mangrove", "bamboo", "cherry",
]
for _wood in WOODS:
    SHAPES.append((f"{_wood}_glass_door", f"minecraft:{_wood}_door", "blocks", {}))
for _wood in WOODS:
    SHAPES.append((f"{_wood}_glass_trapdoor", f"minecraft:{_wood}_trapdoor", "blocks", {}))

# Dyed doors/trapdoors (`GlassentialBlocks.java:360-396`): oak classes, dyed
# stained glass recipes; the upstream map colour is not carried (the schema's
# numeric map_color has no dye-name form).
COLOURS = [
    "black", "blue", "brown", "cyan", "gray", "green", "light_blue", "light_gray",
    "lime", "magenta", "orange", "pink", "purple", "red", "white", "yellow",
]
for _colour in COLOURS:
    SHAPES.append((f"{_colour}_glass_door", "minecraft:oak_door", "blocks", {}))
for _colour in COLOURS:
    SHAPES.append((f"{_colour}_glass_trapdoor", "minecraft:oak_trapdoor", "blocks", {}))

# Colorable stairs (`GlassentialBlocks.java:330-339`): the last registered
# shape family, on the oak stairs class, functional tab.
SHAPES.append(("colorable_glass_stairs", "minecraft:oak_stairs", "functional", {}))
SHAPES.append(("colorable_stained_glass_stairs", "minecraft:oak_stairs", "functional", {}))

# The ten colour-able shapes draw through the block entity renderer (their
# stored colour tints their own models, which the block tint source cannot
# read), so their static model is left out of the normal mesh.
TINTED_SHAPES = {
    "colorable_glass_pane",
    "colorable_stained_glass_pane",
    "colorable_glass_slab",
    "colorable_stained_glass_slab",
    "colorable_glass_door",
    "colorable_stained_glass_door",
    "colorable_glass_trapdoor",
    "colorable_stained_glass_trapdoor",
    "colorable_glass_stairs",
    "colorable_stained_glass_stairs",
}


def load_json(path: Path):
    return json.loads(path.read_text())


def dump_json(path: Path, payload) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2) + "\n")


def copy_into(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    # A Fusion sheet is cut to its layout's grid (gen_content.carry_texture):
    # the pin's tile cutter refuses the author's padded rows.
    carry_texture(src, dst, src.with_suffix(src.suffix + ".mcmeta"))


def model_refs(payload) -> tuple[list[str], list[str]]:
    """(glassential model parents, glassential textures) in a model JSON."""
    models, textures = [], []

    def walk(node):
        if isinstance(node, dict):
            for key, value in node.items():
                if key == "parent" and isinstance(value, str) and value.startswith("glassential:"):
                    models.append(value.split(":", 1)[1])
                elif key == "textures" and isinstance(value, dict):
                    for tex in value.values():
                        if isinstance(tex, str) and tex.startswith("glassential:"):
                            textures.append(tex.split(":", 1)[1])
                else:
                    walk(value)
        elif isinstance(node, list):
            for item in node:
                walk(item)

    walk(payload)
    return models, textures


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
    parser.add_argument("--upstream", type=Path, default=Path(__file__).resolve().parents[2] / "_shared" / "upstream" / "glassential" / "repo")
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    up = args.upstream / "src/main/resources"
    out = args.out
    assert (up / "assets/glassential/blockstates").is_dir(), f"no upstream tree at {up}"

    upstream_lang = load_json(up / "assets/glassential/lang/en_us.json")
    upstream_recipes = {}
    for path in (up / "data/glassential/recipe").glob("*.json"):
        payload = load_json(path)
        result = payload.get("result") or {}
        if isinstance(result, dict) and result.get("id"):
            upstream_recipes.setdefault(result["id"], []).append(path)

    lang_path = out / "assets/glassential/lang/en_us.json"
    lang = json.loads(lang_path.read_text())
    copied_models: set[str] = set()
    copied_textures: set[str] = set()

    def copy_model_tree(model_path: str) -> None:
        if model_path in copied_models:
            return
        copied_models.add(model_path)
        src = up / "assets/glassential/models" / f"{model_path}.json"
        assert src.exists(), f"missing upstream model {model_path}"
        copy_into(src, out / "assets/glassential/models" / f"{model_path}.json")
        parents, textures = model_refs(load_json(src))
        for parent in parents:
            copy_model_tree(parent)
        for tex in textures:
            if tex not in copied_textures:
                copied_textures.add(tex)
                copy_into(up / "assets/glassential/textures" / f"{tex}.png", out / "assets/glassential/textures" / f"{tex}.png")

    def blockstate_models(payload) -> list[str]:
        found = []

        def walk(node):
            if isinstance(node, dict):
                for key, value in node.items():
                    if key == "model" and isinstance(value, str) and value.startswith("glassential:"):
                        found.append(value.split(":", 1)[1])
                    else:
                        walk(value)
            elif isinstance(node, list):
                for item in node:
                    walk(item)

        walk(payload)
        return found

    for shape_id, template, tab, props in SHAPES:
        full = f"glassential:{shape_id}"
        # Declaration.
        declaration = {"template": template}
        shape_props = dict(props)
        if shape_id in TINTED_SHAPES:
            # Upstream's `ColorableGlass.addProperties` puts `lit`/`dark`/
            # `invisible` on every colour-able class; `lit` is the state mirror
            # of the stored light mode, and the light engine re-asks a block's
            # parts when its state changes (a stored mode alone stays dark).
            declaration["state_properties"] = {"lit": {"type": "boolean"}}
            shape_props["render_shape"] = "ENTITYBLOCK_ANIMATED"
            # The stored Light mode answers through the light_emission part; the
            # light engine asks it only for a block declaring dynamic light.
            shape_props["dynamic_light"] = True
        if shape_props:
            declaration["properties"] = shape_props
        if shape_id in TINTED_SHAPES:
            # Top-level content field (not a property): the block entity publishes
            # its outline and collision through BlockEntityRef::set_shapes.
            declaration["shapes_from_block_entity"] = True
        declaration["item"] = True
        dump_json(out / "data/glassential/horizon/block" / f"{shape_id}.json", declaration)
        # Blockstate + models + textures.
        state_src = up / "assets/glassential/blockstates" / f"{shape_id}.json"
        assert state_src.exists(), f"missing blockstate {shape_id}"
        copy_into(state_src, out / "assets/glassential/blockstates" / f"{shape_id}.json")
        for model in blockstate_models(load_json(state_src)):
            copy_model_tree(model)
        # Item model + definition.
        item_src = up / "assets/glassential/models/item" / f"{shape_id}.json"
        assert item_src.exists(), f"missing item model {shape_id}"
        copy_into(item_src, out / "assets/glassential/models/item" / f"{shape_id}.json")
        _, item_textures = model_refs(load_json(item_src))
        for tex in item_textures:
            if tex not in copied_textures:
                copied_textures.add(tex)
                copy_into(up / "assets/glassential/textures" / f"{tex}.png", out / "assets/glassential/textures" / f"{tex}.png")
        dump_json(
            out / "assets/glassential/items" / f"{shape_id}.json",
            {"model": {"type": "minecraft:model", "model": f"glassential:item/{shape_id}"}},
        )
        # Recipe (exactly the upstream shaped recipes for this result).
        sources = upstream_recipes.get(full) or []
        assert sources, f"no upstream recipe for {full}"
        assert len(sources) == 1, f"{full}: {len(sources)} recipes {sources}"
        recipe = convert_recipe(load_json(sources[0]))
        assert recipe.get("type") in (
            "minecraft:crafting_shaped",
            "minecraft:crafting_shapeless",
        ), f"{full}: {recipe.get('type')}"
        dump_json(out / "data/glassential/recipe" / f"{shape_id}.json", recipe)
        # Wood-glass conversion back to the vanilla door/trapdoor.
        if "_glass_door" in shape_id or "_glass_trapdoor" in shape_id:
            conversions = []
            for candidate in (up / "data/glassential/recipe").glob("*.json"):
                payload = load_json(candidate)
                result = payload.get("result") or {}
                ingredients = payload.get("ingredients") or []
                takes_shape = any(
                    isinstance(ing, dict) and ing.get("item") == full for ing in ingredients
                )
                if takes_shape and isinstance(result, dict) and result.get("id", "").startswith("minecraft:"):
                    conversions.append(candidate)
            if "_glass_" in shape_id and shape_id.rsplit("_glass_", 1)[0] in WOODS:
                assert len(conversions) == 1, f"{full}: conversions {conversions}"
                dump_json(
                    out / "data/glassential/recipe" / conversions[0].name,
                    convert_recipe(load_json(conversions[0])),
                )
        # Loot.
        if "slab" in shape_id:
            loot = {
                "type": "minecraft:block",
                "pools": [
                    {
                        "entries": [
                            {
                                "type": "minecraft:item",
                                "modifier": [
                                    {
                                        "type": "minecraft:set_count",
                                        "condition": {
                                            "type": "minecraft:match_block",
                                            "blocks": full,
                                            "state": {"type": "double"},
                                        },
                                        "count": 2,
                                    },
                                ],
                                "name": full,
                            }
                        ],
                        "rolls": 1,
                    }
                ],
                "random_sequence": f"glassential:blocks/{shape_id}",
            }
        else:
            loot = {
                "type": "minecraft:block",
                "pools": [
                    {
                        "condition": "minecraft:tool/can_silk_touch",
                        "entries": [{"type": "minecraft:item", "name": full}],
                        "rolls": 1,
                    }
                ],
                "random_sequence": f"glassential:blocks/{shape_id}",
            }
        dump_json(out / "data/glassential/loot_table/blocks" / f"{shape_id}.json", loot)
        # Lang name.
        key = f"block.glassential.{shape_id}"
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

    panes = [s for s, *_ in SHAPES if s.endswith("_pane")]
    slabs = [s for s, *_ in SHAPES if s.endswith("_slab")]
    doors = [s for s, *_ in SHAPES if s.endswith("_door")]
    trapdoors = [s for s, *_ in SHAPES if s.endswith("_trapdoor")]
    extend_tag("data/minecraft/tags/block/impermeable.json", panes + slabs)
    extend_tag("data/c/tags/block/glass_panes.json", panes)
    extend_tag("data/minecraft/tags/block/doors.json", doors)
    extend_tag("data/minecraft/tags/block/trapdoors.json", trapdoors)
    dyed = [s for s in doors + trapdoors if s.rsplit("_glass_", 1)[0] in COLOURS]
    extend_tag("data/c/tags/block/dyed.json", dyed)
    for colour in COLOURS:
        extend_tag(
            f"data/c/tags/block/dyed/{colour}.json",
            [f"{colour}_glass_door", f"{colour}_glass_trapdoor"],
        )

    for tab_name, wanted in (("functional", "glassential_tab"), ("blocks", "glassential_tab_misc")):
        path = out / "data/glassential/horizon/creative_tab" / f"{wanted}.json"
        payload = load_json(path)
        items = payload.setdefault("items", [])
        for shape_id, _template, tab, _props in SHAPES:
            if tab == tab_name:
                tagged = f"glassential:{shape_id}"
                if tagged not in items:
                    items.append(tagged)
        dump_json(path, payload)

    print(f"generated {len(SHAPES)} shapes ({len(copied_models)} models, {len(copied_textures)} textures)")


if __name__ == "__main__":
    main()
