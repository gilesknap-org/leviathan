"""Scanned CC0 surfaces and models from Poly Haven for the station and its shore. List and licences: deep/docs/ASSETS.md.

  scans.py fetch             download into SCANS (default ~/.cache/lev_art/dl), one folder per asset, and read the licence off each asset's own page
  scans.py textures          pack into game/world/textures/scan_<name>/{albedo,nrh}.webp, and scan_wear/wear.webp
  scans.py models            Blender: compose kit pieces into game/models/scans/<piece>.glb, and their pictures into textures/prop_<asset>
Afterwards: build.sh textures, build.sh materials, build.sh scans.
"""
import concurrent.futures as cf
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"
OUT = GAME / "world/textures"
SCANS = Path(os.environ.get("SCANS", Path.home() / ".cache/lev_art/dl"))
# ours: (asset, size, mean colour the albedo is brought to or None, how much of its own colour it keeps, gain on the normals)
SURFACES = {
    "cliff": ("marble_cliff_05", 2048, "7d7a74", 0.55, 1.0),
    "rock": ("rock_face_03", 2048, "7d7469", 0.6, 1.0),
    "stone": ("seaside_rock", 1024, "808080", 0.5, 1.0),
    "pebbles": ("ganges_river_pebbles", 2048, "77726a", 0.8, 1.0),
    "sand": ("damp_beach_sand_02", 1024, "7a7368", 0.8, 1.0),
    "cast": ("concrete_wall_007", 2048, "8c8982", 0.7, 1.0),
    "slab": ("dirty_concrete", 2048, "86817a", 0.8, 1.0),
    "enamel": ("green_metal_rust", 1024, "808080", 0.0, 1.0),
    "scuffed": ("concrete_floor_worn_001", 1024, "808080", 0.0, 1.0),
    "rust": ("rust_coarse_01", 1024, "6b4430", 1.0, 1.0),
    "lino": ("linoleum_brown", 1024, "808080", 0.35, 1.0),
    "timber": ("wood_table_worn", 1024, "80705c", 0.6, 1.0),
    "painted_boards": ("blue_painted_planks", 1024, "4d6a7a", 1.0, 1.0),
}
WEAR = ("rusty_metal_04", "dirty_concrete", "concrete_floor_worn_001")
MODELS = ("namaqualand_boulder_03 namaqualand_boulder_04 namaqualand_boulder_05 namaqualand_boulder_06 boulder_01 modular_wooden_pier metal_office_desk worn_metal_rack SchoolChair_01 "
          "wooden_crate_01 wooden_military_crate old_military_crate barrel_03 metal_toolbox rubber_boots vintage_suitcase cardboard_box_01 metal_jerrycan metal_stool_03").split()

CLIFFS = "coastal_cliff_02 namaqualand_cliff_01 namaqualand_cliff_02 rock_face_01 rock_face_02".split()  # seen large: pictures at 2k


def get(url):
    for k in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-fetch/1.0"}), timeout=60).read()
        except Exception as e:
            err = e
            time.sleep(1 + k)
    raise err


def fetch_one(kind, name):
    page = get(f"https://polyhaven.com/a/{name}").decode("utf8", "replace")
    if "creativecommons.org/publicdomain/zero/1.0" not in page:
        raise SystemExit(f"{name}: its page does not say CC0")
    files, to, todo = json.loads(get(f"https://api.polyhaven.com/files/{name}")), SCANS / name, []
    if kind == "surface":
        for key, out in (("Diffuse", "diff"), ("nor_gl", "nor"), ("Rough", "rough"), ("Displacement", "disp")):
            todo.append((files[key]["2k"]["jpg"]["url"], to / f"{out}.jpg"))
    else:
        g = next(iter(files["gltf"]["2k" if name in CLIFFS else "1k"].values()))
        todo = [(g["url"], to / "model.gltf")] + [(v["url"], to / p) for p, v in g["include"].items() if ".." not in p]
    for url, path in todo:
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists():
            path.write_bytes(get(url))


def fetch():
    jobs = [("surface", s) for s in {v[0] for v in SURFACES.values()} | set(WEAR)] + [("model", m) for m in MODELS + CLIFFS]
    with cf.ThreadPoolExecutor(8) as ex:
        list(ex.map(lambda j: fetch_one(*j), jobs))
    print(len(jobs), "assets, all CC0 on their own pages")


