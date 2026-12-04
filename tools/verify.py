"""Run repository checks without requiring Godot on PATH. Standard library only."""
import argparse
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run_check(name, command, timeout):
    started = time.perf_counter()
    try:
        result = subprocess.run(command, cwd=ROOT, capture_output=True,
                                text=True, encoding="utf-8", errors="replace", timeout=timeout)
        output = result.stdout + result.stderr
        passed = result.returncode == 0 and not any(
            marker in output for marker in ("SCRIPT ERROR:", "ERROR:", "Traceback (most recent call last)"))
        code = result.returncode
    except subprocess.TimeoutExpired as exc:
        def decode(value):
            return value.decode("utf-8", errors="replace") if isinstance(value, bytes) else (value or "")
        output = decode(exc.stdout) + decode(exc.stderr) + "\nTIMEOUT"
        passed, code = False, None
    except OSError as exc:
        output, passed, code = str(exc), False, None
    return {"name": name, "passed": passed, "exit_code": code,
            "seconds": round(time.perf_counter() - started, 3), "output": output}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Executable path; otherwise GODOT, bundled runtime or PATH")
    parser.add_argument("--timeout", type=float, default=60, help="Seconds per check")
    parser.add_argument("--report", type=Path, help="Optional JSON report destination")
    args = parser.parse_args()
    if args.timeout <= 0 or not math.isfinite(args.timeout):
        parser.error("--timeout must be positive and finite")
    bundled = ROOT / "runtime" / "Godot.exe"
    engine = args.godot or os.environ.get("GODOT") or (str(bundled) if bundled.exists() else shutil.which("godot"))
    if not engine:
        parser.error("Godot not found; supply --godot or set GODOT")
    tests = sorted((ROOT / "tests").glob("test_*.gd"))
    if not tests:
        parser.error("No Godot tests discovered")
    commands = [("python/catalog", [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py", "-v"])]
    commands += [(p.stem, [engine, "--headless", "--path", str(ROOT), "--script", str(p)]) for p in tests]
    results = []
    for name, command in commands:
        result = run_check(name, command, args.timeout)
        results.append(result)
        print(f"{'PASS' if result['passed'] else 'FAIL'} {name} ({result['seconds']:.3f}s)", flush=True)
        if not result["passed"]:
            print(result["output"], flush=True)
    # Each phase is a fresh engine process; isolated files never touch user bookmarks.
    with tempfile.TemporaryDirectory(prefix="astro-restart-") as directory:
        bookmark = str(Path(directory) / "observations.json")
        for phase in ("save", "restore"):
            command = [engine, "--headless", "--path", str(ROOT), "--script",
                       str(ROOT / "tests" / "restart_workflow.gd"), "--", phase, bookmark]
            result = run_check("restart/" + phase, command, args.timeout)
            results.append(result)
            print(f"{'PASS' if result['passed'] else 'FAIL'} restart/{phase} ({result['seconds']:.3f}s)", flush=True)
            if not result["passed"]:
                print(result["output"], flush=True)
                break
    failed = sum(not r["passed"] for r in results)
    print(f"{len(results) - failed}/{len(results)} groups passed")
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps({"results": results, "failed": failed}, ensure_ascii=False, indent=2), encoding="utf-8")
    return int(failed > 0)


if __name__ == "__main__":
    sys.exit(main())
