"""Work out the mouth for every recorded line, ahead of time: core/script.json and audio/voice/<id>.ogg -> core/lips.json.

  ~/.cache/voice-venv/bin/python tools/voice/lips.py [id ...]     all lines, or just these; run it after make.py

All on this PC. A small speech model finds roughly where each word lies; within that, the sounds the spelling asks for are
fitted to the recording by their loudness and pitch bands, so that lips shut on m, b and p when the voice does.
Two letters a frame, 30 frames a second: how far open (0-9A-Z), then 0 for neither, 1-9A-H for round, I-Z for pressed shut.
"""
import json, re, subprocess, sys
from pathlib import Path

import numpy as np

GAME = Path(__file__).resolve().parents[2] / "game"
OUT = GAME / "core/lips.json"
FPS, STEP, RATE = 30, .01, 16000
DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
# Each sound: how open, how round, how pressed, usual length in seconds, and how it is heard (vowel, soft, hiss, shut, none)
SOUND = {"A": (.80, 0, 0, .11, "vowel"), "E": (.52, 0, 0, .08, "vowel"), "I": (.32, 0, 0, .08, "vowel"), "O": (.50, .60, 0, .10, "vowel"),
         "U": (.26, .85, 0, .08, "vowel"), "W": (.14, .90, 0, .06, "soft"), "R": (.24, .35, 0, .06, "soft"), "L": (.26, 0, 0, .06, "soft"),
         "T": (.16, 0, 0, .05, "stop"), "S": (.12, .05, 0, .09, "hiss"), "C": (.16, .40, 0, .09, "hiss"), "F": (.05, 0, .35, .08, "breath"),
         "M": (0, 0, .75, .07, "hum"), "B": (0, 0, .75, .06, "shut"), "_": (0, 0, 0, .10, "none")}
SPELL = [(p, s) for p, s in (l.split(":") for l in """tion:CET sion:CET ough:O augh:O igh:AI eigh:EI wh:W ph:F sh:C ch:C tch:C th:T ck:T ng:T qu:TW gh: kn:T wr:R mb$:M dge:C
oo:U ou:AU ow:AU oa:O oi:OI oy:OI ee:I ea:I ie:I ai:EI ay:EI ei:EI ey:EI au:O aw:O ue:U ew:IU ar:A er:E ir:E ur:E or:O
es$:S ed$:T e$: a:A e:E i:I o:O u:E y$:I y:I b:B p:B m:M f:F v:F w:W r:R l:L s:S z:S x:TS c:T d:T g:T h:L j:C k:T n:T q:T t:T""".split())]
KNOWN = {"the": "TE", "a": "E", "of": "OF", "one": "WET", "you": "IU", "your": "IO", "to": "TU", "do": "TU", "who": "LU", "two": "TU", "people": "BIBL",
         "was": "WOS", "i": "AI", "me": "MI", "he": "LI", "she": "CI", "we": "WI", "be": "BI", "by": "BAI", "my": "MAI", "come": "TEM", "some": "SEM",
         "are": "A", "were": "WE", "there": "TE", "eye": "AI", "eyes": "AIS", "no": "TO", "so": "SO", "go": "TO", "said": "SET", "have": "LAF"}


def sounds(word):
    if word in KNOWN:
        return KNOWN[word]
    out, i = "", 0
    word = re.sub(r"(.)\1(?<![eo]{2})", r"\1", word)  # doubled letters sound once
    while i < len(word):
        for p, s in SPELL:
            end = p.endswith("$")
            p = p.rstrip("$")
            if word.startswith(p, i) and (not end or (i + len(p) == len(word) and i > 1)):
                out, i = out + s, i + len(p)
                break
        else:
            i += 1
    # a, i and o before one consonant and a last e are long: made, time, home
    if re.search(r"[aio][^aeiou]e$", word) and len(out) > 1:
        out = out[:-2] + {"A": "EI", "I": "AI", "O": "OU"}.get(out[-2], out[-2]) + out[-1]
    return re.sub(r"(.)\1+", r"\1", out) or "E"


