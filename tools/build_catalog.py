"""Build a compact HYG 4.1 sample using only the Python standard library."""
import csv
import hashlib
import json
import math
from pathlib import Path
import sys
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://raw.githubusercontent.com/astronexus/HYG-Database/main/hyg/CURRENT/hygdata_v41.csv'

def coordinates(ra_hours, dec_degrees, distance):
    ra = math.radians(ra_hours * 15)
    dec = math.radians(dec_degrees)
    return [distance * math.cos(dec) * math.cos(ra),
            distance * math.cos(dec) * math.sin(ra), distance * math.sin(dec)]

def build(path):
    stars = []
    with path.open(encoding='utf-8') as stream:
        for row in csv.DictReader(stream):
            if row['id'] == '0':
                continue
            distance, magnitude = float(row['dist']), float(row['mag'])
            if magnitude > 7 and not 0 < distance < 20:
                continue
            known = 0 < distance < 100000
            stars.append({'id': int(row['id']), 'name': row['proper'] or row['bf'] or 'HIP ' + row['hip'],
                          'position': coordinates(float(row['ra']), float(row['dec']), distance if known else 1),
                          'distance_known': known, 'distance_pc': distance if known else None,
                          'mag': magnitude, 'ci': float(row['ci'] or 0.65),
                          'ra_hours': float(row['ra']), 'dec_degrees': float(row['dec'])})
    result = {'source': URL, 'source_sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
              'catalog': 'HYG 4.1', 'epoch': 'J2000.0', 'license': 'CC BY-SA 4.0',
              'selection': 'V <= 7 or 0 < distance < 20 pc; excludes Sun', 'stars': stars}
    (ROOT / 'data/stars.json').write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    print(f'Built {len(stars)} stars')

if __name__ == '__main__':
    if len(sys.argv) > 1:
        build(Path(sys.argv[1]))
    else:
        temporary = ROOT / 'data/source.tmp'
        urllib.request.urlretrieve(URL, temporary)
        build(temporary)
        temporary.unlink()
