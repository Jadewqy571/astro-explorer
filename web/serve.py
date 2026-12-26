"""Serve only the public sky viewer assets on loopback."""
import json
import webbrowser
from functools import lru_cache
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
FILES = {
    "/saturn.js": (HERE / "saturn.js", "text/javascript"),
    "/giants.json": (HERE.parent / "data/giants.json", "application/json"),
    "/textures/2k_saturn_ring_alpha.png": (HERE / "textures/2k_saturn_ring_alpha.png", "image/png"),
    "/inner.js": (HERE / "inner.js", "text/javascript"),
    "/inner.json": (HERE.parent / "data/inner.json", "application/json"),
    "/flight.js": (HERE / "flight.js", "text/javascript"),
    "/orbit.js": (HERE / "orbit.js", "text/javascript"),
    "/three.module.min.js": (HERE / "three.module.min.js", "text/javascript"),
    "/snapshot.json": (HERE / "snapshot.json", "application/json"),
    **{f"/textures/2k_{name}.jpg": (HERE / f"textures/2k_{name}.jpg", "image/jpeg")
       for name in ("mercury", "venus_atmosphere", "mars", "sun", "earth_daymap", "jupiter", "saturn")},
    "/moon.jpg": (HERE.parent / "data/moon.jpg", "image/jpeg"),
    "/": (HERE / "index.html", "text/html; charset=utf-8"),
    "/sky.js": (HERE / "sky.js", "text/javascript; charset=utf-8"),
    "/stars.json": (HERE.parent / "data/stars.json", "application/json"),
    "/license": (HERE.parent / "data/HYG-LICENSE.md", "text/plain; charset=utf-8"),
}


@lru_cache(maxsize=1)
def tables():
    root = HERE.parent / "data"
    return tuple(json.loads((root / name).read_bytes())
                 for name in ("ephemeris.json", "lunar_orientation.json"))


def snapshot_at(unix):
    ephemeris, orientation = tables()
    indices = []
    for table in (ephemeris, orientation):
        index, remainder = divmod(unix - table["start_unix"], table["step_seconds"])
        if remainder or not table["start_unix"] <= unix <= table["end_unix"]:
            return None
        indices.append(int(index))
    i, j = indices
    states = ephemeris["states"]
    return dict(unix=unix, moon=orientation["quaternions_xyzw"][j],
                moon_earth=states["moon_earth"][i][:3], earth_sun=states["earth_sun"][i][:3])


class Viewer(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith(("/epoch/", "/track/")):
            stamp = self.path[7:]
            if not (len(stamp) == 10 and stamp.isdecimal()):
                return self.send_error(400)
            sample = snapshot_at(int(stamp))
            if sample is None:
                return self.send_error(404)
            if self.path.startswith("/track/"):
                # Two days per request, including both endpoints.
                track = [sample]
                for hour in range(1, 49):
                    following = snapshot_at(int(stamp) + hour * 3600)
                    if following is None:
                        break
                    track.append(following)
                return self.reply(json.dumps(track).encode(), "application/json")
            return self.reply(json.dumps(sample).encode(), "application/json")
        if self.path not in FILES:
            return self.send_error(404)
        path, mime = FILES[self.path]
        if not path.is_file():
            return self.send_error(404)
        self.reply(path.read_bytes(), mime)

    def reply(self, data, mime):
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    with ThreadingHTTPServer(("127.0.0.1", 0), Viewer) as server:
        url = f"http://127.0.0.1:{server.server_port}/"
        print(url, flush=True)
        webbrowser.open(url)
        server.serve_forever()