def listen(path):
    pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(pcm, np.float32)
    hop, n = int(RATE * STEP), 400
    pad = np.pad(x, (n // 2, n))
    frames = np.stack([pad[i * hop:i * hop + n] for i in range(len(x) // hop + 1)]) * np.hanning(n)
    power = np.abs(np.fft.rfft(frames, 512)) ** 2
    f = np.fft.rfftfreq(512, 1 / RATE)
    db = lambda lo, hi: 10 * np.log10(power[:, (f >= lo) & (f < hi)].sum(1) + 1e-7)
    return x, {"all": db(80, 8000), "low": db(80, 400), "mid": db(400, 2600), "high": db(3800, 8000)}


def cost(b):
    """What it costs to hear each kind of sound at each step. Loudness is measured against the talk round about it."""
    mid, top = b["mid"], np.percentile(b["mid"], 95)
    near = np.array([mid[max(0, i - 14):i + 15].max() for i in range(len(mid))])
    under = near - mid  # how far below the nearest vowel
    quiet = np.clip((top - b["all"] - 14) / 14, 0, 1)
    hiss = np.clip((b["high"] - b["mid"] + 6) / 14, 0, 1)
    hum = np.clip((b["low"] - b["mid"] + 2) / 14, 0, 1)
    down = np.clip(under / 16, 0, 1)
    loud = np.clip((top - near - 24) / 10, 0, 1)
    return {"vowel": 1.1 * down + hiss + quiet, "soft": .35 * np.abs(down - .3) + .8 * hiss + .8 * quiet + .15, "stop": .5 * (1 - down) * (1 - hiss) + .25,
            "hiss": 1.1 * (1 - hiss) + .2 * quiet, "breath": .8 * (1 - np.maximum(down, hiss * .8)) + .1, "shut": 1.3 * (1 - down) + .7 * hiss,
            "hum": .9 * (1 - down) + .5 * (1 - hum) + .9 * hiss, "none": 1.6 * (1 - np.maximum(quiet, loud))}


def fit(chain, c, steps):
    """The cheapest way to say the chain in order. chain: (sound, earliest, latest) in seconds."""
    big, t = 1e9, np.arange(steps) * STEP
    run = []
    for s, lo, hi in chain:
        run.append(np.r_[0, np.cumsum(c[SOUND[s][4]] + 6 * np.clip(lo - t, 0, None) + 6 * np.clip(t - hi, 0, None))])
    best, back = np.full(steps + 1, big), []
    best[0] = 0
    for (s, _, _), r in zip(chain, run):
        usual = SOUND[s][3] / STEP
        new, frm = np.full(steps + 1, big), np.zeros(steps + 1, int)
        for d in range(0 if s == "_" else 3, 400 if s == "_" else 32):
            if d > steps:
                break
            odd = 0 if s == "_" else .55 * np.log(max(d, 1) / usual) ** 2 * 2
            v = best[:steps + 1 - d] + r[d:] - r[:steps + 1 - d] + odd
            win = v < new[d:]
            new[d:][win], frm[d:][win] = v[win], np.arange(steps + 1 - d)[win]
        best = new
        back.append(frm)
    spans, end = [], steps
    for (s, _, _), frm in zip(chain[::-1], back[::-1]):
        spans.append((s, frm[end] * STEP, end * STEP))
        end = frm[end]
    return spans[::-1]


def align(text, heard, length):
    """Script words, each with the time of the word heard in its place."""
    import difflib
    mine = re.findall(r"[a-z']+", text.lower().replace("’", "'").replace("-", " "))
    theirs = [re.sub(r"[^a-z']", "", w[0].lower()) for w in heard]
    out = [None] * len(mine)
    for a, b, n in difflib.SequenceMatcher(None, mine, theirs, autojunk=False).get_matching_blocks():
        for i in range(n):
            out[a + i] = heard[b + i][1:]
    known = [(i, t) for i, t in enumerate(out) if t]
    for i, t in enumerate(out):
        if not t:
            before = [q for q in known if q[0] < i]
            later = [q for q in known if q[0] > i]
            out[i] = (before[-1][1][1] if before else 0, later[0][1][0] if later else length)
    return [(w.replace("'", ""), *t) for w, t in zip(mine, out)]


def mouth(path, text, asr):
    x, bands = listen(path)
    length = len(x) / RATE
    parts, _ = asr.transcribe(x, language="en", word_timestamps=True, initial_prompt=text, beam_size=5)
    heard = [(w.word.strip(), w.start, w.end) for p in parts for w in p.words]
    chain = [("_", 0, length)]
    for word, lo, hi in align(text, heard, length):
        chain += [(s, lo - .15, hi + .15) for s in sounds(word)] + [("_", 0, length)]
    steps = len(bands["all"])
    spans = fit(chain, cost(bands), steps)
    loud = np.clip(1 - (np.percentile(bands["all"], 95) - bands["all"]) / 30, 0, 1)
    want = np.zeros((steps, 3))
    for s, a, b in spans:
        i, j = round(a / STEP), round(b / STEP)
        if j > i:
            want[i:j] = SOUND[s][:3]
            want[i:j, 0] *= .55 + .6 * loud[i:j].max()
    k = np.exp(-.5 * (np.arange(-12, 13) / 3.2) ** 2)
    soft = np.stack([np.convolve(want[:, i], k / k.sum(), "same") for i in range(3)], 1)
    for s, a, b in spans:  # a shut mouth is shut, however short the sound
        if s in "MB" and b > a:
            c, half = (a + b) / 2, max((b - a) / 2, .034)
            near = np.clip(1.6 - np.abs(np.arange(steps) * STEP - c) / half * 1.0, 0, 1)
            soft[:, 0] *= 1 - near
            soft[:, 1] *= 1 - near
            soft[:, 2] = np.maximum(soft[:, 2], near * SOUND[s][2])
    t = np.arange(int(np.ceil(length * FPS)) + 1) / FPS
    o, r, p = (np.interp(t, np.arange(steps) * STEP, soft[:, i]) for i in range(3))
    text = ""
    for a, b, c in zip(np.clip(o, 0, 1), np.clip(r, 0, 1), np.clip(p, 0, 1)):
        side = 18 + round(c * 17) if c > .12 and c >= b * .6 else round(b * 17)
        text += DIGITS[round(a * 35)] + DIGITS[side]
    return text, spans


def lines():
    s = json.loads((GAME / "core/script.json").read_text())
    yield from s["direct"].items()
    for scene in s["cutscenes"].values():
        yield from ((v["id"], v) for v in scene)
    yield from s["recordings"].items()
    for who in s["chatter"].values():
        for talks in who.values():
            for talk in talks:
                yield from ((v["id"], v) for v in talk)


def main():
    from faster_whisper import WhisperModel
    asr = WhisperModel("base.en", device="cpu", compute_type="int8", cpu_threads=4, local_files_only=True)
    old = json.loads(OUT.read_text())["lines"] if OUT.exists() else {}
    every = dict(lines())
    made = {k: v for k, v in old.items() if k in every}
    for id_ in [a for a in sys.argv[1:] if a in every] or every:
        path = GAME / f"audio/voice/{id_}.ogg"
        if path.exists():
            made[id_] = {"who": every[id_]["who"], "mouth": mouth(path, every[id_]["text"], asr)[0]}
            print(id_, len(made[id_]["mouth"]) // 2, "frames", flush=True)
    rows = ",\n".join(f'{json.dumps(k)}: {json.dumps(v)}' for k, v in sorted(made.items()))
    OUT.write_text('{"fps": %d, "lines": {\n%s\n}}\n' % (FPS, rows))


if __name__ == "__main__":
    main()
