"""IAU_MOON orientation cache and direct SPICE surface reference cases."""
import json
import hashlib
import sys
from datetime import datetime, timezone
from pathlib import Path
import numpy as np
import spiceypy as spice

ROOT = Path(__file__).resolve().parents[1]

def et(stamp):
    return spice.str2et(datetime.fromtimestamp(stamp, timezone.utc).strftime('%Y-%m-%dT%H:%M:%S'))

def slerp(a, b, t):
    dot = np.dot(a, b)
    if dot < 0:
        b, dot = -b, -dot
    angle = np.arccos(np.clip(dot, -1, 1))
    if angle < 1e-8:
        return a
    return (np.sin((1-t)*angle)*a + np.sin(t*angle)*b) / np.sin(angle)

def main():
    kernels = Path(sys.argv[1])
    files = [kernels / name for name in ['naif0012.tls', 'pck00011.tpc', 'de440s.bsp']]
    for path in files:
        spice.furnsh(str(path))
    source = json.loads((ROOT / 'data/ephemeris.json').read_text())
    start, end, step = int(source['start_unix']), int(source['end_unix']), 3600
    quaternions = [spice.m2q(spice.pxform('IAU_MOON', 'J2000', et(stamp))) for stamp in range(start, end+1, step)]
    maximum = 0.0
    for i in range(len(quaternions)-1):
        for u in [0.25, 0.5, 0.75]:
            expected = spice.pxform('IAU_MOON', 'J2000', et(start+(i+u)*step))
            actual = spice.q2m(slerp(quaternions[i], quaternions[i+1], u))
            maximum = max(maximum, float(np.max(np.abs(actual-expected))))
    if maximum > 1e-5:
        raise RuntimeError(f'Rotation matrix interpolation error {maximum}')
    references = []
    for stamp, lat, lon in [(start+1234, 0, 0), (start+1234567, 0, 90), (start+2345678, 45, -70), (start+3456789, -80, 175)]:
        rotation = spice.pxform('IAU_MOON', 'J2000', et(stamp))
        p, l = np.radians([lat, lon])
        up = np.array([np.cos(p)*np.cos(l), np.cos(p)*np.sin(l), np.sin(p)])
        east = np.array([-np.sin(l), np.cos(l), 0])
        north = np.cross(up, east)
        offset = rotation @ (up * 1737.402)
        earth = spice.spkpos('EARTH', et(stamp), 'J2000', 'NONE', 'MOON')[0] - offset
        sun = spice.spkpos('SUN', et(stamp), 'J2000', 'NONE', 'MOON')[0] - offset
        def horizontal(vector):
            direction = vector / np.linalg.norm(vector)
            return [float(np.degrees(np.arcsin(np.dot(direction, rotation @ up)))),
                    float(np.degrees(np.arctan2(np.dot(direction, rotation @ east), np.dot(direction, rotation @ north))) % 360)]
        references.append({'stamp': stamp, 'lat': lat, 'lon': lon, 'offset': offset.tolist(),
                           'earth_horizontal': horizontal(earth), 'sun_horizontal': horizontal(sun),
                           'earth_diameter_deg': float(np.degrees(2*np.arcsin(6371/np.linalg.norm(earth))))})
    result = {'frame': 'IAU_MOON', 'to': 'J2000', 'start_unix': start, 'end_unix': end, 'step_seconds': step,
              'quaternions_xyzw': [[float(q[1]), float(q[2]), float(q[3]), float(q[0])] for q in quaternions],
              'kernel_sha256': {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
              'max_matrix_element_error': maximum, 'references': references}
    (ROOT / 'data/lunar_orientation.json').write_text(json.dumps(result, separators=(',', ':')), encoding='utf-8')
    print('Maximum matrix element error:', maximum)

if __name__ == '__main__':
    main()
