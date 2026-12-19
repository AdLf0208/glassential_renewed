#!/usr/bin/env python3
"""Craft every carried shape recipe in a real crafting table.

Called by tools/e2e.sh with the open game's control socket. For each landed
shape recipe in `data/glassential/recipe/` (shaped only): give exactly the
pattern's ingredients, lay them in the grid (`ctl screen` slots 100-108,
result 200), assert the result slot's id and count, take it, and assert the
ingredients were consumed (none left in the inventory after closing).

Usage: craft_shapes.py SOCK CTL X Y Z RECIPES_DIR
Exits 1 with the observed result on the first mismatch.
"""
import json
import subprocess
import sys
from pathlib import Path

WOODS = [
    "oak", "spruce", "birch", "acacia", "jungle", "dark_oak", "crimson", "warped",
    "iron", "mangrove", "bamboo", "cherry",
]
COLOURS = [
    "black", "blue", "brown", "cyan", "gray", "green", "light_blue", "light_gray",
    "lime", "magenta", "orange", "pink", "purple", "red", "white", "yellow",
]
CONVERSION_RESULTS = {f"minecraft:{w}_door" for w in WOODS} | {
    f"minecraft:{w}_trapdoor" for w in WOODS
}

SHAPE_IDS = {
    "glassential:glass_dark_ethereal_pane",
    "glassential:glass_dark_ethereal_reverse_pane",
    "glassential:glass_ethereal_pane",
    "glassential:glass_ethereal_reverse_pane",
    "glassential:glass_redstone_pane",
    "glassential:glass_redstone_tinted_pane",
    "glassential:glass_ghostly_pane",
    "glassential:glass_light_pane",
    "glassential:glass_light_tinted_pane",
    "glassential:colorable_glass_pane",
    "glassential:colorable_stained_glass_pane",
    "glassential:colorable_glass_slab",
    "glassential:colorable_stained_glass_slab",
    "glassential:glass_slab",
    "glassential:glass_door",
    "glassential:dark_ethereal_door",
    "glassential:dark_ethereal_reverse_door",
    "glassential:ethereal_door",
    "glassential:ethereal_reverse_door",
    "glassential:light_door",
    "glassential:redstone_door",
    "glassential:ghostly_door",
    "glassential:obsidian_door",
    "glassential:tinted_glass_door",
    "glassential:colorable_glass_door",
    "glassential:colorable_stained_glass_door",
    "glassential:glass_trapdoor",
    "glassential:dark_ethereal_trapdoor",
    "glassential:dark_ethereal_reverse_trapdoor",
    "glassential:ethereal_trapdoor",
    "glassential:ethereal_reverse_trapdoor",
    "glassential:redstone_trapdoor",
    "glassential:ghostly_trapdoor",
    "glassential:light_trapdoor",
    "glassential:obsidian_trapdoor",
    "glassential:tinted_glass_trapdoor",
    "glassential:colorable_glass_trapdoor",
    "glassential:colorable_stained_glass_trapdoor",
}
for _wood in WOODS:
    SHAPE_IDS.add(f"glassential:{_wood}_glass_door")
    SHAPE_IDS.add(f"glassential:{_wood}_glass_trapdoor")
for _colour in COLOURS:
    SHAPE_IDS.add(f"glassential:{_colour}_glass_door")
    SHAPE_IDS.add(f"glassential:{_colour}_glass_trapdoor")
SHAPE_IDS.add("glassential:colorable_glass_stairs")
SHAPE_IDS.add("glassential:colorable_stained_glass_stairs")
SHAPE_IDS.add("glassential:one_way_glass")
SHAPE_IDS.add("glassential:tinted_one_way_glass")


