"""Writes audio/sfx/manifest.json (for code) and docs/AUDIO.md (for people) from the registry and the files on disk."""
import json

import numpy as np
import soundfile as sf

import build
import dsp

build.load()
HEAD = (dsp.HERE / "audio_head.md").read_text()
MUSIC = json.loads((dsp.HERE / "stereo.json").read_text()) if (dsp.HERE / "stereo.json").exists() else {}
GROUPS = [("Weapons, tools and player", "weapons"), ("Footsteps", "steps"), ("Creatures", "creatures"), ("World, pickups and interface", "world"), ("Biscuit", "biscuit"), ("The Kettle, Halden Heights, Topside and the Garden", "places")]


def main():
    man, out, total = {}, [HEAD], 0
    for title, g in GROUPS:
        rows = []
        for name, d in dsp.SFX.items():
            files = sorted((dsp.GAME / "sfx").glob(f"{name}_[0-9]*.ogg"))
            if d["group"] != g or not files:
                continue
            xs = [sf.read(f)[0] for f in files]
            loud = float(np.mean([dsp.loud(x) for x in xs]))
            secs = [len(x) / dsp.SR for x in xs]
            man[name] = {"variants": len(files), "loop": d["loop"], "distance": d["dist"], "volume_db": d["vol"], "loudness": round(loud, 1), "seconds": round(max(secs), 2)}
            length = f"{min(secs):.1f}" if max(secs) - min(secs) < .15 else f"{min(secs):.1f} to {max(secs):.1f}"
            rows.append(f"| `{name}` | {len(files)} | {length} | {loud:.1f} | {'loop' if d['loop'] else ''} | {d['dist'] or 'not positional'} | {d['vol']:+d} | {d['note']} |")
        out += [f"\n## {title}\n", "| Name | Variants | Seconds | Loudness | Loop | Distance, m | Play at, dB | Notes |", "| --- | --- | --- | --- | --- | --- | --- | --- |", *rows]
    for title, folder in (("Ambience", "sfx"), ("Music", "music")):
        rows = []
        for name, d in MUSIC.items():
            f = dsp.GAME / folder / (f"{name}_1.ogg" if folder == "sfx" else f"{name}.ogg")
            if d["folder"] != folder or not f.exists():
                continue
            x = sf.read(f)[0]
            man[name] = {"variants": 1, "loop": d["loop"], "distance": 0, "volume_db": 0, "loudness": round(float(dsp.lufs(x)), 1), "seconds": round(len(x) / dsp.SR, 3), **({"bpm": d["bpm"], "beats_per_bar": d["beats"]} if d.get("bpm") else {})}
            rows.append(f"| `{name}` | {len(x) / dsp.SR:.1f} | {dsp.lufs(x):.1f} | {'loop' if d['loop'] else ''} | {d.get('tempo', '')} | {d['note']} |")
        if rows:
            out += [f"\n## {title}\n", "| Name | Seconds | LUFS | Loop | Tempo | Notes |", "| --- | --- | --- | --- | --- | --- |", *rows]
    (dsp.GAME / "sfx" / "manifest.json").write_text(json.dumps(man, indent=1) + "\n")
    (dsp.HERE.parents[1] / "docs" / "AUDIO.md").write_text("\n".join(out) + "\n")
    print(len(man), "names,", sum(f.stat().st_size for f in dsp.GAME.rglob("*.ogg")) / 1e6, "MB")


main()
