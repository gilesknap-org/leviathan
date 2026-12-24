"""Render sounds: build.py [-j jobs] <name, prefix* or module> ...   (AUDIO_SRC points at the fetched recordings)"""
import fnmatch
import importlib
import multiprocessing as mp
import os
import sys

os.environ.setdefault("OMP_NUM_THREADS", "1")
import dsp

MODULES = ["weapons", "creatures", "steps", "world", "biscuit", "places"]


def load() -> None:
    for m in MODULES:
        if (dsp.HERE / f"{m}.py").exists():
            importlib.import_module(m)


def job(name: str) -> str | None:
    try:
        dsp.build(name)
    except Exception as e:
        import traceback
        traceback.print_exc()
        return f"{name}: {e!r}"


if __name__ == "__main__":
    args = sys.argv[1:]
    jobs = 4
    if args[:1] == ["-j"]:
        jobs, args = int(args[1]), args[2:]
    load()
    names = [k for k, d in dsp.SFX.items() if any(fnmatch.fnmatch(k, a) or d["group"] == a for a in args)]
    if jobs > 1:
        with mp.get_context("fork").Pool(jobs) as p:
            bad = [e for e in p.imap_unordered(job, names, chunksize=1) if e]
    else:
        bad = [e for e in map(job, names) if e]
    print(f"{len(names)} built, {len(bad)} failed", *bad, sep="\n")
    sys.exit(bool(bad))
