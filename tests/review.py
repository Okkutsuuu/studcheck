#!/usr/bin/env python3
"""Four faults an outside review found in an earlier version, so that they stay repaired. Free: a pretend AI answers.  python3 tests/review.py"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

FAKE = '''#!/usr/bin/env python3
import json, os, sys
content = json.load(sys.stdin)["message"]["content"]
image = any(x.get("type") == "image" for x in content)
with open(os.environ["STUDCHECK_TEST_CALLS"], "a") as log:
    print("image" if image else "text", file=log)
answer = [] if image else {"right_hints": [], "claims": []}
print(json.dumps({"type": "result", "result": json.dumps(answer), "total_cost_usd": 0}))
'''


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--repo", type=Path, default=Path.cwd())
    repo = ap.parse_args().repo.resolve()
    if not (repo / "studcheck.py").is_file():
        ap.error("Run from a StudCheck checkout or pass --repo DIR")
    if not ((repo / "bin/rbx-headless").is_file() or shutil.which("rbx-headless")):
        ap.error("Install rbx-headless 0.6.1 in bin/ or on PATH")
    failures = []

    def check(title, ok, evidence):
        if not ok:
            failures.append(title)
        print(("PASS " if ok else "FAIL ") + title + "  |  " + evidence, flush=True)

    with tempfile.TemporaryDirectory(prefix="studcheck-review-") as d:
        root = Path(d)
        fake = root / "claude"
        fake.write_text(FAKE)
        fake.chmod(0o700)
        calls = root / "calls"
        env = dict(os.environ, PATH=str(root) + os.pathsep + os.environ["PATH"],
                   STUDCHECK_TEST_CALLS=str(calls))
        if shutil.which("claude", path=env["PATH"]) != str(fake):
            raise SystemExit("Could not select the offline stand-in")

        def run(fixture, folder, *args):
            out = root / folder
            calls.write_text("")
            proc = subprocess.run(
                [sys.executable, str(repo / "studcheck.py"), str(repo / "tests" / fixture),
                 "--out", str(out), *map(str, args)],
                cwd=repo, env=env, capture_output=True, text=True, timeout=360)
            report = out / "report.json"
            data = json.loads(report.read_text()) if report.exists() else {}
            if proc.returncode not in (0, 1) or proc.stderr.strip() or not data:
                print((proc.stdout + proc.stderr).strip()[-420:])
            return proc.returncode, data, calls.read_text().splitlines()

        city = "maps/city/broken1.rbxl"
        rc, data, calls1 = run(city, "control", "--judge", "--pictures", "3")
        check("Fresh city run exercises both readers", rc in (0, 1) and
              {"image", "text"} <= set(calls1), str(calls1))

        rc, data, _ = run("tiny/12.rbxl", "fall", "--judge", "--no-pictures")
        kinds = {f["kind"] for f in data.get("found", [])}
        check("A falling part survives a judged run", rc == 1 and "FALLS" in kinds,
              f"exit {rc}, report present {bool(data)}, findings {sorted(kinds)}")

        plan = root / "rules.json"
        plan.write_text(json.dumps([{"thing": "Unicorn", "count": 1}]))
        rc, data, _ = run("tiny/4.rbxl", "count", "--plan", plan, "--no-pictures")
        check("A required count of one fails when zero exist", rc == 1 and
              any(f["kind"] == "PLAN" for f in data.get("found", [])),
              f"exit {rc}, findings {len(data.get('found', []))}")

        plan.write_text(json.dumps([{"thing": "ExtractorHood", "above": "Stove"}]))
        rc, data, calls2 = run(city, "repeat", "--plan", plan, "--judge", "--no-pictures")
        flags = [f["sure"] for f in data.get("found", [])
                 if f["kind"] == "PLAN" and f["name"] == "ExtractorHood"]
        check("A measured plan violation remains FIX when the reader disagrees",
              rc == 1 and True in flags and "text" in calls2, f"PLAN sure flags {flags}, calls {calls2}")

        rc, data, calls3 = run(city, "repeat", "--plan", plan, "--judge", "--pictures", "3")
        check("Adding images after a text-only check invokes the image reader",
              rc in (0, 1) and "image" in calls3 and bool(data.get("views")),
              f"image calls {calls3.count('image')}, views {len(data.get('views', []))}")
    print(f"{len(failures)} failed checks")
    return int(bool(failures))


if __name__ == "__main__":
    sys.exit(main())
