"""Download the CC0 recordings used as layers. Refuses anything whose page lists a licence other than CC0.

usage: python -I fetch_sources.py <cache dir>
Writes one directory per item plus sources.json (author, URL, licence as read from the page).
"""
import html
import json
import re
import shutil
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

import py7zr

UA = {"User-Agent": "Mozilla/5.0"}
AUDIO = {".wav", ".ogg", ".flac", ".mp3"}
OGA = """
80-cc0-creature-sfx 80-cc0-creture-sfx-2 25-cc0-mud-sfx 40-cc0-water-splash-slime-sfx 80-cc0-rpg-sfx
100-cc0-metal-and-wood-sfx 100-cc0-sfx 100-cc0-sfx-2 75-cc0-breaking-falling-hit-sfx 30-cc0-sfx-loops
25-cc0-bang-firework-sfx 8-wet-squish-slurp-impacts 2-wooden-squish-splatter-sequences ripping-into-meat
5-break-crunch-impacts fleshy-bone-breaksnap-sfx 10-slimewater-monsterwater squish-sounds-effects
40-wet-towel-clubpoundhitattack-sounds 33-metal-clang-sounds-cast-iron-pans metal-impact-sounds
metal-interactions mechanical-sounds chain-winch-sounds old-elevator-door 68-workshop-sounds quick-drill-fix
gunshot-sounds gunshots gunshot-sound-effect chunky-explosion dull-explosion explosion-0
muffled-distant-explosion explosion-somewhere-far cave-in breaking-rock moving-boulder
stone-rock-or-wood-moved-sound rain-long-thunder steam-release-sounds steam-boiler-sound-loop
compressed-gas-leak-sfx fireplace-sound-loop dripping-water-loop buzzsaw-sound-effect
electric-buzz electricity-game-sound-pack overloading-sound sfx-circuit-breaker
16-monster-growls bear-growls silent-beast-growls4 cc0-deep-monster-roar evil-creature
ghost-monster-voice-moaning-growling monster-or-beast-sounds big-scary-troll-sounds monster-snarls dog-growl
insect-or-alien-scream insect-or-alien-scream-short insect-sounds small-pest-aliencreature tiny-vicious-creature
tiny-creatures-sounds high-pitch-scream-sounds2 horror-scream1 peacock-scream vulture-imitation mutant-frog
ghost-breath squeaky-rat metal-footsteps-on-concrete fantozzis-footsteps-grasssand-stone
water-splash-and-sand-footsteps footsteps-0 42-snow-and-gravel-footsteps footsteps-leather-cloth-armor
storm-arwen-2022 beach-ocean-waves underwater-or-space-engine-rumble water-waves ship-sinking
machine-shutting-down ice-breakingshattering break-pumpkin heartbeat-sounds heartbeat-single-sound
grunts-male-death-and-pain 50-rpg-sound-effects 51-ui-sound-effects-buttons-switches-and-clicks
monster-sound-effects-pack monster-sound-pack-volume-1 generator-loop
""".split()


def get(url: str) -> bytes:
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120).read()


def unpack(blob: bytes, name: str, dest: Path) -> int:
    """Keep only audio members, flattened to safe names."""
    dest.mkdir(parents=True, exist_ok=True)
    path = dest / re.sub(r"[^\w.-]", "_", name)
    path.write_bytes(blob)
    if path.suffix.lower() == ".7z":
        tmp = dest / "_x"
        with py7zr.SevenZipFile(path) as z:  # py7zr rejects members that escape the target
            z.extractall(tmp)
        found = [p for p in tmp.rglob("*") if p.is_file() and p.suffix.lower() in AUDIO and "__MACOSX" not in str(p)]
        for p in found:
            p.rename(dest / re.sub(r"[^\w.-]", "_", "_".join(p.relative_to(tmp).parts[-2:])))
        shutil.rmtree(tmp)
        path.unlink()
        return len(found)
    if path.suffix.lower() != ".zip":
        return 1
    count = 0
    with zipfile.ZipFile(path) as z:
        for m in z.infolist():
            p = Path(m.filename)
            if p.suffix.lower() in AUDIO and "__MACOSX" not in m.filename and m.file_size < 80e6:
                (dest / re.sub(r"[^\w.-]", "_", "_".join(p.parts[-2:]))).write_bytes(z.read(m))
                count += 1
    path.unlink()
    return count


def main() -> None:
    root = Path(sys.argv[1])
    root.mkdir(parents=True, exist_ok=True)
    book = root / "sources.json"
    done = json.loads(book.read_text()) if book.exists() else {}
    for slug in OGA:
        if slug in done:
            continue
        try:
            url = f"https://opengameart.org/content/{slug}"
            page = get(url).decode("utf8", "replace")
            block = page.split("field-name-field-art-licenses", 1)[1].split("field-name-collect", 1)[0]
            lic = set(re.findall(r"license-name'>([^<]+)<", block))
            block = page.split("field-name-field-art-files", 1)[1].split("field-name-", 1)[0]
            files = [f for f in re.findall(r'href="([^"]+/files/[^"]+)"', block)
                     if Path(f).suffix.lower() in AUDIO | {".zip", ".7z"}]
            title = html.unescape(re.search(r'property="og:title" content="([^"]*)"', page)[1])
            author = re.search(r"class='username'><a href=\"[^\"]*\">([^<]*)<", page)
            author = html.unescape(author[1]) if author else "see page"
            if lic != {"CC0"} or not files:
                print("SKIP", slug, lic, len(files), flush=True)
                continue
            n = 0
            for f in files[:12]:
                f = html.unescape(f)
                n += unpack(get(f), urllib.parse.unquote(f.rsplit("/", 1)[1]), root / slug)
            done[slug] = {"title": title, "author": author, "url": url, "licence": "CC0", "count": n}
            book.write_text(json.dumps(done, indent=1))
            print("ok", slug, n, flush=True)
        except Exception as e:  # a missing item must not stop the rest
            print("FAIL", slug, repr(e)[:150], flush=True)


main()
