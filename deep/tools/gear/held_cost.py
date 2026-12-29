"""Summarize a matched bench pair and the same-process ABBA run at 4K."""
from pathlib import Path
import statistics
import sys

folder = Path(sys.argv[1])


def lines(name, prefix):
    log = (folder / name / '3840x2160/log.txt').read_text(errors='replace')
    assert 'DONE hands' in log and 'CAPTURE (3840, 2160) scale 1.0 High' in log
    assert 'SCRIPT ERROR' not in log and 'SHADER ERROR' not in log
    selected = [line for line in log.splitlines() if line.startswith(prefix + ' ')]
    assert len(selected) == 6, (name, prefix, selected)
    return selected


old, new = 'old_cost', 'new_cost'
assert lines(old, 'SETTLED') == lines(new, 'SETTLED')
print('All six muzzle positions match after the idle animation and bone attachments settle.')
differences = []
for before, after, paired in zip(lines(old, 'HELD'), lines(new, 'HELD'), lines('paired', 'DELTA')):
    left, right, delta = [line.split() for line in (before, after, paired)]
    assert left[1] == right[1] == delta[1]
    differences.append(float(delta[2]))
    print(f'{left[1]}  |  {left[3]} / {left[5]}  |  {right[3]} / {right[5]}  |  {delta[2]}  |  '
          f'{left[8]} → {right[8]}  |  {left[12]} → {right[12]}  |  {left[16]} → {right[16]}')
print(f'Median of paired differences {statistics.median(differences):+.4f} ms. Worst {max(differences):+.4f} ms.')
if max(differences) > .15:
    sys.exit('A pose exceeded the +0.15 ms budget')
