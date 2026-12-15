"""Serve only the public sky viewer assets on loopback."""
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
FILES = {
    "/orbit.js": (HERE / "orbit.js", "text/javascript"),
    "/three.module.min.js": (HERE / "three.module.min.js", "text/javascript"),
    "/snapshot.json": (HERE / "snapshot.json", "application/json"),
    "/earth.jpg": (HERE.parent / "data/earth.jpg", "image/jpeg"),
    "/moon.jpg": (HERE.parent / "data/moon.jpg", "image/jpeg"),
    "/": (HERE / "index.html", "text/html; charset=utf-8"),
    "/sky.js": (HERE / "sky.js", "text/javascript; charset=utf-8"),
    "/stars.json": (HERE.parent / "data/stars.json", "application/json"),
    "/license": (HERE.parent / "data/HYG-LICENSE.md", "text/plain; charset=utf-8"),
}


class Viewer(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in FILES:
            return self.send_error(404)
        path, mime = FILES[self.path]
        if not path.is_file():
            return self.send_error(404)
        data = path.read_bytes()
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
