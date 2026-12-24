#!/usr/bin/env python3
"""Craft every carried full-cube recipe in a real crafting table.

Called by tools/e2e.sh with the open game's control socket. For each of the
28 full-cube recipes (24 blocks plus the four alternate conversions), in the
ORACLE's order:

1. read its carried recipe from `data/glassential/recipe/` and check it
   against the ORACLE table below - the result id/count and the ingredient
   multiset read from the upstream jar (`Glassential-renewed-1.21.1-3.4.7.jar`,
   `data/glassential/recipe/<id>.json`), never from the port's own data; a
   carried cube recipe with no oracle row is a failure too, so the table and
   the package cannot drift apart;
2. give exactly the pattern's ingredients, lay them in the grid
   (`ctl screen` slots 100-108, result 200), assert the result slot's id and
   count;
3. take the result, assert the grid holds only the recipe's remainders
   (the lava lamps leave an empty bucket), close, and assert the
   inventory grew by the result while every ingredient was consumed;
4. a stick control (eight glass around one stick) must leave the result
   empty.

`SELFTEST=recipes` inverts one row: it asserts the amethyst conversion yields
one dark ethereal (it yields two) and must fail (the inversion never observes
its false premise).

Usage: craft_recipes.py SOCK CTL X Y Z RECIPES_DIR [SELFTEST] [SHOT_DIR]
Exits 1 with the observed result on the first mismatch.
"""
import json
import subprocess
import sys
from collections import Counter
from pathlib import Path

# The 24 full-cube glasses (src/runtime.rs GLASSES, upstream registration order).
CUBE_IDS = [
    "glassential:glass_dark_ethereal",
    "glassential:glass_dark_ethereal_reverse",
    "glassential:glass_ethereal",
    "glassential:glass_ethereal_reverse",
    "glassential:glass_ghostly",
    "glassential:colorable_glass",
    "glassential:colorable_stained_glass",
    "glassential:glass_light",
    "glassential:glass_light_tinted",
    "glassential:glass_redstone",
    "glassential:glass_redstone_tinted",
    "glassential:smart_glass",
    "glassential:obsidian_glass",
    "glassential:stone_glass",
    "glassential:sandstone_glass",
    "glassential:ice_glass",
    "glassential:iron_glass",
    "glassential:gravity_glass",
    "glassential:clear_fluid_glass",
    "glassential:clear_fluid_fake_glass",
    "glassential:glass_lava_lamp",
    "glassential:glass_lava_lamp_tinted",
    "glassential:glass_glowstone_lamp",
    "glassential:glass_glowstone_lamp_tinted",
]

