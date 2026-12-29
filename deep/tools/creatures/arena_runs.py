"""Summarise three alternating runs of creature_arena.gd.
Usage: tools/run.sh python python3 tools/creatures/arena_runs.py LOG_DIRECTORY
The .usage logs are time, concurrent Godot renderers including this one, completed views.
"""
from pathlib import Path
from statistics import median
import re
import sys


def timing(folder, key, view):
    log = (folder / (key + '.log')).read_text()
    block = next(b for b in log.split("CROWD_US ")[1:] if "SAMPLE " + view + " " in b)
    pose = [float(v) for v in block.splitlines()[0].split()[1::2]]
    gpu, render, frame, update = [list(map(float, row)) for row in
                                  re.findall(r'MS median ([.\d]+) p95 ([.\d]+) max ([.\d]+)', block)]
    usage = [line.split() for line in (folder / (key + '.usage')).read_text().splitlines()]
    take = ['studio_6.0', 'studio_2.5', 'room_6.0', 'room_2.5', 'live'].index(view)
    overlap = [max(0, int(row[1]) - 1) for row in usage if len(row) == 3 and int(row[2]) == take]
    return [frame[0], frame[1], frame[2], gpu[0], gpu[1], render[0], update[1],
            pose[0], pose[2], pose[3], pose[4], max(overlap, default=0)]


if __name__ == '__main__':
    base = Path(sys.argv[1])
    for label in ['live', 'room_2.5', 'room_6.0', 'studio_2.5', 'studio_6.0']:
        print('###', label.replace('_', ' '), '\n')
        print('| Run | Frame | p95 | Max | GPU | GPU p95 | CPU draw | Update p95 | Pose µs | p95 µs | Max µs | ≥400 µs | Other renders |')
        print('|---|' + '---:|' * 12)
        samples = {'main': [], 'combined': []}
        for i in [1, 2, 3]:
            for name in samples:
                values = timing(base, name + str(i), label)
                samples[name].append(values)
                print('|', name, i, '|', ' | '.join(f'{v:.2f}' if j < 8 else str(int(v)) for j, v in enumerate(values)), '|')
        print()
        for name, records in samples.items():
            p = [r[1] for r in records]
            print(f'{name.capitalize()} frame p95 varied from {min(p):.2f} to {max(p):.2f} ms with a median of {median(p):.2f} ms.')
        print()
