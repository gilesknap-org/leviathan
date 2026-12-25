"""Render deep/game/core/script.json to audio/voice/<id>.ogg.

  python make.py KEYFILE [--takes 2] [--only id,id] [--raw DIR]

Raw takes are cached, so rerunning costs nothing. Every take is transcribed
locally and the closest to the script (then the more expressive) one is kept.
"""
import argparse, difflib, json, os, re, subprocess, sys, time, urllib.error, urllib.request
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent / "game"
OUT = GAME / "audio" / "voice"
MODEL = "eleven_v4"
LIBRARY = {"Soren": "9WZFDK3DXlDJN2K2Wnjo"}  # public voices, by id; the rest are the standard set
CAST = {  # voice name prefix, stability, treatment
    "marlow": ("Soren", .45, "clean"),  # calm, reads as neither man nor woman; Giles's choice
    "tully": ("George", .55, "robot"),
    "iri": ("Sarah", .45, "tape"),
    "call": ("Sarah", .35, "call"),
    "halden": ("Jessica", .5, "tannoy"),
    "dunmore": ("Callum", .4, "tape"),
    "olwen": ("Alice", .45, "clean"),
    "kit": ("Laura", .4, "clean"),
    "lamb": ("Daniel", .5, "clean"),
    "dobbs": ("Bill", .45, "clean"),
    "anselm": ("Brian", .45, "clean"),
}
# Said before every line of theirs, as direction.
MANNER = {
    "olwen": "[brisk, warm underneath]", "kit": "[eager, very sure of it]", "lamb": "[prim, polite, a little anxious]",
    "dobbs": "[gentle elderly Englishman, unhurried]", "anselm": "[very soft-spoken, shy]",
}
SPEED = {"dobbs": .92, "anselm": .92, "iri": .9, "tully": .95, "call": .85}
FX = {
    "clean": "acompressor=threshold=-20dB:ratio=3:attack=5:release=120:makeup=2",
    # A quiet ring-modulated double and a small speaker cone.
    "robot": "asplit=3[a][b][c];[b]aeval='val(0)*sin(2*PI*62*t)':c=same,volume=0.42[b2];"
             "[c]adelay=17,highpass=f=900,volume=0.25[c2];[a][b2][c2]amix=inputs=3:normalize=0,"
             "highpass=f=140,lowpass=f=6800,equalizer=f=1500:t=q:w=1.2:g=3,acompressor=threshold=-20dB:ratio=4:makeup=2",
    "tape": "highpass=f=230,lowpass=f=4300,vibrato=f=4.5:d=0.035,acompressor=threshold=-22dB:ratio=5:makeup=3,"
            "aecho=0.9:0.35:23:0.12",
    # Something large repeating a small voice: slower, a low octave beneath, a cave around it.
    "call": "atempo=0.86,asplit=2[a][b];[b]asetrate=44100*0.5,aresample=44100,atempo=2,lowpass=f=700,volume=0.75[b2];"
            "[a]highpass=f=260,lowpass=f=3600,tremolo=f=0.7:d=0.25[a2];[a2][b2]amix=inputs=2:normalize=0,"
            "aecho=0.8:0.6:190|430|910:0.32|0.22|0.13",
    "tannoy": "highpass=f=420,lowpass=f=3300,acompressor=threshold=-24dB:ratio=8:makeup=5,aecho=0.85:0.5:95|210:0.3|0.18",
}


def lines():
    s = json.loads((GAME / "core/script.json").read_text())
    for k, v in s["direct"].items():
        yield k, v
    for scene in s["cutscenes"].values():
        for v in scene:
            yield v["id"], v
    yield from s["recordings"].items()
    for stages in s["chatter"].values():
        for talks in stages.values():
            for talk in talks:
                for v in talk:
                    yield v["id"], v


