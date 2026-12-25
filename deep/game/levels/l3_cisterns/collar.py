"""Where the wall at the end of the laboratory grows out of the rock: a rim of flesh cords, and roots that run off it into the stone."""
import math

import numpy as np

import reef
from solids import Mesh

N = 72                      # how many directions the rim is measured in
HALF = np.array((2.45, 2.8))        # CisternMembrane.half


def _bulge(r):
    return .38 * np.clip(1 - r * r, 0, 1)


def _smooth(v, turns):
    for _ in range(turns): v = (np.roll(v, 1, 0) + 2 * v + np.roll(v, -1, 0)) / 4
    return v


class Seat:
    """The mouth in the rock as seen from the room: x to the right of the wall, y up, z towards you."""
    def __init__(self, L, at, yaw):
        a = math.radians(yaw); self.at = np.array(at, float); self.rock = reef.Rock(L, (at[0], at[1] - 2, at[2]), 6.0, 7.0, .1)
        self.right, self.out = np.array((math.cos(a), 0, -math.sin(a))), np.array((math.sin(a), 0, math.cos(a)))
        r = np.arange(.3, 1.0, .01); rim = []
        for t in np.arange(N) / N * 2 * math.pi:
            hit = np.nonzero(self.rock.at(self.world(math.cos(t) * r * HALF[0], math.sin(t) * r * HALF[1], np.full(len(r), .06))) > 0)[0]
            rim.append(r[hit[0]] if len(hit) else .98)
        self.rim = _smooth(np.array(rim), 3)

    def world(self, x, y, z):
        return self.at + np.multiply.outer(x, self.right) + np.multiply.outer(z, self.out) + np.multiply.outer(y, (0, 1, 0))

    def edge(self, t):
        return np.interp(np.mod(t, 2 * math.pi), np.arange(N + 1) / N * 2 * math.pi, np.append(self.rim, self.rim[0]))

    def top(self, t, r):
        """Height towards the room of whatever is there: rock, or the wall itself, which sinks where they meet."""
        x, y = math.cos(t) * r * HALF[0], math.sin(t) * r * HALF[1]; e = self.edge(t)
        z = np.arange(1.0, -.3, -.04); v = self.rock.at(self.world(np.full(len(z), x), np.full(len(z), y), z)); hit = np.nonzero(v > 0)[0]
        own = _bulge(r) - .30 * float(np.clip((r - e + .12) / .12, 0, 1)) if r < e + .02 else -.3
        return max(own, z[hit[0]] if len(hit) and hit[0] else -.3)

    def lay(self, t, r, lift, soft=2):
        """A path over the surface, through these angles and distances."""
        z = np.array([self.top(a, b) for a, b in zip(t, r)])
        for _ in range(soft): z = np.maximum(z, np.convolve(np.pad(z, 1, mode="edge"), (.25, .5, .25), "valid"))
        return self.world(np.cos(t) * r * HALF[0], np.sin(t) * r * HALF[1], z + lift)


def grow(L, at, yaw):
    """The mesh, and the rim for CisternMembrane."""
    s = Seat(L, at, yaw); m = Mesh(); rng = np.random.default_rng(8)
    # Cords round the join, crossing over and under one another
    for k, (off, r) in enumerate(((-.030, .050), (.012, .078), (.050, .056), (-.005, .034), (.085, .044), (.030, .030), (.125, .030))):
        t = np.linspace(0, 2 * math.pi, 220); a, b, c = rng.uniform(0, 6.28, 3)
        sway = .034 * np.sin(5 * t + a) + .022 * np.sin(9 * t + b) + .010 * np.sin(17 * t + c); d = s.edge(t) + off + sway
        fat = r * (1 + .35 * np.sin(4 * t + b) + .2 * np.sin(11 * t + a))
        m.tube("flesh_prop", s.lay(t, d, fat * .25), fat, 9, cap=False, bump=.12, seed=k, wet=.8)
    # Roots: thick at the rim, thin where they go into the rock, and a few that feel their way in over the wall
    for i in range(64):
        t0 = (i + rng.uniform(-.35, .35)) / 64 * 2 * math.pi; inward = i % 3 == 2; far = rng.uniform(.10, .20) if inward else rng.uniform(.16, .30) * (2.4 if i % 5 == 0 else 1)
        u = np.linspace(0, 1, 26); d = s.edge(t0) + (-1 if inward else 1) * far * u + (.03 if inward else -.03)
        t = t0 + rng.uniform(-.22, .22) * u + .035 * np.sin(u * rng.uniform(7, 14) + rng.uniform(0, 6)) * u
        r = rng.uniform(.022, .050) * (.6 if inward else 1) * (1 - u) ** .6 + .006; p = s.lay(t, d, r * .3)
        ends = np.nonzero(np.linalg.norm(np.diff(p, axis=0), axis=1) > .22)[0]      # it has come to the edge of something
        n = ends[0] + 1 if len(ends) else len(p)
        n = min([n] + [j for j in range(len(p)) if p[j, 1] < 33.45])
        if n > 5: m.tube("flesh_prop", p[:n], np.append(r[:n - 1], .004), 7, bump=.1, seed=i, wet=.8)
    return m, [round(float(v), 3) for v in s.rim]
