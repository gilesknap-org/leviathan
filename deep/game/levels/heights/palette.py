"""Colours and materials of the Heights. `python palette.py` writes materials/*.tres; meshes name them through M()."""
from pathlib import Path

HERE = Path(__file__).resolve().parent
RES = "res://levels/heights/"
# Enamel, plaster, cloth: colour, then uniforms of shaders/seaside.gdshader. pattern: 0 plain, 1 checks, 2 boards, 3 grass, 4 sand, 5 tiles, 6 carpet
PAINT = {
    "white": ["fffaf0", {}], "cream": ["fff0c8", {}], "butter": ["ffd23f", {}], "lemon": ["fff06a", {}], "orange": ["ff8420", {}],
    "coral": ["ff5f4e", {}], "red": ["e2231f", {}], "pink": ["ff86b4", {}], "rose": ["ffb9cf", {}], "lilac": ["a883ec", {}],
    "sky": ["58bdf2", {}], "blue": ["1f6fd0", {}], "navy": ["1c3b7c", {}], "mint": ["86e3bd", {}], "jade": ["18ab86", {}],
    "green": ["4a9c50", {}], "grey": ["b9bcc0", {}], "steel": ["8b939c", dict(roughness=0.35, metallic=0.7)], "brass": ["e0a83a", dict(roughness=0.25, metallic=0.9)],
    "gold": ["ffc93c", dict(roughness=0.22, metallic=0.6)], "black": ["17141c", {}], "plum": ["3a1650", {}], "ink": ["1b1236", {}],
    "timber": ["d79a5b", dict(pattern=2, second="bf7f45", scale=5.0, axis=0)], "deck": ["e8bd86", dict(pattern=2, second="c99257", scale=4.6, axis=0, roughness=0.75)],
    "deck_z": ["e8bd86", dict(pattern=2, second="c99257", scale=4.6, axis=1, roughness=0.75)], "paving": ["ffe9c2", dict(pattern=1, second="ffb59a", scale=0.5, roughness=0.7)],
    "terrace": ["fff6df", dict(pattern=1, second="8fdcc6", scale=0.8, roughness=0.6)], "tiles": ["ffffff", dict(pattern=1, second="ff7f9f", scale=1.6, roughness=0.2)],
    "chequer": ["fff3d8", dict(pattern=1, second="20262e", scale=1.25, roughness=0.25)], "grass": ["6f9c4e", dict(pattern=3, second="a8bc62", roughness=0.98)],
    "felt": ["3d8f56", dict(pattern=6, second="57a167", roughness=0.98)], "felt_blue": ["4a86b8", dict(pattern=6, second="6a9fc4", roughness=0.98)], "felt_red": ["c8604c", dict(pattern=6, second="d8806a", roughness=0.98)],
    "sand": ["ffdf95", dict(pattern=4, second="f2bf66", roughness=0.95)], "carpet": ["7c1fa0", dict(pattern=5, second="ff3d9a", scale=1.1, roughness=0.95)], "brick": ["ff7f5c", dict(pattern=7, second="ffe3c4", scale=3.0, roughness=0.8)],
    "rock_paint": ["c98cff", dict(pattern=4, second="8f56d8", roughness=0.85)], "lava_rock": ["b0382a", dict(pattern=4, second="6e1d1d", roughness=0.85)], "hill": ["ffb45a", dict(pattern=4, second="e98a35", roughness=0.85)],
    "rope": ["d9b77a", dict(roughness=0.95)], "rubber": ["26262c", dict(roughness=0.8)], "web": ["efe6d2", dict(roughness=0.5, fade=0.0)], "plaster": ["f6ead2", dict(roughness=0.95)], "back": ["6d5a45", dict(pattern=2, second="59482f", scale=3.0, roughness=0.95)],
}
# Lights: colour, energy
GLOW = {"bulb": ["ffd98a", 5.0], "bulb_off": ["e8dcc0", 0.0], "neon_pink": ["ff2f92", 5.0], "neon_blue": ["2fb8ff", 5.0], "neon_green": ["41ff7a", 4.5], "neon_yellow": ["ffd22e", 5.0], "neon_red": ["ff3322", 5.0],
    "screen_glow": ["9fe8ff", 1.6], "lava": ["ff6a14", 4.0], "window": ["ffd27a", 1.6], "sun": ["fff2b0", 7.0]}


def M(name):
    return "../../levels/heights/materials/" + name


def worn(h):
    """Two summers of lamp-sun and salt air: nothing here is as bright as it was painted. Names above keep the paint-tin colour."""
    c = rgb(h); grey = 0.3 * c[0] + 0.55 * c[1] + 0.15 * c[2]
    c = [grey + (v - grey) * 0.74 for v in c]; top = max(c)
    k = (top if top < 0.45 else 0.45 + (top - 0.45) * 0.74) / max(top, 1e-6)
    return "".join("%02x" % round(255 * min(max(v * k * w, 0), 1)) for v, w in zip(c, (1.0, 0.985, 0.95)))


def rgb(h, linear=False):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c] if linear else c


def tres(shader, params, textures=()):
    out = [f'[gd_resource type="ShaderMaterial" load_steps={2 + len(textures)} format=3]', "", f'[ext_resource type="Shader" path="{shader}" id="1"]']
    out += [f'[ext_resource type="Texture2D" path="{p}" id="{i + 2}"]' for i, (_, p) in enumerate(textures)]
    out += ["", "[resource]", "render_priority = 0", 'shader = ExtResource("1")']
    for k, v in params.items():
        out.append(f"shader_parameter/{k} = " + ("Color(%.4f, %.4f, %.4f, 1)" % tuple(rgb(v)) if isinstance(v, str) else str(v)))
    out += [f'shader_parameter/{k} = ExtResource("{i + 2}")' for i, (k, _) in enumerate(textures)]
    return "\n".join(out) + "\n"


def write():
    d = HERE / "materials"; d.mkdir(exist_ok=True)
    noise = ("noise", "res://world/textures/noise/noise.webp")
    for name, (tint, more) in PAINT.items():
        (d / f"{name}.tres").write_text(tres(RES + "shaders/seaside.gdshader", dict(tint=worn(tint)) | more | ({"second": worn(more["second"])} if "second" in more else {}), [noise]))
    for name, (tint, energy) in GLOW.items():
        (d / f"{name}.tres").write_text(tres(RES + "shaders/glow.gdshader", dict(tint=tint, energy=energy)))
    (d / "dome.tres").write_text(tres(RES + "shaders/painted_sky.gdshader", {}, [noise]))
    for atlas in ("fascias", "signs", "posters", "stalls"):
        (d / f"{atlas}.tres").write_text(tres(RES + "shaders/picture.gdshader", {}, [("picture", RES + f"textures/{atlas}.webp"), noise]))
        (d / f"{atlas}_lit.tres").write_text(tres(RES + "shaders/picture.gdshader", dict(glow=0.55), [("picture", RES + f"textures/{atlas}.webp"), noise]))


if __name__ == "__main__":
    write()
