#!/usr/bin/env python3
"""R51 A line: export a capture build of the text fixtures and photograph it.

Re-runnable end to end:
  python tools/r51_text_capture.py --godot <Godot console exe> --appdata <scratch dir> --label after
  python tools/r51_text_capture.py --godot <...> --appdata <...> --label before --rev 586b2ff

1. Copies the project (or, with --rev, that git revision plus the four R51
   capture files from this checkout) into <appdata>/proj-<label>, never the
   repository itself. In the copy only: the main scene becomes
   scenes/debug/ContentR51TextShowcase.tscn and the Web preset stops
   excluding scripts/debug and scenes/debug.
2. Imports twice and exports the "Web" preset with Godot's APPDATA and
   LOCALAPPDATA pointed at <appdata> (the Web export templates must be at
   <appdata>/roaming/Godot/export_templates/4.7.2.stable/).
3. Serves the export on 127.0.0.1:<port> (A line: 8153) and runs
   tools/r51_text_capture.cjs (headless Chromium, SwiftShader only).
   Screenshots and r51-text-capture.json go to <out>/<label>/.
4. Deletes the project copy and the export (--keep keeps them).
"""
from __future__ import annotations

import argparse
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CAPTURE_FILES = [
    "scripts/debug/content_r51_fixtures.gd",
    "scripts/debug/content_r51_text_audit.gd",
    "scripts/debug/content_r51_text_showcase.gd",
    "scenes/debug/ContentR51TextShowcase.tscn",
]
SKIP = {".git", "docs", "export", ".audit-tmp", "node_modules", ".playwright-cli"}


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def copy_project(target: Path, rev: str | None) -> None:
    if target.exists():
        shutil.rmtree(target)
    if rev:
        data = subprocess.run(["git", "archive", "--format=tar", rev], cwd=ROOT, capture_output=True, check=True).stdout
        with tarfile.open(fileobj=io.BytesIO(data)) as archive:
            members = [m for m in archive.getmembers() if m.name.split("/")[0] not in SKIP]
            archive.extractall(target, members=members, filter="data")
        for rel in CAPTURE_FILES:
            (target / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / rel, target / rel)
        if (ROOT / ".godot").exists():
            shutil.copytree(ROOT / ".godot", target / ".godot")
    else:
        shutil.copytree(ROOT, target, ignore=lambda d, names: [n for n in names if Path(d) == ROOT and n in SKIP])
    project = target / "project.godot"
    text = project.read_text(encoding="utf-8")
    text, count = re.subn(r'^run/main_scene=.*$', 'run/main_scene="res://scenes/debug/ContentR51TextShowcase.tscn"', text, flags=re.M)
    if count != 1:
        raise SystemExit("main scene setting not found in the copy")
    project.write_text(text, encoding="utf-8")
    presets = target / "export_presets.cfg"
    text = presets.read_text(encoding="utf-8")
    first = text.index("[preset.1]")
    web = text[:first].replace("scripts/debug/**,", "").replace("scenes/debug/**,", "")
    presets.write_text(web + text[first:], encoding="utf-8")


def export(godot: Path, project: Path, build: Path, env: dict[str, str], log: Path) -> None:
    with log.open("a", encoding="utf-8") as stream:
        for _ in range(2):
            subprocess.run([str(godot), "--headless", "--import", "--path", str(project)], env=env, stdout=stream, stderr=subprocess.STDOUT)
        if build.exists():
            shutil.rmtree(build)
        build.mkdir(parents=True)
        result = subprocess.run([str(godot), "--headless", "--path", str(project), "--export-release", "Web", str(build / "index.html")], env=env, stdout=stream, stderr=subprocess.STDOUT)
    if result.returncode != 0 or not (build / "index.pck").exists():
        raise SystemExit(f"Web export failed ({result.returncode}); see {log}")


def capture(build: Path, port: int, out: Path, label: str, playwright: str | None) -> int:
    server = ThreadingHTTPServer(("127.0.0.1", port), partial(Quiet, directory=str(build)))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        node_env = os.environ.copy()
        node_env.setdefault("PLAYWRIGHT_BROWSERS_PATH", str(Path(os.environ.get("LOCALAPPDATA", "")) / "ms-playwright"))
        node_env.update({"R51_URL": f"http://127.0.0.1:{port}/", "R51_OUT": str(out), "R51_LABEL": label})
        if playwright:
            node_env["R51_PLAYWRIGHT"] = playwright
        return subprocess.run(["node", str(ROOT / "tools" / "r51_text_capture.cjs")], cwd=ROOT, env=node_env).returncode
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--appdata", required=True, type=Path, help="scratch folder holding roaming/ and local/")
    parser.add_argument("--label", default="after")
    parser.add_argument("--rev", default=None, help="git revision to photograph instead of this checkout")
    parser.add_argument("--port", type=int, default=8153)
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "content" / "r51" / "a")
    parser.add_argument("--playwright", default=None)
    parser.add_argument("--skip-export", action="store_true")
    parser.add_argument("--keep", action="store_true")
    args = parser.parse_args()
    scratch = args.appdata.resolve()
    env = os.environ.copy()
    env["APPDATA"] = str(scratch / "roaming")
    env["LOCALAPPDATA"] = str(scratch / "local")
    for key in ("APPDATA", "LOCALAPPDATA"):
        Path(env[key]).mkdir(parents=True, exist_ok=True)
    project = scratch / f"proj-{args.label}"
    build = scratch / f"web-{args.label}"
    try:
        if not args.skip_export:
            copy_project(project, args.rev)
            export(args.godot, project, build, env, scratch / f"r51-export-{args.label}.log")
        return capture(build, args.port, args.out.resolve(), args.label, args.playwright)
    finally:
        if not args.keep:
            for folder in (project, build):
                if folder.exists():
                    shutil.rmtree(folder, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
