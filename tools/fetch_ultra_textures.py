#!/usr/bin/env python3
"""Download CC0 2K PBR sets (Poly Haven + ambientCG) and recompress them.

Writes game/assets/textures/ultra/*.jpg plus sets.json and manifest.json.
Stops once the kept JPEG total crosses the byte cap.
"""
import io
import json
import os
import sys
import zipfile
from urllib.request import Request, urlopen

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "game", "assets", "textures", "ultra")
UA = "YardFPV/1.0"
CAP = 135 * 1024 * 1024
QUALITY = {"diff": 72, "nor": 78, "rough": 62, "disp": 64}

# Priority order. One of each category lands before the extras.
QUEUE = [
    ("ph", "asphalt_02", "asphalt"),
    ("ph", "concrete_floor_damaged_01", "concrete"),
    ("ph", "peeling_painted_wall", "plaster"),
    ("ph", "brick_wall_02", "brick"),
    ("ph", "rusty_metal_02", "metal"),
    ("ph", "wood_floor_worn", "wood"),
    ("ph", "forrest_ground_01", "soil"),
    ("ph", "gravel_ground_01", "gravel"),
    ("ph", "coast_sand_01", "sand"),
    ("ph", "brown_mud", "mud"),
    ("ph", "withered_grass", "grass"),
    ("ph", "mossy_rock", "moss"),
    ("ph", "bark_brown_01", "bark"),
    ("ph", "forest_leaves_02", "litter"),
    ("ph", "rocks_ground_04", "rock"),
    ("ph", "concrete_tiles", "tiles"),
    ("ac", "Asphalt001", "asphalt"),
    ("ac", "Concrete034", "concrete"),
    ("ac", "Plaster001", "plaster"),
    ("ac", "Bricks076", "brick"),
    ("ac", "Metal034", "metal"),
    ("ac", "Wood066", "wood"),
    ("ac", "Ground037", "soil"),
    ("ac", "Gravel020", "gravel"),
    ("ac", "Sand008", "sand"),
    ("ac", "Ground048", "mud"),
    ("ac", "Grass004", "grass"),
    ("ac", "Moss001", "moss"),
    ("ac", "Bark001", "bark"),
    ("ac", "Leaves001", "litter"),
    ("ac", "Rock035", "rock"),
    ("ac", "Tiles074", "tiles"),
    ("ph", "asphalt_04", "asphalt"),
    ("ph", "worn_asphalt", "asphalt"),
    ("ph", "asphalt_pit_lane", "asphalt"),
    ("ph", "asphalt_05", "asphalt"),
    ("ph", "concrete_floor_worn_001", "concrete"),
    ("ph", "worn_concrete_floor", "concrete"),
    ("ph", "concrete_wall_001", "concrete"),
    ("ph", "cracked_concrete_wall", "concrete"),
    ("ph", "painted_plaster_wall", "plaster"),
    ("ph", "worn_mossy_plasterwall", "plaster"),
    ("ph", "worn_brick_wall", "brick"),
    ("ph", "mossy_brick", "brick"),
    ("ph", "brick_wall_04", "brick"),
    ("ph", "rusty_metal_04", "metal"),
    ("ph", "rusty_painted_metal", "metal"),
    ("ph", "corrugated_iron", "metal"),
    ("ph", "metal_plate", "metal"),
    ("ph", "brown_planks_05", "wood"),
    ("ph", "bark_willow", "bark"),
    ("ph", "forest_ground_04", "soil"),
    ("ph", "brown_mud_leaves_01", "soil"),
    ("ph", "stony_dirt_path", "soil"),
    ("ph", "gravel_road", "gravel"),
    ("ph", "sandy_gravel", "gravel"),
    ("ph", "rocky_gravel", "gravel"),
    ("ph", "sand_01", "sand"),
    ("ph", "sand_02", "sand"),
    ("ph", "brown_mud_dry", "mud"),
    ("ph", "red_dirt_mud_01", "mud"),
    ("ph", "forest_leaves_03", "litter"),
    ("ph", "forest_leaves_04", "litter"),
    ("ph", "lichen_rock", "rock"),
    ("ph", "moss_wood", "moss"),
    ("ph", "rocky_trail", "rock"),
    ("ph", "clay_roof_tiles", "tiles"),
    ("ph", "dirty_tiles", "tiles"),
    ("ac", "Asphalt017", "asphalt"),
    ("ac", "Concrete042", "concrete"),
    ("ac", "Bricks097", "brick"),
    ("ac", "Metal032", "metal"),
    ("ac", "Wood048", "wood"),
    ("ac", "Gravel025", "gravel"),
    ("ac", "Moss004", "moss"),
    ("ac", "Tiles107", "tiles"),
    ("ac", "Rock023", "rock"),
    ("ac", "Ground080", "soil"),
]