def main():
    sock, ctl, x, y, z, recipes_dir = sys.argv[1:7]
    recipes_dir = Path(recipes_dir)

    def run(*args):
        out = subprocess.run([ctl, "--socket", sock, *args], text=True, capture_output=True)
        try:
            return json.loads(out.stdout)
        except json.JSONDecodeError:
            raise SystemExit(f"ctl {' '.join(args)}: {out.stdout}{out.stderr}")

    def wait(ticks=4):
        run("wait", str(ticks))

    def slots():
        screen = run("screen")
        if "slots" not in screen:
            raise SystemExit(f"no menu is open: {screen}")
        return screen["slots"]

    def find(item):
        for slot in slots():
            if slot.get("item") == item:
                return slot["slot"]
        raise SystemExit(f"missing ingredient {item} in the inventory")

    def result():
        stack = [s for s in slots() if s["slot"] == 200]
        if not stack or not stack[0].get("item"):
            return None
        return stack[0]

    def place(item, targets):
        slot = find(item)
        run("click-slot", str(slot))
        wait(1)
        for target in targets:
            run("click-slot", str(target), "right")
            wait(1)
        run("click-slot", str(slot))
        wait(2)

    # The table once; each recipe clears and reopens it.
    run("setblock", x, y, z, "minecraft:crafting_table")
    wait(2)
    run("command", f"tp @s {float(x) - 0.5} {y} {float(z) + 0.5}")
    wait(3)

    failures = []
    crafted = []
    for path in sorted(recipes_dir.glob("*.json")):
        recipe = json.loads(path.read_text())
        result_spec = recipe.get("result") or {}
        want_item = result_spec.get("id")
        # Conversions run glass door -> vanilla wood door: their result is a
        # vanilla id, included when an ingredient is a carried shape.
        is_conversion = want_item in CONVERSION_RESULTS and any(
            (ing.get("item") in SHAPE_IDS) if isinstance(ing, dict) else (ing in SHAPE_IDS)
            for ing in recipe.get("ingredients", [])
        )
        if want_item not in SHAPE_IDS and not is_conversion:
            continue
        want_count = result_spec.get("count", 1)
        if recipe.get("type") == "minecraft:crafting_shapeless":
            cells = {}
            slot = 100
            for ingredient in recipe.get("ingredients", []):
                item = ingredient if isinstance(ingredient, str) else ingredient.get("item")
                if not item or item.startswith("#"):
                    failures.append(f"{path.name}: unsupported ingredient {ingredient!r}")
                    item = None
                if item:
                    cells.setdefault(item, []).append(slot)
                    slot += 1
            if any(f.startswith(path.name) for f in failures):
                continue
            run("close")
            wait(2)
            run("command", "clear @s")
            for item, targets in cells.items():
                run("give", item, str(len(targets)))
            wait(3)
            run("interact", x, y, z)
            wait(5)
            for item, targets in cells.items():
                place(item, targets)
            got = result()
            print(f"craft {want_item} ->", json.dumps(got))
            if not got or got.get("item") != want_item or got.get("count") != want_count:
                failures.append(f"{want_item}: expected {want_count} {want_item}, got {got}")
                run("close")
                wait(2)
                continue
            run("click-slot", "200")
            wait(3)
            run("close")
            wait(3)
            counts = run("inventory").get("counts", {})
            if counts.get(want_item, 0) < want_count:
                failures.append(f"{want_item}: crafted stack reached inventory as {counts.get(want_item, 0)}, not {want_count}")
            for item in cells:
                if counts.get(item, 0) != 0:
                    failures.append(f"{want_item}: ingredient {item} left {counts.get(item, 0)} unconsumed")
            crafted.append(want_item)
            continue
        if recipe.get("type") != "minecraft:crafting_shaped":
            failures.append(f"{path.name}: expected a shaped recipe, got {recipe.get('type')}")
            continue
        pattern = recipe["pattern"]
        key = recipe["key"]
        # One ingredient item per pattern char in these recipes.
        cells = {}  # item -> [grid slot]
        for row, line in enumerate(pattern):
            for col, ch in enumerate(line):
                if ch == " ":
                    continue
                ingredient = key[ch]
                item = ingredient if isinstance(ingredient, str) else ingredient.get("item")
                if not item or item.startswith("#"):
                    failures.append(f"{path.name}: unsupported ingredient {ingredient!r}")
                    item = None
                if item:
                    cells.setdefault(item, []).append(100 + row * 3 + col)
        if any(f.startswith(path.name) for f in failures):
            continue
        run("close")
        wait(2)
        run("command", "clear @s")
        for item, targets in cells.items():
            run("give", item, str(len(targets)))
        wait(3)
        run("interact", x, y, z)
        wait(5)
        for item, targets in cells.items():
            place(item, targets)
        got = result()
        print(f"craft {want_item} ->", json.dumps(got))
        if not got or got.get("item") != want_item or got.get("count") != want_count:
            failures.append(f"{want_item}: expected {want_count} {want_item}, got {got}")
            run("close")
            wait(2)
            continue
        run("click-slot", "200")
        wait(3)
        run("close")
        wait(3)
        counts = run("inventory").get("counts", {})
        made = counts.get(want_item, 0)
        if made < want_count:
            failures.append(f"{want_item}: crafted stack reached inventory as {made}, not {want_count}")
        for item in cells:
            left = counts.get(item, 0)
            if left != 0:
                failures.append(f"{want_item}: ingredient {item} left {left} unconsumed")
        crafted.append(want_item)

    run("close")
    wait(3)
    missing = SHAPE_IDS - set(crafted)
    if missing:
        failures.append(f"uncrafted shapes: {sorted(missing)}")
    print(f"crafted {len(crafted)}/{len(SHAPE_IDS)} shape recipes")
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