# Oracle from the upstream jar 3.4.7 (not from this port's data), keyed by the
# upstream recipe file: the result count and the ingredient multiset each
# recipe declares upstream. The four `_from_` rows are the alternate
# conversions the package carried only from 0.2.28.
ORACLE = {
    "glass_dark_ethereal": (8, {"minecraft:tinted_glass": 8, "minecraft:ender_eye": 1}),
    "glass_dark_ethereal_from_ethereal": (
        2,
        {"glassential:glass_ethereal": 1, "minecraft:amethyst_shard": 4},
    ),
    "glass_dark_ethereal_from_reverse": (1, {"glassential:glass_dark_ethereal_reverse": 1}),
    "glass_dark_ethereal_reverse": (1, {"glassential:glass_dark_ethereal": 1}),
    "glass_dark_ethereal_reverse_from_ethereal_reverse": (
        2,
        {"glassential:glass_ethereal_reverse": 1, "minecraft:amethyst_shard": 4},
    ),
    "glass_ethereal": (4, {"minecraft:glass": 4, "minecraft:ender_eye": 1}),
    "glass_ethereal_from_reverse": (1, {"glassential:glass_ethereal_reverse": 1}),
    "glass_ethereal_reverse": (1, {"glassential:glass_ethereal": 1}),
    "glass_ghostly": (4, {"minecraft:glass": 4, "minecraft:ender_pearl": 1}),
    "colorable_glass": (
        8,
        {"minecraft:red_dye": 1, "minecraft:green_dye": 3, "minecraft:blue_dye": 1,
         "minecraft:quartz": 1, "minecraft:glass": 3},
    ),
    "colorable_stained_glass": (
        8,
        {"minecraft:red_dye": 1, "minecraft:green_dye": 3, "minecraft:blue_dye": 1,
         "minecraft:amethyst_shard": 1, "minecraft:white_stained_glass": 3},
    ),
    "glass_light": (8, {"minecraft:glowstone": 1, "minecraft:glass": 8}),
    "glass_light_tinted": (8, {"minecraft:tinted_glass": 1, "glassential:glass_light": 8}),
    "glass_redstone": (8, {"minecraft:redstone_block": 1, "minecraft:glass": 8}),
    "glass_redstone_tinted": (8, {"minecraft:tinted_glass": 1, "glassential:glass_redstone": 8}),
    "smart_glass": (6, {"minecraft:glass": 6, "minecraft:redstone": 2, "minecraft:amethyst_shard": 1}),
    "obsidian_glass": (4, {"minecraft:glass": 4, "minecraft:obsidian": 4}),
    "stone_glass": (4, {"minecraft:glass": 4, "minecraft:stone": 4}),
    "sandstone_glass": (4, {"minecraft:glass": 4, "minecraft:cut_sandstone": 4}),
    "ice_glass": (8, {"minecraft:ice": 1, "minecraft:glass": 8}),
    "iron_glass": (4, {"minecraft:glass": 4, "minecraft:iron_ingot": 4}),
    "gravity_glass": (8, {"minecraft:cobweb": 1, "glassential:iron_glass": 8}),
    "clear_fluid_glass": (8, {"minecraft:glass": 8, "minecraft:prismarine_crystals": 1}),
    "clear_fluid_fake_glass": (8, {"glassential:clear_fluid_glass": 8, "minecraft:ender_eye": 1}),
    "glass_lava_lamp": (2, {"minecraft:lava_bucket": 1, "minecraft:glass": 8}),
    "glass_lava_lamp_tinted": (2, {"minecraft:lava_bucket": 1, "minecraft:tinted_glass": 8}),
    "glass_glowstone_lamp": (
        2,
        {"minecraft:glowstone": 1, "minecraft:glass": 6, "glassential:glass_light": 2},
    ),
    "glass_glowstone_lamp_tinted": (
        2,
        {"minecraft:glowstone": 1, "minecraft:tinted_glass": 6, "glassential:glass_light": 2},
    ),
}


def ingredient(spec):
    """A 26.3 ingredient (a string id, or an object with `item`)."""
    if isinstance(spec, str):
        return spec
    return spec.get("item")


# Crafting remainders: an ingredient that leaves something behind in the grid.
# Of the 24 full-cube recipes only the lava bucket does (an empty bucket).
REMAINDERS = {"minecraft:lava_bucket": "minecraft:bucket"}


def remainders_of(cells):
    """The grid's expected contents after taking the result, as a Counter."""
    left = Counter()
    for ing, targets in cells.items():
        if ing in REMAINDERS:
            left[REMAINDERS[ing]] += len(targets)
    return left


def cells_of(recipe):
    """item -> grid slots, the way the game lays the recipe out."""
    cells = {}
    if recipe.get("type") == "minecraft:crafting_shapeless":
        for offset, spec in enumerate(recipe.get("ingredients", [])):
            item = ingredient(spec)
            cells.setdefault(item, []).append(100 + offset)
        return cells
    for row, line in enumerate(recipe.get("pattern", [])):
        for col, char in enumerate(line):
            if char == " ":
                continue
            item = ingredient(recipe["key"][char])
            cells.setdefault(item, []).append(100 + row * 3 + col)
    return cells


