"""Exercise the dock's floating window geometry without a compositor."""
from pathlib import Path
import runpy

helper = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'home/.local/bin/vela-fit-dock'))
bounds, fit = helper['bounds'], helper['fit']
monitor = dict(x=-1280, y=1080, width=1920, height=1080, scale=1.5,
               transform=0, reserved=[12, 12, 12, 12])
for edge in ('left', 'right', 'top', 'bottom'):
    rect = bounds(monitor, edge, 68)
    assert not fit(dict(at=[-900, 1300], size=[400, 250]), rect, edge)
    actions = fit(dict(at=[-1280, 1080], size=[1280, 720]), rect, edge)
    assert actions == [('resize', rect[2]-rect[0], rect[3]-rect[1]), ('move', *rect[:2])]
monitor.update(transform=1, reserved=[64,12,12,12])
assert bounds(monitor, 'bottom', 68) == (-1212, 1096, -576, 2283)
assert fit(dict(at=[-900,2100],size=[200,300]),bounds(monitor,'bottom',68),'bottom') == [('move',-900,1983)]

# A window on the former upper screen can miss the remaining output entirely.
rect = (16, 1096, 1904, 2083)
lost = dict(at=[100, 40], size=[2200, 1200])
assert fit(lost, rect, 'bottom') == []
assert fit(lost, rect, 'bottom', single=True) == [('resize', 1888, 987), ('move', 16, 1096)]
assert fit(dict(at=[16, 1096], size=[1888, 987]), rect, 'bottom', single=True) == []
