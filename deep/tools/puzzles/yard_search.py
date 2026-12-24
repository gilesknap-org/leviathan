"""Tries yard layouts for `switchyard`: shortest answers, and whether every state that can be reached can still be solved.
Cells W* (weighbridge end), P (points), M* main, L* loop, Q (points), S* spur. Vehicles: E engine, F full, m empty.
Run: python yard_search.py [main lengths, e.g. 2]"""
import itertools
import random
import sys
from collections import deque


def yard(w, m, l, s):
    cells = [f"W{i}" for i in range(w)] + ["P"] + [f"M{i}" for i in range(m)] + [f"L{i}" for i in range(l)] + ["Q"] + [f"S{i}" for i in range(s)]
    line = lambda k, n: [f"{k}{i}" for i in range(n)]
    def step(c, d, p, q):
        """The next cell to the east (1) or west (-1), or None."""
        for k, n in (("W", w), ("M", m), ("L", l), ("S", s)):
            if c[0] == k:
                i = int(c[1:]) + d
                if 0 <= i < n: return f"{k}{i}"
                if k == "W": return "P" if d > 0 else None
                if k == "S": return "Q" if d < 0 else None
                if d < 0: return "P" if p == (k == "L") else None
                return "Q" if q == (k == "L") else None
        if c == "P": return f"W{w - 1}" if d < 0 else (f"L0" if p else "M0")
        return "S0" if d > 0 else (f"L{l - 1}" if q else f"M{m - 1}")
    return cells, step


def run(step, state, d):
    """Drive until something happens. state = (E, F, m, p, q, hook)."""
    pos, (p, q, hook) = list(state[:3]), state[3:]; moved = 0; crossed = False
    while True:
        chain = [0]; c = pos[0]
        while True:
            n = step(c, d, p, q)
            if n is None: return (*pos, p, q, hook), moved
            if n in pos: chain.append(pos.index(n)); c = n
            else: break
        back = step(pos[0], -d, p, q); tail = pos.index(back) if hook and back in pos else None
        if moved and len(chain) > start: return (*pos, p, q, hook), moved      # touched something new
        start = len(chain) if not moved else start
        if moved and crossed and not any(pos[i] in "PQ" for i in chain + ([tail] if tail else [])): return (*pos, p, q, hook), moved
        was = pos[0]
        for i in reversed(chain): pos[i] = step(pos[i], d, p, q)
        if tail: pos[tail] = was
        crossed |= any(pos[i] in "PQ" for i in chain + ([tail] if tail else [])); moved += 1


def moves(step, s):
    out = []
    for d in (-1, 1):
        n, k = run(step, s, d)
        if k: out.append((("west", "east")[d > 0], n))
    if "P" not in s[:3]: out.append(("P", (*s[:3], not s[3], *s[4:])))
    if "Q" not in s[:3]: out.append(("Q", (*s[:4], not s[4], s[5])))
    out.append(("hook", (*s[:5], not s[5]))); return out


def solve(step, start, goal):
    seen = {start: None}; todo = deque([start]); first = None
    back = {}
    while todo:
        s = todo.popleft()
        if goal(s):
            first = first or s; continue
        for name, n in moves(step, s):
            back.setdefault(n, []).append(s)
            if n not in seen: seen[n] = (name, s); todo.append(n)
    if not first: return None
    way = []; s = first
    while seen[s]: way.append(seen[s][0]); s = seen[s][1]
    good = {s for s in seen if goal(s)}; todo = deque(good)
    while todo:
        for b in back.get(todo.popleft(), []):
            if b not in good: good.add(b); todo.append(b)
    return way[::-1], len(seen), len(seen) - len(good)


if __name__ == "__main__":
    rows = []
    for m, l, s in itertools.product([int(c) for c in (sys.argv[1] if len(sys.argv) > 1 else '2')], (1, 2, 3), (1, 2)):
        cells, step = yard(1, m, l, s)
        for pos in itertools.permutations([c for c in cells if c not in "PQ"], 3):
            if pos[1] == "W0" or (pos[0] != "W0" and random.random() > .12): continue
            r = solve(step, (*pos, False, False, False), lambda x: x[1] == "W0")
            if r: rows.append((len(r[0]), r[2], (m, l, s), pos, r[1], r[0]))
    rows.sort(key=lambda r: (-r[0], r[1]))
    print("dead states anywhere:", sum(bool(r[1]) for r in rows), "of", len(rows))
    for r in rows[:14]: print(r)
    print("...engine first on the weighbridge")
    for r in [r for r in rows if r[3][0] == "W0"][:16]: print(r)
