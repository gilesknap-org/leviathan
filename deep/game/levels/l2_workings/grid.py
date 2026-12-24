"""The timber store's grid: columns by letter (x), rows by number (z). Galleries join two crossings."""
GX = dict(a=-38, b=-50, c=-62)
GZ = {1: 25, 2: 36, 3: 48}
LOWER = ["a1a2", "a2a3", "a2b2", "a3b3", "b2b3", "b1b2", "b3c3", "b2c2"]
UPPER = ["b1c1", "b1b2", "a1b1", "b2c2", "a1a2"]


def node(n):
    return GX[n[0]], GZ[int(n[1])]
