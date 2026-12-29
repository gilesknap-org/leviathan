"""Apply the frozen animation samples to wardrobe donors for the fit check.

Run after skitter_cases.py with the same cache. Only the test copy has clips.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lib import build
from reskin import replace
from fit import check
from skitter_cases import PANELS


def main(original, *names):
    images = ["case_shared_"+channel for channel in ("albedo", "normal", "orm")]
    for name in names or PANELS:
        print("Testing", name, flush=True)
        source = build.CACHE / f"shell_{name}.glb"
        subject = build.CACHE / f"posed_{name}.glb"
        subject.write_bytes(replace(source, Path(original), images))
        try:
            check(Path(original), subject)
        finally:
            subject.unlink()


if __name__ == "__main__":
    main(*sys.argv[sys.argv.index("--")+1:])