def call(key, path, body=None):
    req = urllib.request.Request("https://api.elevenlabs.io/v1/" + path, headers={
        "xi-api-key": key, "User-Agent": "tts-client/1.0", "Content-Type": "application/json"},
        data=json.dumps(body).encode() if body else None)
    for attempt in range(5):
        try:
            return urllib.request.urlopen(req, timeout=90).read()
        except urllib.error.HTTPError as e:
            text = e.read()[:300].decode(errors="replace")
            if e.code == 429 or e.code >= 500:
                time.sleep(4 * (attempt + 1))
                continue
            sys.exit(f"{path}: HTTP {e.code} {text}")
    sys.exit("gave up on " + path)


def spoken(line):
    """What the voice is given: its own direction, or the character's usual manner."""
    if "do" in line:
        return line["do"]
    return f"{MANNER.get(line['who'], '')} {line['text']}".strip()


def words(t):
    return re.findall(r"[a-z0-9']+", t.lower().replace("’", "'"))


def ff(*args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-y", *args], capture_output=True, text=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("key"); p.add_argument("--takes", type=int, default=2)
    p.add_argument("--only"); p.add_argument("--raw", default=str(Path.home() / ".cache/voice-takes"))
    a = p.parse_args()
    key = Path(a.key).read_text().strip()
    raw = Path(a.raw); raw.mkdir(parents=True, exist_ok=True); OUT.mkdir(parents=True, exist_ok=True)
    voices = {v["name"].split(" ")[0]: v["voice_id"] for v in json.loads(call(key, "voices"))["voices"]} | LIBRARY
    from faster_whisper import WhisperModel
    asr = WhisperModel("base.en", device="cpu", compute_type="int8", cpu_threads=4)
    only = set(a.only.split(",")) if a.only else None
    report = {}
    for id_, line in lines():
        if only and id_ not in only:
            continue
        name, stability, fx = CAST[line["who"]]
        best = None
        for take in range(a.takes):
            pace = line.get("speed", SPEED.get(line["who"], 1.0))
            mp3 = raw / f"{id_}_{name}_{pace}_{take}.mp3"
            if not mp3.exists():
                mp3.write_bytes(call(key, f"text-to-speech/{voices[name]}?output_format=mp3_44100_128", {
                    "text": spoken(line), "model_id": MODEL, "seed": 1000 + take,
                    "voice_settings": {"stability": stability, "similarity_boost": .8, "speed": pace}}))
            # Decode here: some PyAV builds do not match faster-whisper.
            pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", str(mp3), "-f", "f32le", "-ac", "1", "-ar", "16000", "-"],
                                 capture_output=True).stdout
            heard = " ".join(s.text for s in asr.transcribe(np.frombuffer(pcm, np.float32), language="en")[0])
            match = difflib.SequenceMatcher(None, words(line["text"]), words(heard)).ratio()
            if best is None or match > best[0] + .02:
                best = (match, take, mp3, heard.strip())
        wav = raw / f"{id_}.wav"
        trim = "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.04,areverse," \
               "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.12,areverse"
        tail = ",apad=pad_dur=1.2" if fx in ("call", "tannoy") else ""
        r = ff("-i", str(best[2]), "-filter_complex",
               f"[0:a]aresample=44100,{trim}{tail}[t];[t]{FX[fx]},loudnorm=I=-18:TP=-1.5:LRA=9,aresample=44100[o]",
               "-map", "[o]", "-ac", "1", str(wav))
        if r.returncode:
            sys.exit(r.stderr[-800:])
        ff("-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", "-metadata", "comment=AI-generated voice", str(OUT / f"{id_}.ogg"))
        dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                                    str(OUT / f"{id_}.ogg")], capture_output=True, text=True).stdout)
        report[id_] = {"match": round(best[0], 2), "take": best[1], "seconds": round(dur, 2), "heard": best[3]}
        flag = "" if best[0] > .85 else "   <<< CHECK"
        print(f"{id_:12} {best[0]:.2f} {dur:5.2f}s  {best[3][:90]}{flag}", flush=True)
    (raw / f"report-{os.getpid()}.json").write_text(json.dumps(report, indent=1))
    if report:
        subprocess.run([sys.executable, str(HERE / "lips.py"), *report], check=True)  # mouths for the new takes


main()
