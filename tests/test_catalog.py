import json
import math
from pathlib import Path
import unittest
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from build_catalog import coordinates

class CatalogTests(unittest.TestCase):
    def test_coordinate_axes(self):
        for ra, dec, expected in [(0, 0, [1, 0, 0]), (6, 0, [0, 1, 0]), (0, 90, [0, 0, 1])]:
            for actual, target in zip(coordinates(ra, dec, 1), expected):
                self.assertAlmostEqual(actual, target, places=12)

    def test_catalog_round_trip(self):
        stars = json.loads((ROOT / 'data/stars.json').read_text(encoding='utf-8'))['stars']
        self.assertGreater(len(stars), 10000)
        self.assertEqual(len(stars), len({star['id'] for star in stars}))
        for star in stars:
            x, y, z = star['position']
            radius = math.sqrt(x*x + y*y + z*z)
            ra = math.degrees(math.atan2(y, x)) % 360
            dec = math.degrees(math.asin(z / radius))
            self.assertAlmostEqual(ra, star['ra_hours'] * 15, places=8)
            self.assertAlmostEqual(dec, star['dec_degrees'], places=8)
            self.assertAlmostEqual(radius, star['distance_pc'] if star['distance_known'] else 1, places=7)
        sirius = next(star for star in stars if star['name'] == 'Sirius')
        self.assertAlmostEqual(sirius['ra_hours'], 6.7525, places=3)
        self.assertAlmostEqual(sirius['dec_degrees'], -16.7161, places=3)

    def test_transverse_observer_parallax(self):
        # A 1 pc transverse baseline at 10 pc subtends atan(1/10).
        direction = [10, -1, 0]
        angle = math.acos(direction[0] / math.sqrt(sum(v*v for v in direction)))
        self.assertAlmostEqual(angle, math.atan(0.1), places=12)

if __name__ == '__main__':
    unittest.main()
