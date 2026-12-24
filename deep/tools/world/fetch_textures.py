"""Fetch CC0 surface scans and pack them: albedo.webp, and nrh.webp with normal x, normal y, roughness, height.

Usage: fetch_textures.py [name...]   (all when none given). Sources are listed in deep/docs/CREDITS.md.
"""
import io
import json
import sys
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game/world/textures"
SETS = {  # folder: (site, asset, size)
    "rock_slate": ("polyhaven", "dark_rock_02", 2048),
    "rock_strata": ("ambientcg", "Rock030", 2048),
    "rock_ground": ("polyhaven", "rocks_ground_02", 2048),
    "rock_rubble": ("polyhaven", "gray_rocks", 1024),
    "concrete": ("ambientcg", "Concrete042A", 2048),
    "paint": ("ambientcg", "PaintedMetal004", 1024),
    "metal": ("ambientcg", "Metal046A", 1024),
    "rust": ("ambientcg", "Rust004", 1024),
    "tread": ("ambientcg", "DiamondPlate006C", 1024),
    "wood": ("ambientcg", "Planks012", 1024),
    "fabric": ("ambientcg", "Fabric030", 1024),
}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-fetch/1.0"}), timeout=120).read()


def image(data, size, mode="RGB"):
    im = Image.open(io.BytesIO(data))
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im).astype(np.float32) / 257).astype(np.uint8))
    return im.convert(mode).resize((size, size), Image.LANCZOS)


def ambientcg(asset, size):
    z = zipfile.ZipFile(io.BytesIO(get(f"https://ambientcg.com/get?file={asset}_2K-JPG.zip")))
    pick = lambda key: next((z.read(n) for n in z.namelist() if n.endswith(f"_{key}.jpg")), None)
    return {"albedo": pick("Color"), "normal": pick("NormalGL"), "rough": pick("Roughness"), "height": pick("Displacement"), "metal": pick("Metalness")}


def polyhaven(asset, size):
    f = json.loads(get(f"https://api.polyhaven.com/files/{asset}"))
    pick = lambda *keys: next((get(f[k]["2k"]["jpg"]["url"]) for k in keys if k in f), None)
    return {"albedo": pick("Diffuse", "diff"), "normal": pick("nor_gl"), "rough": pick("Rough"), "height": pick("Displacement"), "metal": None}


def main():
    for name, (site, asset, size) in SETS.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        maps = globals()[site](asset, size)
        out = OUT / name
        out.mkdir(parents=True, exist_ok=True)
        image(maps["albedo"], size).save(out / "albedo.webp", quality=88)
        n = np.asarray(image(maps["normal"], size))
        # Scratch-through mask matters more than height on painted metal
        last = maps["metal"] if name in ("paint", "tread") and maps["metal"] else maps["height"]
        packed = np.dstack([n[..., 0], n[..., 1], np.asarray(image(maps["rough"], size, "L")), np.asarray(image(last, size, "L")) if last else np.full(n.shape[:2], 128, np.uint8)])
        Image.fromarray(packed.astype(np.uint8), "RGBA").save(out / "nrh.webp", quality=90, exact=True)
        print(name, asset, sorted((p.name, p.stat().st_size // 1024) for p in out.iterdir()))


main()
