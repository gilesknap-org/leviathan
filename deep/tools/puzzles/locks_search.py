"""Looks at lock flights for `locks`. Chambers 1..n, water level 0..n in units; gates between; the boat.
A gate opens only when the water on both sides is level. A sluice lets one unit... all water find its level downwards: opening the
sluice between k+1 (upper) and k moves units until level is equal or upper is empty of its own water.
Run: python locks_search.py"""
from collections import deque
from itertools import product

# Levels: chamber k has a floor of k-1 and can hold `room` units above it. The sea gate side: tide low (0) or high (1).
ROOM = 2


def moves(s, n):
    """s = (boat, water tuple). boat 0 = sea, k = chamber k, n+1 = home pool. Surface of chamber k = (k-1) + water[k-1]."""
    boat, w = s; out = []
    surf = lambda k: 1 if k == 0 else (n + 1 if k == n + 1 else k - 1 + w[k - 1])
    for k in range(0, n + 1):  # sluice k lets one measure down from k+1 to k
        upper, lower = k + 1, k
        if surf(upper) <= surf(lower): continue
        nw = list(w)
        if upper <= n:
            if w[upper - 1] == 0: continue
            nw[upper - 1] -= 1
        if lower >= 1:
            if w[lower - 1] >= ROOM: continue
            nw[lower - 1] += 1
        out.append((f"sluice{k}", (boat, tuple(nw))))
    for d in (-1, 1):
        t = boat + d
        if 0 <= t <= n + 1 and surf(t) == surf(boat) and (t in (0, n + 1) or w[t - 1] > 0): out.append((("back", "on")[d > 0], (t, w)))
    return out


def solve(n, start):
    seen = {start: None}; todo = deque([start]); goal = None; back = {}
    while todo:
        s = todo.popleft()
        if s[0] == n + 1: goal = goal or s; continue
        for name, t in moves(s, n):
            back.setdefault(t, []).append(s)
            if t not in seen: seen[t] = (name, s); todo.append(t)
    if not goal: return None
    way = []; s = goal
    while seen[s]: way.append(seen[s][0]); s = seen[s][1]
    good = {s for s in seen if s[0] == n + 1}; todo = deque(good)
    while todo:
        for b in back.get(todo.popleft(), []):
            if b not in good: good.add(b); todo.append(b)
    return way[::-1], len(seen), len(seen) - len(good)


if __name__ == "__main__":
    for n in (2, 3):
        for w in product(range(ROOM + 1), repeat=n):
            r = solve(n, (0, w))
            if r: print(n, w, len(r[0]), "states", r[1], "dead", r[2], " ".join(r[0]))
