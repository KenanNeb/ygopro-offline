"""Builds the VR arenas in Blender and renders their pictures into public/arenas.

    blender -b --python tools/arenas/build.py -- [names] [--size 0.25] [--samples 96] [--out folder] [--blend folder]

or, with Blender's own Python module (pip install bpy): python tools/arenas/build.py ...
With no names it builds all four. --size 0.25 gives a quick small try; --blend also saves the
scene as a .blend file to open in Blender.
"""
import argparse
import os
import sys
import time

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)

import bpy  # noqa: E402

import common  # noqa: E402
import ice  # noqa: E402
import islands  # noqa: E402
import neon  # noqa: E402
import volcano  # noqa: E402

ARENAS = {'volcano': volcano, 'ice': ice, 'islands': islands, 'neon': neon}

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ([] if os.path.basename(sys.argv[0]).startswith('blender') else sys.argv[1:])
p = argparse.ArgumentParser(prog='build.py')
p.add_argument('names', nargs='*', default=[])
p.add_argument('--size', type=float, default=1.0)
p.add_argument('--samples', type=int, default=96)
p.add_argument('--out', default=os.path.join(here, '..', '..', 'public', 'arenas'))
p.add_argument('--blend')
o = p.parse_args(args)
for name in o.names or ARENAS:
    if name not in ARENAS:
        p.error(f'no arena "{name}": {", ".join(ARENAS)}')
out = os.path.abspath(o.out)
os.makedirs(out, exist_ok=True)
for name in o.names or ARENAS:
    start = time.time()
    ARENAS[name].build()
    print(f'{name}: {len(bpy.data.objects)} objects, built in {time.time() - start:.0f} s', flush=True)
    if o.blend:
        os.makedirs(o.blend, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(o.blend), f'{name}.blend'))
    common.picture(out, name, samples=o.samples, size=o.size, **ARENAS[name].LOOK)
    print(f'{name}: pictures ready after {time.time() - start:.0f} s', flush=True)
