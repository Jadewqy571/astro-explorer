"""Export a bounded SPICE state cache and validate Hermite interpolation."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import spiceypy as spice

ROOT = Path(__file__).resolve().parents[1]

def hermite(a, b, fraction, step):
    u = fraction
    return [(2*u**3-3*u*u+1)*a[i] + (u**3-2*u*u+u)*step*a[i+3]
            + (-2*u**3+3*u*u)*b[i] + (u**3-u*u)*step*b[i+3] for i in range(3)]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('kernels', type=Path)
    args = parser.parse_args()
    files = [args.kernels / name for name in ['naif0012.tls', 'de440s.bsp']]
    for file in files:
        spice.furnsh(str(file))
    start = datetime(2026, 11, 1, tzinfo=timezone.utc).timestamp()
    end = datetime(2027, 1, 1, tzinfo=timezone.utc).timestamp()
    step = 3600
    def state(target, observer, stamp):
        utc = datetime.fromtimestamp(stamp, timezone.utc).strftime('%Y-%m-%dT%H:%M:%S')
        return list(spice.spkezr(target, spice.str2et(utc), 'J2000', 'NONE', observer)[0])
    pairs = {'earth_sun': ('EARTH', 'SUN'), 'moon_earth': ('MOON', 'EARTH')}
    samples = {key: [state(*pair, stamp) for stamp in range(int(start), int(end)+1, step)]
               for key, pair in pairs.items()}
    errors = {}
    for key, pair in pairs.items():
        maximum = 0.0
        for index in range(len(samples[key])-1):
            for fraction in [0.25, 0.5, 0.75]:
                actual = state(*pair, start + (index+fraction)*step)
                estimate = hermite(samples[key][index], samples[key][index+1], fraction, step)
                error = sum((a-b)**2 for a, b in zip(actual, estimate))**0.5
                maximum = max(maximum, error)
        errors[key] = maximum
        if maximum > 0.01:
            raise RuntimeError(f'{key} interpolation exceeds 10 m: {maximum} km')
    result = {'frame': 'J2000', 'correction': 'NONE', 'units': 'km, km/s',
              'start_unix': start, 'end_unix': end, 'step_seconds': step,
              'kernel_sha256': {file.name: hashlib.sha256(file.read_bytes()).hexdigest() for file in files},
              'validation_max_error_km': errors,
              'reference': {key: state(*pair, start + 1234)[:3] for key, pair in pairs.items()},
              'states': samples}
    (ROOT / 'data/ephemeris.json').write_text(json.dumps(result, separators=(',', ':')), encoding='utf-8')
    print(json.dumps(errors))

if __name__ == '__main__':
    main()
