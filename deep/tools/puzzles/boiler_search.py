"""Looks for a good pipe wall for `boiler`: one tempting sealed wrong answer, very few right ones. Run: python boiler_search.py [seconds] [seed]
Sides: 0 up, 1 right, 2 down, 3 left. A piece's openings turn clockwise with its place."""
import random
import sys
import time

W, H = 6, 4
OPEN = {"I": (0, 2), "L": (0, 1), "T": (0, 1, 3), ".": ()}
DIR = ((0, -1), (1, 0), (0, 1), (-1, 0))
SOURCE = ((0, 3), 3, 8)                                  # tile, side it comes in by, pressure
WANT = {((5, 0), 1): 4, ((5, 3), 1): 2, ((3, 3), 2): 2}  # tile and side it goes out by: door, oil, urn
NAMES = {((5, 0), 1): "door", ((5, 3), 1): "oil", ((3, 3), 2): "urn"}


def opens(kind, turn): return tuple((s + turn) % 4 for s in OPEN[kind])


def ways(kind, enter):
    """Different sets of ways on, and one turn for each."""
    out = {}
    for turn in range(4):
        o = opens(kind, turn)
        if enter in o: out.setdefault(tuple(sorted(s for s in o if s != enter)), turn)
    return out


def sealed(grid, limit=400):
    """Every way of turning the pipes on the steam's path so that nothing leaks: list of (turns, outlets)."""
    found = []

    def go(todo, turns, outs):
        if len(found) >= limit: return
        if not todo: found.append((dict(turns), dict(outs))); return
        (pos, enter, p), rest = todo[0], todo[1:]
        if pos in turns: return                          # meeting head on blows off
        kind = grid[pos]
        for on, turn in ways(kind, enter).items():
            share = p / len(on); more, o, ok = [], dict(outs), True
            for s in on:
                n = (pos[0] + DIR[s][0], pos[1] + DIR[s][1])
                if (pos, s) in WANT: o[(pos, s)] = share
                elif n not in grid or grid[n] == ".": ok = False; break
                else: more.append((n, (s + 2) % 4, share))
            if ok:
                turns[pos] = turn; go(more + rest, turns, o); del turns[pos]

    go([(SOURCE[0], SOURCE[1], SOURCE[2])], {}, {})
    return found


def judge(grid):
    all_ = sealed(grid)
    if not all_ or len(all_) > 60: return None
    right = [a for a in all_ if a[1] == WANT]
    if not 1 <= len(right) <= 2: return None
    door, oil, urn = WANT
    tempting = [a for a in all_ if a[1].get(door) == 4 and a[1].get(oil) == 4]
    if not tempting: return None
    # How much of the tempting answer can stay: the last step should be a rearrangement of one corner, not a new start.
    best = min(sum(a[0].get(k) != r[0].get(k) for k in set(a[0]) | set(r[0])) for a in tempting for r in right)
    length = len(right[0][0])
    return (len(right) == 1) * 3 + min(length, 15) * .5 + min(len(tempting), 3) * .4 - abs(best - 6) * .5 - len(all_) * .05, right, tempting, len(all_), best


def show(grid, turns):
    art = {(0, 2): "│", (1, 3): "─", (0, 1): "└", (1, 2): "┌", (2, 3): "┐", (0, 3): "┘", (0, 1, 3): "┴", (0, 1, 2): "├", (1, 2, 3): "┬", (0, 2, 3): "┤"}
    return "\n".join(" ".join(art[tuple(sorted(opens(grid[x, y], turns[x, y])))] if (x, y) in turns else grid[x, y].lower() for x in range(W)) for y in range(H))


def path(a, b, used, longest):
    """A wandering way from tile a to tile b over free tiles, or None."""
    way, here = [a], a
    while here != b:
        near = [(here[0] + d[0], here[1] + d[1]) for d in DIR]
        near = [n for n in near if 0 <= n[0] < W and 0 <= n[1] < H and n not in used and n not in way]
        if not near or len(way) > longest: return None
        here = min(near, key=lambda n: abs(n[0] - b[0]) + abs(n[1] - b[1]) + random.uniform(0, 3.2)); way.append(here)
    return way


def planted():
    """A grid with a right answer in it: two tees, and pipes that join them; the rest is chance."""
    cells = [(x, y) for y in range(H) for x in range(W)]; ends = [(5, 0), (5, 3), (3, 3)]
    free = [c for c in cells if c not in ends and c != SOURCE[0]]; t1, t2 = random.sample(free, 2)
    sides = {c: set() for c in cells}; used = set(); sides[SOURCE[0]].add(3)
    for (pos, side) in WANT: sides[pos].add(side)
    for a, b in ((SOURCE[0], t1), (t1, ends[0]), (t1, t2), (t2, ends[1]), (t2, ends[2])):
        way = path(a, b, (used | set(ends) | {t1, t2}) - {a, b}, 9)
        if not way: return None
        used |= set(way)
        for p, q in zip(way, way[1:]):
            d = DIR.index((q[0] - p[0], q[1] - p[1])); sides[p].add(d); sides[q].add((d + 2) % 4)
    grid, blanks = {}, 0
    for c in cells:
        s = sorted(sides[c])
        if len(s) == 3: grid[c] = "T"
        elif len(s) == 2: grid[c] = "I" if s[1] - s[0] == 2 else "L"
        elif s: return None
        else: grid[c] = random.choice("IILLLT.")
    return grid if 1 <= list(grid.values()).count(".") <= 3 else None


if __name__ == "__main__":
    end = time.time() + float(sys.argv[1] if len(sys.argv) > 1 else 40); random.seed(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    best, tried = -9, 0
    while time.time() < end:
        tried += 1
        grid = planted()
        if not grid: continue
        r = judge(grid)
        if r and r[0] > best:
            best = r[0]
            print(f"\nscore {best:.2f} after {tried}: {len(r[1])} right, {len(r[2])} tempting, {r[3]} sealed, {r[4]} pieces differ")
            print("rows", ["".join(grid[x, y] for x in range(W)) for y in range(H)])
            print("RIGHT\n" + show(grid, r[1][0][0]) + "\nTEMPTING\n" + show(grid, min(r[2], key=lambda a: sum(a[0].get(k) != r[1][0][0].get(k) for k in set(a[0]) | set(r[1][0][0])))[0]))
    print("tried", tried)
