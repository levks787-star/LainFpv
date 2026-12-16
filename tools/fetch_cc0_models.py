#!/usr/bin/env python3
"""Download a small CC0 glTF 1K prop set from Poly Haven into game/assets/props.

Quaternius and Kenney meshes are already stored under game/assets/cc0/.
This script only fills the photogrammetry props the maps place by slug.
"""

import json
import os
import urllib.request

ROOT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "props")
SLUGS = [
    "fern_02",
    "shrub_03",
    "plastic_crate_01",
    "plastic_crate_02",
    "cardboard_box_01",
    "cement_bag",
    "trashbag",
    "can_rusted",
    "plastic_bottle_gallon",
    "modular_industrial_pipes_01",
    "concrete_road_barrier_02",
    "ladder_sectioned_01",
    "dry_branches_medium_01",
    "tree_stump_01",
    "wooden_barrels_01",
    "spray_paint_bottles",
    "oil_tin",
    "metal_trash_can",
    "hand_truck",
    "modular_electric_cables",
]
CAP = 8 * 1024 * 1024
UA = "YardFPV/1.0"


def get(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def files_for(slug: str) -> dict:
    data = json.loads(get(f"https://api.polyhaven.com/files/{slug}"))
    block = data["gltf"]["1k"]["gltf"]
    include = dict(block.get("include", {}))
    include[f"{slug}_1k.gltf"] = {"url": block["url"], "size": block["size"]}
    # The gltf on disk must be named {slug}_1k.gltf. The remote file is {slug}_1k.gltf already.
    return include


def main() -> None:
    os.makedirs(ROOT, exist_ok=True)
    total = 0
    for slug in SLUGS:
        try:
            include = files_for(slug)
        except Exception as exc:
            print("skip", slug, exc)
            continue
        size = sum(int(item["size"]) for item in include.values())
        if size > CAP:
            print("skip large", slug, round(size / 1024 / 1024, 2))
            continue
        folder = os.path.join(ROOT, slug)
        os.makedirs(folder, exist_ok=True)
        # Remote gltf is named {slug}_1k.gltf inside include after the rename above.
        # Included paths are relative (textures/..., bin, and the gltf itself).
        for rel, item in include.items():
            rel_name = rel
            if rel_name.endswith(".gltf") and "/" not in rel_name:
                rel_name = f"{slug}_1k.gltf"
            dest = os.path.join(folder, rel_name)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            if os.path.exists(dest) and os.path.getsize(dest) > 1000:
                continue
            print("get", slug, rel_name)
            blob = get(item["url"])
            with open(dest, "wb") as handle:
                handle.write(blob)
            total += len(blob)
        print("ok", slug, round(size / 1024 / 1024, 2), "MB")
    print("downloaded MB", round(total / 1024 / 1024, 2))


if __name__ == "__main__":
    main()