def textures(only=()):
    import numpy as np
    from PIL import Image
    from scipy import ndimage as nd
    load = lambda a, f, size, mode: np.asarray(Image.open(SCANS / a / f"{f}.jpg").convert(mode).resize((size, size), Image.LANCZOS)).astype(np.float32) / 255
    lin, srgb = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4), lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 0) ** (1 / 2.4) - .055)
    save = lambda a, path, q: (path.parent.mkdir(exist_ok=True), Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(path, quality=q, exact=True))
    # Packed maps lose their edges to chroma subsampling, so they are stored without loss, on fewer levels
    pack = lambda a, path, step=4: (path.parent.mkdir(exist_ok=True), Image.fromarray(np.clip(np.round(a * 255 / step) * step, 0, 255).astype(np.uint8)).save(path, lossless=True, quality=60, method=4, exact=True))
    blur = lambda a, s: nd.gaussian_filter(a, s, mode="wrap")
    rank = lambda a: (np.argsort(np.argsort(a.ravel())) / a.size).reshape(a.shape).astype(np.float32)  # every threshold then takes a known share

    def surface(name):
        asset, size, mean, keep, gain = SURFACES[name]
        c = lin(load(asset, "diff", size, "RGB"))
        grey = c.mean(2, keepdims=True)
        c = grey * (1 - keep) + c * keep
        # Broad stains repeat visibly, so they come from the wear map instead: flatten what is wider than a sixth of the tile
        low = np.dstack([blur(c[..., i], size / 6) for i in range(3)])
        c = c / np.maximum(low, .003) * c.mean((0, 1)) * .75 + c * .25
        want = lin(np.array([int(mean[i:i + 2], 16) / 255 for i in (0, 2, 4)]))
        c = c / c.mean((0, 1)) * want
        n, r, h = load(asset, "nor", size, "RGB"), load(asset, "rough", size, "L"), load(asset, "disp", size, "L")
        lo, hi = np.percentile(h, (1, 99))
        save(srgb(c), OUT / f"scan_{name}/albedo.webp", 88)
        pack(np.dstack([(n[..., :2] - .5) * gain + .5, r[..., None], np.clip((h - lo) / max(hi - lo, .02), 0, 1)[..., None]]), OUT / f"scan_{name}/nrh.webp")
        print(name, asset, [p.stat().st_size // 1024 for p in sorted((OUT / f"scan_{name}").glob("*.webp"))], "KB")

    def wear():
        """R where paint goes first (ranked), G stains (ranked), B rust runs that hang from the chips of R, A scratches."""
        size = 2048
        c = lin(load("rusty_metal_04", "diff", size, "RGB"))
        rusty = np.clip((c[..., 0] - c[..., 2]) / (c.mean(2) + .02) * .6, 0, 1)
        inside = nd.distance_transform_edt(np.tile(rusty > .45, (3, 3)))[size:2 * size, size:2 * size]
        outside = nd.distance_transform_edt(np.tile(rusty <= .45, (3, 3)))[size:2 * size, size:2 * size]
        # Real chip outlines at every threshold: distance to the edge, broken up by the scan itself, kept away from one big bald patch
        field = np.clip(inside, 0, 40) / 40 - np.clip(outside, 0, 60) / 60 + .35 * rusty
        field = field - .8 * blur(field, 220)
        chips = rank(field)
        stain = 1 - load("dirty_concrete", "diff", size, "L")
        stain = rank(stain - .5 * blur(stain, 300))
        run, a = np.zeros((size, size), np.float32), np.clip((chips - .965) * 40, 0, 1)
        wide = blur(np.random.default_rng(3).random((size, size)).astype(np.float32), (90, 3))
        wide = rank(wide)
        for y in range(2 * size):  # down the picture, twice round so it tiles
            i = y % size
            prev = run[i - 1]
            run[i] = np.maximum(a[i], (prev * .6 + .2 * np.roll(prev, 1) + .2 * np.roll(prev, -1)) * (.985 + .012 * wide[i]))
        s = load("concrete_floor_worn_001", "rough", size, "L")
        s = np.clip((s - blur(s, 12)) * 3 + .5, 0, 1)
        pack(np.dstack([chips, stain, blur(run, 1.2), s]), OUT / "scan_wear/wear.webp", 8)
        print("wear", (OUT / "scan_wear/wear.webp").stat().st_size // 1024, "KB")

    for n in only:
        wear() if n == "wear" else surface(n)


if __name__ == "__main__":
    if sys.argv[1] == "fetch":
        fetch()
    elif sys.argv[1] == "textures":
        names = sys.argv[2:] or [*SURFACES, "wear"]
        with cf.ProcessPoolExecutor(5) as ex:
            list(ex.map(textures, [[n] for n in names]))
    elif sys.argv[1] == "models":
        subprocess.run([HERE.parent / "run.sh", "blender", HERE / "scan_models.py", SCANS, GAME, *sys.argv[2:]], check=True)
