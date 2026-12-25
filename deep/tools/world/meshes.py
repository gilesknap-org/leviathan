"""Triangle simplification with fixed borders, so neighbouring chunks never crack."""
import ctypes

import meshoptimizer as mo
import numpy as np
from meshoptimizer._loader import lib

# The binding forgets to declare this function's arguments
_p, _z = ctypes.c_void_p, ctypes.c_size_t
lib.meshopt_simplifyWithAttributes.argtypes = [_p, _p, _z, _p, _z, _z, _p, _z, _p, _z, _p, _z, ctypes.c_float, ctypes.c_uint, _p]
lib.meshopt_simplifyWithAttributes.restype = _z


def simplify(v, idx, error, attributes=None, weights=None, lock=True, tris=1):
    src = np.ascontiguousarray(idx, np.uint32).ravel()
    if not len(src):
        return np.zeros((0, 3), np.int32)
    dst = np.zeros_like(src)
    options = mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_LOCK_BORDER if lock else mo.SIMPLIFY_PRUNE)
    v = np.ascontiguousarray(v, np.float32)
    if attributes is None:
        n = mo.simplify(dst, src, v, target_index_count=tris * 3, target_error=error, options=options)
    else:
        n = mo.simplify_with_attributes(dst, src, v, np.ascontiguousarray(attributes, np.float32),
            np.asarray(weights, np.float32), target_index_count=tris * 3, target_error=error, options=options)
    return dst[:n].reshape(-1, 3).astype(np.int32)