def fetch(url: str) -> bytes:
    req = Request(url, headers={"User-Agent": UA})
    with urlopen(req, timeout=120) as resp:
        return resp.read()


def save_jpeg(raw: bytes, dest: str, quality: int) -> int:
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    if max(im.size) > 2048:
        im.thumbnail((2048, 2048), Image.Resampling.LANCZOS)
    im.save(dest, "JPEG", quality=quality, optimize=True)
    return os.path.getsize(dest)


def ph_maps(slug: str) -> dict:
    data = json.loads(fetch(f"https://api.polyhaven.com/files/{slug}"))
    keys = {"Diffuse": "diff", "nor_gl": "nor", "Rough": "rough", "Displacement": "disp"}
    out = {}
    for src, name in keys.items():
        node = data.get(src, {}).get("2k", {})
        if "jpg" not in node:
            continue
        out[name] = fetch(node["jpg"]["url"])
    return out


def _pick(names: list, needles: list, reject: list) -> str | None:
    for name in names:
        low = name.lower()
        if not low.endswith((".jpg", ".jpeg")):
            continue
        if any(r in low for r in reject):
            continue
        if any(n in low for n in needles):
            return name
    return None


def ac_maps(slug: str) -> dict:
    raw = fetch(f"https://ambientcg.com/get?file={slug}_2K-JPG.zip")
    if raw[:2] != b"PK":
        raise RuntimeError("not a zip")
    zf = zipfile.ZipFile(io.BytesIO(raw))
    names = zf.namelist()
    wanted = {
        "diff": _pick(names, ["color", "albedo", "diffuse"], ["rough", "normal", "ao", "disp", "height", "metal", "opacity"]),
        "nor": _pick(names, ["normalgl", "normaldx", "nor_gl", "normal"], ["rough"]),
        "rough": _pick(names, ["roughness", "rough"], []),
        "disp": _pick(names, ["displacement", "height", "disp"], ["rough"]),
    }
    out = {}
    for key, name in wanted.items():
        if name:
            out[key] = zf.read(name)
    return out


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    sets: dict = {}
    manifest = []
    total = 0
    for source, slug, category in QUEUE:
        if total >= CAP:
            print(f"cap reached at {total / 1e6:.1f} MB")
            break
        stem = f"{source}_{slug}"
        try:
            maps = ph_maps(slug) if source == "ph" else ac_maps(slug)
        except Exception as exc:
            print(f"skip {stem}: {exc}")
            continue
        if "diff" not in maps or "nor" not in maps:
            print(f"skip {stem}: missing color or normal")
            continue
        if "rough" not in maps:
            maps["rough"] = maps["diff"]
        if "disp" not in maps:
            maps["disp"] = maps["rough"]
        added = 0
        for key, raw in maps.items():
            dest = os.path.join(OUT, f"{stem}_{key}.jpg")
            added += save_jpeg(raw, dest, QUALITY[key])
        if total + added > CAP and total > 0:
            for key in maps:
                path = os.path.join(OUT, f"{stem}_{key}.jpg")
                if os.path.exists(path):
                    os.remove(path)
            print(f"cap reached at {total / 1e6:.1f} MB, dropped {stem}")
            break
        total += added
        sets.setdefault(category, []).append(stem)
        page = (
            f"https://polyhaven.com/a/{slug}"
            if source == "ph"
            else f"https://ambientcg.com/view?id={slug}"
        )
        manifest.append(
            {
                "source": "Poly Haven" if source == "ph" else "ambientCG",
                "id": slug,
                "category": category,
                "stem": stem,
                "bytes": added,
                "url": page,
                "license": "CC0",
            }
        )
        print(f"kept {stem} {added / 1e6:.2f} MB  total {total / 1e6:.1f} MB")
        sys.stdout.flush()
    with open(os.path.join(OUT, "sets.json"), "w", encoding="utf-8") as fh:
        json.dump(sets, fh, indent=2)
        fh.write("\n")
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump({"bytes": total, "sets": manifest}, fh, indent=2)
        fh.write("\n")
    print(f"DONE {len(manifest)} sets {total / 1e6:.2f} MB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
