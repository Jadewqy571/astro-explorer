"""Export heliocentric J2000 states and body-to-J2000 attitudes."""
import hashlib
import json
import math
from pathlib import Path
import sys

import numpy as np
import spiceypy as spice

from build_ephemeris import ROOT, hermite
from build_lunar_orientation import et, slerp


def main():
    kernels = Path(sys.argv[1])
    files = [kernels / name for name in ('naif0012.tls', 'de440s.bsp', 'pck00011.tpc')]
    for path in files:
        spice.furnsh(str(path))
    times = json.loads((ROOT / 'data/ephemeris.json').read_bytes())
    start, end = int(times['start_unix']), int(times['end_unix'])
    export(files, start, end, 'inner', 21600, [('mercury', 199), ('venus', 299), ('mars', 4)])
    # The giants turn by more than half a revolution in 6 h. Use 3 h so
    # shortest-path quaternion interpolation follows their true rotation.
    export(files, start, end, 'giants', 10800, [('jupiter', 5), ('saturn', 6)])


def export(files, start, end, output, step, targets):
    result = dict(start=start, end=end, step=step, frame='J2000', observer='SUN',
                  units='km, km/s, xyzw', correction='NONE',
                  hashes={p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
                  bodies={})
    for name, target in targets:
        def state(timestamp):
            t = et(timestamp)
            position = spice.spkez(target, t, 'J2000', 'NONE', 10)[0]
            rotation = spice.pxform('IAU_' + name.upper(), 'J2000', t)
            return position, rotation

        rows = []
        for stamp in range(start, end+1, step):
            pv, matrix = state(stamp)
            q = spice.m2q(matrix)
            rows.append([*pv, *q[1:], q[0]])
        distance_error = rotation_error = 0
        for i, (a, b) in enumerate(zip(rows, rows[1:])):
            for u in (0.25, 0.5, 0.75):
                pv, matrix = state(start + (i+u)*step)
                distance_error = max(distance_error, math.dist(pv[:3], hermite(a,b,u,step)))
                q = slerp(np.array(a[6:]), np.array(b[6:]), u)
                rotation_error = max(rotation_error, float(np.max(np.abs(spice.q2m(np.roll(q,1))-matrix))))
        print(name, distance_error, rotation_error, flush=True)
        if distance_error > 0.5 or rotation_error > 1e-5:
            raise ValueError('Interpolation exceeds tolerance')
        result['bodies'][name] = dict(target=target, maxErrorKm=distance_error,
                                      maxRotationElementError=rotation_error, rows=rows)
    (ROOT / 'data' / (output + '.json')).write_text(json.dumps(result, separators=(',', ':')), encoding='utf8')


if __name__ == '__main__':
    main()