def main():
    sock, ctl, x, y, z, recipes_dir = sys.argv[1:7]
    selftest = sys.argv[7] if len(sys.argv) > 7 else "0"
    shot_dir = Path(sys.argv[8]) if len(sys.argv) > 8 else None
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

    def grid_items():
        return [s["item"] for s in slots() if 100 <= s["slot"] <= 108 and s.get("item")]

    def place(item, targets):
        slot = find(item)
        run("click-slot", str(slot))
        wait(1)
        for target in targets:
            run("click-slot", str(target), "right")
            wait(1)
        run("click-slot", str(slot))
        wait(2)

    def open_table(items):
        run("close")
        wait(2)
        run("command", "clear @s")
        for item, count in items.items():
            run("give", item, str(count))
        wait(3)
        run("interact", x, y, z)
        wait(5)

    failures = []

    # The family rule, checked against the carried data before any crafting:
    # every carried cube recipe must be the one upstream declares, and every
    # upstream cube recipe must be carried.
    loaded = {}
    for path in sorted(recipes_dir.glob("*.json")):
        recipe = json.loads(path.read_text())
        if (recipe.get("result") or {}).get("id") in CUBE_IDS:
            loaded[path.stem] = recipe
    missing = sorted(set(ORACLE) - set(loaded))
    unknown = sorted(set(loaded) - set(ORACLE))
    if missing:
        raise SystemExit(f"FAIL: no carried recipe for {missing}")
    if unknown:
        raise SystemExit(f"FAIL: carried cube recipes with no oracle row: {unknown}")
    for name, recipe in loaded.items():
        want_count, want_ingredients = ORACLE[name]
        got_count = (recipe.get("result") or {}).get("count", 1)
        got_ingredients = Counter()
        for ing, targets in cells_of(recipe).items():
            got_ingredients[ing] += len(targets)
        if got_count != want_count or dict(got_ingredients) != want_ingredients:
            failures.append(
                f"{name}: jar says {want_count} out of {dict(sorted(want_ingredients.items()))}, "
                f"carried data says {got_count} out of {dict(sorted(got_ingredients.items()))}"
            )
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        raise SystemExit(1)

    # The table once; each recipe clears and reopens it.
    run("setblock", x, y, z, "minecraft:crafting_table")
    wait(2)
    run("command", f"tp @s {float(x) - 0.5} {y} {float(z) + 0.5}")
    wait(3)

    crafted = []
    observed = {}
    for name in ORACLE:
        recipe = loaded[name]
        result_id = recipe["result"]["id"]
        want_count = ORACLE[name][0]
        cells = cells_of(recipe)
        open_table({ing: len(targets) for ing, targets in cells.items()})
        for ing, targets in cells.items():
            place(ing, targets)
        got = result()
        print(f"craft {name} ->", json.dumps(got))
        observed[name] = got
        if not got or got.get("item") != result_id or got.get("count") != want_count:
            failures.append(f"{name}: expected {want_count} {result_id}, got {got}")
            run("close")
            wait(2)
            continue
        if name == "glass_dark_ethereal_from_ethereal" and shot_dir:
            run("screenshot", str(shot_dir / "recipes-dark-ethereal.png"))
        run("click-slot", "200")
        wait(3)
        left = Counter(grid_items())
        want_left = remainders_of(cells)
        if left != want_left:
            failures.append(
                f"{name}: the grid held {dict(left)} after taking the result, "
                f"expected the remainder {dict(want_left)}"
            )
        run("click-slot", "9")
        wait(3)
        run("close")
        wait(3)
        counts = run("inventory").get("counts", {})
        made = counts.get(result_id, 0)
        if made < want_count:
            failures.append(f"{name}: crafted stack reached the inventory as {made}, not {want_count}")
        for ing in cells:
            if counts.get(ing, 0) != 0:
                failures.append(f"{name}: ingredient {ing} left {counts[ing]} unconsumed")
        crafted.append(name)

    # The control: eight glass around one stick must stay empty.
    open_table({"minecraft:glass": 8, "minecraft:stick": 1})
    place("minecraft:glass", [str(slot) for slot in [100, 101, 102, 103, 105, 106, 107, 108]])
    place("minecraft:stick", ["104"])
    control = result()
    print("stick control ->", json.dumps(control))
    if selftest == "recipes":
        run("close")
        wait(2)
        got = observed.get("glass_dark_ethereal_from_ethereal") or {}
        if got.get("count") == 1:
            print("SELFTEST recipes: the amethyst conversion crafted one as the inverted assertion claims")
        else:
            raise SystemExit(
                "FAIL: SELFTEST recipes (selftest: must fail): the amethyst conversion crafted "
                f"{got.get('count')}, not the one the inverted assertion claims; the inverted "
                "assertion did not observe its false premise"
            )
    elif control is not None:
        failures.append(f"stick control crafted {control['item']}")

    run("close")
    wait(3)
    print(f"crafted {len(crafted)}/{len(ORACLE)} cube recipes")
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
