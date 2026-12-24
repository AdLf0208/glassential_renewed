#!/usr/bin/env python3
"""Add the per-entity collision overrides to the carried block declarations.

Upstream answers `getCollisionShape` per entity on several carried classes
(Glassential Renewed, `1.21.1-neoforge`):

- `EtherealGlassBlock(collidePlayers=false)` and `ClearFluidFakeGlassBlock`:
  a player passes, every other entity collides;
- `EtherealGlassBlock(collidePlayers=true)`: every entity but a player passes;
- `GhostGlassBlock` and `GravityGlassBlock`: every entity passes (gravity keeps
  its full outline for queries without an entity).

Horizon's content schema expresses that as `collision_context_shapes` on the
block declaration, keyed by `ShapeEntityKind` (`item`, `player`, `living`,
`other`): an omitted class keeps the ordinary shape. This step writes exactly
the passing classes with an empty shape table.

Run it **after** gen_content.py, gen_shapes.py and gen_oneway.py: gen_content
recreates `data/`, so a declaration written earlier would be lost.

Usage:
    python3 tools/gen_collision.py [--out DIR]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

# The classes that pass, per rule (the content schema's keys, in its order).
PASSES = {
    "players": ["player"],
    "non_players": ["item", "living", "other"],
    "everyone": ["item", "player", "living", "other"],
}

# Every carried block whose upstream class answers collision per entity, and
# the rule its class applies (GlassentialBlocks.java registrations).
RULES = {
    # Cubes.
    "glass_dark_ethereal": "players",
    "glass_dark_ethereal_reverse": "non_players",
    "glass_ethereal": "players",
    "glass_ethereal_reverse": "non_players",
    "glass_ghostly": "everyone",
    "clear_fluid_fake_glass": "players",
    "gravity_glass": "everyone",
    # Panes.
    "glass_dark_ethereal_pane": "players",
    "glass_dark_ethereal_reverse_pane": "non_players",
    "glass_ethereal_pane": "players",
    "glass_ethereal_reverse_pane": "non_players",
    "glass_ghostly_pane": "everyone",
    # Doors.
    "dark_ethereal_door": "players",
    "dark_ethereal_reverse_door": "non_players",
    "ethereal_door": "players",
    "ethereal_reverse_door": "non_players",
    "ghostly_door": "everyone",
    # Trapdoors.
    "dark_ethereal_trapdoor": "players",
    "dark_ethereal_reverse_trapdoor": "non_players",
    "ethereal_trapdoor": "players",
    "ethereal_reverse_trapdoor": "non_players",
    "ghostly_trapdoor": "everyone",
}


def collision(rule: str) -> dict:
    """The `collision_context_shapes` value for a rule: the passing classes, empty."""
    return {kind: {"default": []} for kind in PASSES[rule]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    root = args.out / "data/glassential/horizon/block"
    written = 0
    for block_id, rule in RULES.items():
        path = root / f"{block_id}.json"
        if not path.is_file():
            raise SystemExit(f"no declaration for {block_id}: {path}")
        declaration = json.loads(path.read_text())
        want = collision(rule)
        if declaration.get("collision_context_shapes") == want:
            continue
        declaration["collision_context_shapes"] = want
        path.write_text(json.dumps(declaration, indent=2) + "\n")
        written += 1
    print(f"{len(RULES)} blocks carry a per-entity collision, {written} declaration(s) written")


if __name__ == "__main__":
    main()
