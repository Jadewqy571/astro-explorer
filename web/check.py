"""Optional browser smoke test. Requires Python Playwright and Edge."""
from threading import Thread

from playwright.sync_api import sync_playwright
from serve import ThreadingHTTPServer, Viewer

with ThreadingHTTPServer(("127.0.0.1", 0), Viewer) as server, sync_playwright() as pw:
    Thread(target=server.serve_forever, daemon=True).start()
    browser = pw.chromium.launch(channel="msedge")
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.goto(f"http://127.0.0.1:{server.server_port}/")
    page.wait_for_function("points.length>0", timeout=5000)
    for button in page.locator("nav button").all()[::-1]:
        button.click()
        page.wait_for_function("!frame")
        assert page.evaluate("paths[group].flat().every(id=>visible.has(id))")
    x, y = page.evaluate("visible.get(26246)")
    page.mouse.click(x, y)
    assert page.inner_text("h2") == "参宿二"
    old = page.evaluate("ra")
    page.mouse.move(500, 300)
    page.mouse.down()
    page.mouse.move(560, 300)
    page.mouse.up()
    assert page.evaluate("ra") != old
    page.fill("input", "天狼星")
    page.press("input", "Enter")
    assert page.inner_text("h2") == "天狼星"
    page.click("#plus")
    assert page.evaluate("fov") < 34
    page.set_viewport_size({"width": 390, "height": 800})
    page.click("nav button:first-child")
    assert not page.is_visible("aside")
    assert not errors, errors
    browser.close()
    server.shutdown()
    print("Sky viewer smoke test passed")
