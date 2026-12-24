"""Clip runner, checks and the json sidecar."""
import json
import math
import numpy as np
from .rig import FPS, spring, write_action


class Clips:
    def __init__(self, rig, skin):
        self.rig, self.skin, self.meta, self.poses = rig, skin, {}, {}

    def add(self, name, length, fn, loop=False, springs=(), ground=None, **meta):
        """fn(t, pose) fills one frame. ground: (t0, t1) range in which the lowest point is put on the floor,
        or a list of (t, weight) for a fade."""
        n = int(round(length * FPS))
        poses = []
        for i in range(n + 1):
            p = self.rig.pose()
            fn((i % n if loop else i) / FPS, p)
            p.fk()
            poses.append(p)
        for chain, kw in springs:
            spring(poses, chain, loop, **kw)
        lows = [self.skin.low(p) for p in poses]
        if ground:
            root = self.rig.order[0]
            T, W = zip(*ground)
            fix = np.array([-l * np.interp(i / FPS, T, W) for i, l in enumerate(lows)])
            for p, f in zip(poses, fix):
                p.loc[root] = np.asarray(p.loc.get(root, np.zeros(3))) + [0, 0, f]
                p.fk()
            lows = [l + f for l, f in zip(lows, fix)]
        if loop:
            poses[-1] = poses[0]
        write_action(self.rig, name, poses)
        self.poses[name] = poses
        self.meta[name] = dict(length=round(n / FPS, 3), **({"loop": True} if loop else {}), **meta)
        print(f"  {name:9s} {n / FPS:.2f}s  lowest {min(lows) * 100:+.1f} .. {max(lows) * 100:+.1f} cm  (lowest at {np.argmin(lows) / FPS:.2f} s)", flush=True)

    def write(self, path, **extra):
        path.write_text(json.dumps({**self.meta, **extra}, indent=1) + "\n")


def stance(phase, duty, stride, lift, lead=0.0):
    """Foot offset (forward, up) for a cycle. On the ground for phase < duty, moving back at a constant rate."""
    ph = phase % 1.0
    if ph < duty:
        return stride * (.5 - ph / duty), 0.0
    u = (ph - duty) / (1 - duty)
    # Leaves with the ground speed, swings through, and reaches a little past the plant.
    s = u * u * (3 - 2 * u)
    s += lead * math.sin(math.pi * u) * u
    v = stride / duty * (1 - duty)
    s -= v / stride * (u * (1 - u) ** 2 - u * u * (1 - u)) * .8
    return stride * (-.5 + s), lift * math.sin(math.pi * u ** .8)
