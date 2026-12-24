"""Several steps in one Blender, so a shared machine gives up one slot once.

run.sh blender batch.py -- "fp w_rivet model anim" "preview fp fp_rivet still" "tully anim"
"""
import os
import runpy
import sys
import time
import traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
here = os.path.dirname(os.path.abspath(__file__))
jobs = sys.argv[sys.argv.index('--') + 1:]
for j in jobs:
    w = j.split()
    t = time.time()
    import mat
    mat._cache.clear()
    mat.FAST = False
    sys.argv = [w[0], '--'] + w[1:]
    print('=====', j, flush=True)
    try:
        runpy.run_path(os.path.join(here, w[0] + '.py'), run_name='__main__')
    except Exception:
        traceback.print_exc()
    print('=====', f'{time.time() - t:.0f}s', flush=True)
