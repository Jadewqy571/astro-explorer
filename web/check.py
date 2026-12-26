"""Optional browser smoke test. Requires Python Playwright and Edge."""
from datetime import datetime, timedelta, timezone
import math
import re
from threading import Thread

from playwright.sync_api import sync_playwright
from serve import ThreadingHTTPServer, Viewer

with ThreadingHTTPServer(("127.0.0.1", 0), Viewer) as server, sync_playwright() as pw:
    Thread(target=server.serve_forever, daemon=True).start()
    browser = pw.chromium.launch(channel="msedge")
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("console", lambda msg: errors.append(msg.text)
            if msg.type == "error" and "Shader Error" in msg.text else None)
    page.goto(f"http://127.0.0.1:{server.server_port}/")
    page.wait_for_function("points.length>0", timeout=5000)
    for button in page.locator("nav button").all()[::-1]:
        button.click()
        page.wait_for_function("!frame")
        assert page.evaluate("paths[group].flat().every(id=>visible.has(id))")
    x, y = page.evaluate("visible.get(26246)")
    page.mouse.click(x, y)
    assert page.inner_text("h2") == "参宿二"
    page.click("#measure")
    assert "另一颗星" in page.inner_text("#angle")
    old = page.evaluate("ra")
    page.mouse.move(500, 300)
    page.mouse.down()
    page.mouse.move(560, 300)
    page.mouse.up()
    assert page.evaluate("ra") != old
    page.fill("form input", "天狼星")
    page.press("form input", "Enter")
    assert page.inner_text("h2") == "天狼星"
    # Compare the rendered chord-based result against the spherical cosine rule.
    catalog = page.request.get(page.url + "stars.json").json()["stars"]
    a, b = [next(s for s in catalog if s["id"] == key) for key in (26246, 32263)]
    d1, d2 = [math.radians(s["dec_degrees"]) for s in (a, b)]
    delta = math.radians(15 * (a["ra_hours"] - b["ra_hours"]))
    cosine = math.sin(d1)*math.sin(d2) + math.cos(d1)*math.cos(d2)*math.cos(delta)
    angle = f"与参宿二相距 {math.degrees(math.acos(cosine)):.3f}°"
    assert page.inner_text("#angle") == angle
    page.click("#plus")
    assert page.inner_text("#angle") == angle
    assert page.evaluate("fov") < 34
    page.evaluate("zoom(.05)")
    page.wait_for_function("!frame")
    assert not page.evaluate("visible.has(26246)")
    page.click("#fitPair")
    page.wait_for_function("!frame")
    for key in (26246, 32263):
        x, y = page.evaluate("id => visible.get(id)", key)
        assert page.evaluate("([x,y]) => document.elementFromPoint(x,y).id === 'sky'", [x, y])
    assert page.inner_text("#angle") == angle
    page.fill("form input", "织女星")
    page.press("form input", "Enter")
    before = page.evaluate("[ra,dec,fov]")
    page.click("#fitPair")
    assert "无法同屏" in page.inner_text("#fitPair")
    assert page.evaluate("[ra,dec,fov]") == before
    page.click("#measure")
    assert not page.inner_text("#angle")
    assert not page.is_visible("#fitPair")
    page.fill("form input", "天狼星")
    page.press("form input", "Enter")
    page.click("#mode")
    page.wait_for_selector("#marker", timeout=7000)
    snapshot = page.request.get(page.url + "snapshot.json").json()
    def check_lunar_altitude(sample):
        # Project the Moon-to-Earth vector onto the rotated prime meridian.
        x, y, z, w = sample["moon"]
        axis = (1-2*(y*y+z*z), 2*(x*y+w*z), 2*(x*z-w*y))
        moon = sample["moon_earth"]
        vertical = -sum(a*b for a, b in zip(axis, moon))
        horizontal = math.sqrt(math.hypot(*moon)**2 - vertical**2)
        altitude = math.degrees(math.atan2(vertical - 1737.402, horizontal))
        assert page.inner_text("#earthAltitude") == f"{altitude:.2f}°"
        # Independent rotation matrix columns for local east and north at 0°.
        east = (2*(x*y-w*z), 1-2*(x*x+z*z), 2*(y*z+w*x))
        north = (2*(x*z+w*y), 2*(y*z-w*x), 1-2*(x*x+y*y))
        e, n = (-sum(a*b for a,b in zip(direction, moon)) for direction in (east, north))
        azimuth = math.degrees(math.atan2(e, n)) % 360
        assert page.inner_text("#earthAzimuth") == f"{azimuth:.2f}°"
        distance = math.hypot(vertical - 1737.402, horizontal)
        radius = math.degrees(math.atan2(6371, math.sqrt(distance**2 - 6371**2)))
        dip = math.degrees(math.atan2(math.sqrt(1737.402**2 - 1737.4**2), 1737.4))
        assert page.inner_text("#earthLimbs") == (
            f"上缘 {altitude+dip+radius:.2f}° · 下缘 {altitude+dip-radius:.2f}°"
        )

    check_lunar_altitude(snapshot)
    # Independent cosine rule using the three sides of the Sun-Earth-Moon triangle.
    earth_sun = snapshot["earth_sun"]
    moon_earth = snapshot["moon_earth"]
    moon_sun = math.hypot(*(a+b for a,b in zip(earth_sun, moon_earth)))
    distance = math.hypot(*moon_earth)
    cosine = (distance**2 + moon_sun**2 - math.hypot(*earth_sun)**2) / (2*distance*moon_sun)
    illumination = page.inner_text("#moonLight")
    assert illumination.endswith(f"{50*(1+cosine):.1f}%")
    instant = datetime.fromtimestamp(snapshot["unix"], timezone.utc)
    assert page.inner_text("#snapshotTime") == instant.strftime("%Y-%m-%d %H:%M UTC")
    page.click("#snapshotTime")
    local = instant.astimezone(timezone(timedelta(hours=8)))
    assert page.inner_text("#snapshotTime") == local.strftime("%Y-%m-%d %H:%M 北京时间")

    epoch = page.url + "epoch/"
    stamp = int(snapshot["unix"])
    assert page.request.get(epoch + str(stamp)).json() == snapshot
    for boundary in (1767225600, 1830297600):
        assert page.request.get(epoch + str(boundary)).ok
    for invalid in (1767222000, 1830301200, stamp + 1):
        assert page.request.get(epoch + str(invalid)).status == 404
    original = page.inner_text("#separation")
    for button, days in [("nextDay", 1), ("prevDay", 0), ("prevDay", -1), ("initialTime", 0)]:
        page.click("#" + button)
        expected_time = (local + timedelta(days=days)).strftime("%Y-%m-%d %H:%M 北京时间")
        page.wait_for_function("t => document.querySelector('#snapshotTime').textContent === t",
                               arg=expected_time, timeout=5000)
        check_lunar_altitude(page.request.get(epoch + str(stamp + days*86400)).json())
        assert (page.inner_text("#separation") == original) == (days == 0)
        assert (page.inner_text("#moonLight") == illumination) == (days == 0)
    def jump(day, hour):
        page.click("#chooseTime")
        page.fill("#epochDate", day)
        page.select_option("#epochHour", str(hour))
        page.click("#jumpTime")
        page.wait_for_selector("#chooseTime:enabled", timeout=5000)

    jump("2027-01-01", 3)
    assert page.inner_text("#snapshotTime") == "2027-01-01 03:00 北京时间"
    page.click("#snapshotTime")
    assert page.inner_text("#snapshotTime") == "2026-12-31 19:00 UTC"
    page.click("#chooseTime")
    assert page.input_value("#epochDate") == "2026-12-31"
    assert page.input_value("#epochHour") == "19"
    page.click("#cancelTime")
    track = page.request.get(page.url + "track/" + str(stamp)).json()
    assert len(track) == 49 and track[0] == snapshot
    assert track[-1] == page.request.get(epoch + str(stamp + 48*3600)).json()
    page.click("#near")
    altitude = page.inner_text("#orbitInfo span")
    page.click("#playTime")
    page.wait_for_function("!document.querySelector('#snapshotTime').textContent.includes('19:00')", timeout=5000)
    page.click("#playTime")
    paused = page.inner_text("#snapshotTime")
    page.wait_for_timeout(300)
    assert page.inner_text("#snapshotTime") == paused
    assert page.inner_text("#orbitInfo span") == altitude
    page.click("#nextDay")
    page.wait_for_selector("#playTime:enabled")
    assert page.inner_text("#snapshotTime") == paused.replace("2026-12-31", "2027-01-01")
    jump("2027-12-29", 23)
    page.select_option("#rate", "24")
    page.click("#playTime")
    page.wait_for_selector("#timeError", timeout=15000)
    assert page.get_attribute("#playTime", "aria-pressed") == "false"
    assert page.inner_text("#snapshotTime") == "2028-01-01 00:00 UTC"
    jump("2028-01-01", 0)
    assert page.inner_text("#snapshotTime") == "2028-01-01 00:00 UTC"
    jump("2028-01-01", 1)
    assert page.inner_text("#snapshotTime") == "2028-01-01 00:00 UTC"
    assert "边界" in page.inner_text("#timeError")
    page.click("#initialTime")
    page.click("#snapshotTime")
    page.route("**/epoch/*", lambda route: route.fulfill(status=404), times=1)
    page.click("#prevDay")
    page.wait_for_selector("#timeError", timeout=3000)
    assert page.inner_text("#separation") == original
    assert page.inner_text("#snapshotTime") == local.strftime("%Y-%m-%d %H:%M 北京时间")
    page.click("#initialTime")
    assert not page.inner_text("#timeError")

    def diameters():
        text = page.inner_text("#diameters")
        return [float(value) for value in re.findall(r"([0-9.]+)°", text)]

    # At desktop reset the camera is 3.6 radii from the current center.
    expected = math.degrees(2 * math.asin(1 / 3.6))
    earth_view = diameters()
    assert abs(earth_view[0] - expected) < .00051
    assert .45 < earth_view[1] < .55
    # Direct DE440s + pck00011 SPICE vectors, halfway between samples at
    # 2027-01-01 03:00 UTC (inner) and 01:30 UTC (giants).
    reference = {
        "mercury": ([10685658.213, -59264248.445, -32766696.926], [.815966982, .540759321, .204394816]),
        "venus": ([-84216098.724, 58760092.439, 31768718.064], [.695027830, -.657578313, -.290735409]),
        "mars": ([-153440725.592, 173580620.951, 83755642.596], [-.105422310, -.908500960, -.404366347]),
        "jupiter": ([-597145767.130, 481439560.858, 220893865.342], [-.873964571, -.433040961, -.220593415]),
        "saturn": ([1364424621.109, 335103835.029, 79650400.202], [-.085930954, -.993036853, .080583370]),
    }
    states = page.evaluate('''async ids=>{
      const {planetAt}=await import('/inner.js')
      const inner=await (await fetch('/inner.json')).json()
      const giants=await (await fetch('/giants.json')).json()
      return ids.map(id=>{
        const cache=id in inner.bodies?inner:giants
        const time=cache===inner?'03:00':'01:30'
        const {position,attitude}=planetAt(cache,id,Date.parse('2027-01-01T'+time+'Z')/1000)
        return [position.toArray(),position.set(1,0,0).applyQuaternion(attitude).toArray()]
      })
    }''', list(reference))
    for (position, axis), (expected_pos, expected_axis) in zip(states, reference.values()):
        assert math.dist(position, expected_pos) < .1
        assert math.dist(axis, expected_axis) < 1e-5

    for body in ("mars", "venus", "mercury", "jupiter", "sun"):
        page.click("#visit-" + body)
        page.wait_for_selector("#visit-" + body + " img", timeout=6000)
        assert body.capitalize() in page.inner_text("#orbitInfo strong")
        assert page.is_visible("#solarDetail") and not page.is_visible("#lunarReading")
        assert abs(diameters()[0] - expected) < .00051
        if body == "mars":
            distance = page.inner_text("#solarDetail")
            page.click("#nextDay")
            page.wait_for_selector("#nextDay:enabled")
            assert page.inner_text("#solarDetail") != distance
            page.click("#initialTime")
            assert page.inner_text("#solarDetail") == distance
    page.set_viewport_size({"width": 390, "height": 800})
    page.wait_for_function("!document.querySelector('#destinations').open")
    assert diameters()[0] < 20
    page.set_viewport_size({"width": 1280, "height": 720})
    page.wait_for_selector("#visit-earth")
    assert abs(diameters()[0] - expected) < .00051
    page.click("#visit-earth")
    assert page.is_visible("#lunarReading") and diameters() == earth_view

    page.click("#flight")
    page.wait_for_selector("#flightHud")
    def ranges():
        return [int(x.replace(",", "")) for x in re.findall(r"([0-9,]+) km", page.inner_text("#flightRange"))]
    start = ranges()
    assert not page.is_visible("#earthGuide i")
    page.keyboard.press("1")
    page.keyboard.down("w")
    page.wait_for_function("v => document.querySelector('#flightRange').textContent !== v",
                           arg=page.inner_text("#flightRange"), timeout=3000)
    page.keyboard.up("w")
    assert ranges()[0] < start[0]
    page.keyboard.press("2")
    assert page.inner_text("#flightState") == "锁定月球"
    page.keyboard.press("f")
    assert page.inner_text("#flightState") == "自由飞行"
    page.mouse.move(640, 360)
    page.mouse.wheel(0, -100)
    page.wait_for_function("document.querySelector('#multiplier').textContent.includes('×1.5')", timeout=3000)
    for _ in range(3):
        page.mouse.wheel(0, -100)
    page.wait_for_function("document.querySelector('#multiplier').textContent.includes('×4')", timeout=3000)
    page.keyboard.press("h")
    assert not page.is_visible("#flightHud")
    page.keyboard.press("h")
    page.keyboard.press("Tab")
    page.wait_for_selector("#pilot", timeout=3000)
    page.check("#steady")
    page.click("#aimMoon")
    page.wait_for_timeout(200)
    page.keyboard.press("c")
    page.wait_for_function("document.querySelector('#multiplier').textContent.includes('巡航')", timeout=3000)
    page.wait_for_timeout(350)
    page.keyboard.press("x")
    assert page.inner_text("#speed") == "0 km/s"
    stopped = ranges()
    page.wait_for_timeout(180)
    assert ranges() == stopped
    assert stopped[1] < start[1]
    for _ in range(4):
        page.mouse.wheel(0, 100)
    page.wait_for_function("document.querySelector('#multiplier').textContent.endsWith('×1')", timeout=3000)
    page.keyboard.press("c")
    page.wait_for_function("document.querySelector('#flightState').textContent.includes('安全高度')", timeout=65000)
    assert ranges()[1] == 25
    assert page.inner_text("#speed") == "0 km/s"
    page.keyboard.press("Escape")
    page.click("#flight")
    page.click("#flight")
    page.keyboard.press("1")
    page.keyboard.down("Shift")
    page.keyboard.down("w")
    page.wait_for_function("document.querySelector('#flightState').textContent.includes('安全高度')", timeout=10000)
    page.keyboard.up("w")
    page.keyboard.up("Shift")
    assert ranges()[0] == 25
    page.keyboard.press("2")
    page.mouse.down()
    page.mouse.move(690, 372)
    page.mouse.up()
    assert page.inner_text("#flightState") == "自由飞行"
    page.keyboard.down("s")
    page.keyboard.press("Escape")
    page.wait_for_function("!document.pointerLockElement", timeout=3000)
    stopped = ranges()
    page.wait_for_timeout(150)
    assert ranges() == stopped
    page.keyboard.up("s")
    page.click("#flight")
    assert diameters() == earth_view
    # Complete an interplanetary trip from Earth and stop at the viewing radius.
    page.click("#flight")
    for key, body in [("4", "金星"), ("5", "水星"), ("6", "太阳"), ("7", "木星"), ("3", "火星")]:
        page.keyboard.press(key)
        assert page.inner_text("#flightState") == "锁定" + body
    page.keyboard.down("Shift")
    page.keyboard.press("c")
    page.wait_for_function("document.querySelector('#flightState').textContent.includes('已抵达火星')",
                           timeout=65000)
    page.keyboard.up("Shift")
    assert ranges() == [8813] and page.inner_text("#speed") == "0 km/s"
    assert not page.is_visible("#marsGuide i")
    page.keyboard.press("r")
    assert "Mars" in page.inner_text("#orbitInfo strong")
    assert abs(diameters()[0] - expected) < .00051
    page.click("#visit-earth")
    assert diameters() == earth_view
    # The initial line to Saturn is blocked by Earth. Cruise must detour
    # without clipping the Earth or stopping at the old 500 million km limit.
    page.click("#flight")
    page.keyboard.press("8")
    assert ranges()[0] > 1_000_000_000
    page.keyboard.down("Shift")
    page.keyboard.press("c")
    page.wait_for_function("document.querySelector('#flightState').textContent.includes('绕行地球')",
                           timeout=4000)
    page.wait_for_function("document.querySelector('#flightState').textContent.includes('已抵达土星')",
                           timeout=85000)
    page.keyboard.up("Shift")
    assert ranges() == [273690] and page.inner_text("#speed") == "0 km/s"
    page.keyboard.press("r")
    assert page.is_visible("#ringStart")
    page.wait_for_selector("#visit-saturn img")
    page.click("#home")
    before_pass = page.inner_text("#solarDetail")
    page.click("#playTime")
    page.click("#ringStart")
    assert page.get_attribute("#playTime", "aria-pressed") == "false"
    page.click("#ringPause")
    page.fill("#ringProgress", "500")
    assert page.inner_text("#ringHeight") == "距环面 0 km"
    assert page.inner_text("#ringPhase") == "卡西尼环缝"
    page.click("#flight")
    # Midpoint is 119,775 km from the center, inside the Cassini Division.
    assert ranges() == [119775 - 58232]
    assert page.inner_text("#ringRange") == "卡西尼环缝 · 环面附近"
    page.keyboard.down("w")
    page.wait_for_function("document.querySelector('#speed').textContent !== '0 km/s'")
    assert 0 < int(page.inner_text("#speed").split()[0].replace(",", "")) < 1600
    page.keyboard.up("w")
    page.keyboard.press("x")
    page.keyboard.press("r")
    assert "Saturn" in page.inner_text("#orbitInfo strong")
    page.click("#initialTime")
    page.click("#ringStart")
    page.fill("#ringProgress", "990")
    assert page.inner_text("#ringPhase") == "已穿过环面"
    page.click("#ringPause")
    page.wait_for_selector("#ringPanel", state="hidden", timeout=3000)
    assert page.inner_text("#solarDetail") != before_pass
    page.click("#home")
    assert page.inner_text("#solarDetail") == before_pass
    page.click("#visit-earth")
    assert not page.is_visible("#ringStart")
    page.click("#marker")
    page.wait_for_function("document.querySelector('strong').textContent.includes('Moon')", timeout=8000)
    assert page.inner_text("#moonLight") == illumination
    moon_view = diameters()
    assert abs(moon_view[1] - expected) < .00051
    assert 1.7 < moon_view[0] < 2
    page.click("#near")
    assert abs(diameters()[1] - math.degrees(2 * math.asin(1 / (3.6 * .8)))) < .00051
    page.mouse.move(640,360)
    page.mouse.down()
    page.mouse.move(760,340)
    page.mouse.up()
    page.click("#home")
    assert diameters() == moon_view
    page.click("#earth")
    page.wait_for_function("document.querySelector('strong').textContent.includes('Earth')", timeout=8000)
    assert diameters() == earth_view
    page.click("#playTime")
    page.click("#mode")
    assert page.get_attribute("#playTime", "aria-pressed") == "false"
    assert page.inner_text("h2") == "天狼星"
    page.set_viewport_size({"width": 390, "height": 800})
    page.click("nav button:first-child")
    assert not page.is_visible("aside")
    page.fill("form input", "参宿二")
    page.press("form input", "Enter")
    page.click("#measure")
    page.fill("form input", "天狼星")
    page.press("form input", "Enter")
    page.click("#fitPair")
    page.wait_for_function("!frame")
    assert not page.is_visible("aside")
    x, y = page.evaluate("visible.get(32263)")
    page.mouse.click(x, y)
    assert page.is_visible("aside") and page.inner_text("#angle") == angle
    # Inject a different instant to exercise date rollover independently of the bundled snapshot.
    snapshot["unix"] = datetime(2026, 12, 31, 19, 30, tzinfo=timezone.utc).timestamp()
    # Orthogonal Moon-to-Earth and Moon-to-Sun vectors give a half-lit disk.
    snapshot["moon"] = [0, 0, 0, 1]
    snapshot["moon_earth"] = [384400, 0, 0]
    snapshot["earth_sun"] = [-384400, -149600000, 0]
    page.route("**/snapshot.json", lambda route: route.fulfill(json=snapshot))
    page.reload()
    page.click("#mode")
    page.wait_for_selector("#snapshotTime", timeout=7000)
    assert page.inner_text("#snapshotTime") == "2026-12-31 19:30 UTC"
    page.click("#snapshotTime")
    assert page.inner_text("#snapshotTime") == "2027-01-01 03:30 北京时间"
    page.click("#snapshotTime")
    assert page.inner_text("#snapshotTime") == "2026-12-31 19:30 UTC"
    assert page.inner_text("#moonLight").endswith("50.0%")
    for site, altitude in [("0", "-90.00°"), ("90", "-0.26°"), ("-90", "-0.26°"), ("180", "90.00°")]:
        page.select_option("#lunarSite", site)
        assert page.inner_text("#earthAltitude") == altitude
        bearing = {"90": "90.00°", "-90": "270.00°"}.get(site, "未定义")
        assert page.inner_text("#earthAzimuth") == bearing
        expected = {"0": "完全遮挡", "180": "完整可见"}.get(site, "部分可见")
        assert page.inner_text("#earthVisibility") == expected
        if site in ("90", "-90"):
            assert page.inner_text("#earthLimbs") == "上缘 0.78° · 下缘 -1.12°"
    assert page.locator("#lunarReading").bounding_box()["width"] < 390
    page.click("#snapshotTime")
    page.click("#chooseTime")
    assert "08:00" in page.inner_text("#epochRange")
    assert page.locator("#epochPicker").evaluate("el => el.scrollWidth <= el.clientWidth")
    page.press("#epochDate", "Escape")
    assert not page.is_visible("#epochPicker")
    assert not page.is_visible("#visit-mars")
    page.click("#destinations summary")
    page.click("#visit-mars")
    assert "Mars" in page.inner_text("#orbitInfo strong")
    assert not page.is_visible("#visit-mars")
    page.click("#destinations summary")
    page.click("#visit-saturn")
    page.click("#ringStart")
    assert page.locator("#ringPanel").evaluate("el=>el.scrollWidth <= el.clientWidth")
    page.keyboard.press("Escape")
    assert not page.is_visible("#ringPanel")
    page.goto(f"http://127.0.0.1:{server.server_port}/#saturn")
    page.reload()
    page.wait_for_selector("#ringStart", timeout=8000)
    assert "Saturn" in page.inner_text("#orbitInfo strong")
    assert not page.is_visible("#ringPanel")
    assert not errors, errors
    browser.close()
    server.shutdown()
    print("Sky viewer smoke test passed")
