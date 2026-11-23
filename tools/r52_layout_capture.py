#!/usr/bin/env python3
"""R52 C line: export a capture build of the layout fixtures and photograph it.

Re-runnable end to end:
  python tools/r52_layout_capture.py --godot <Godot console exe> --appdata <scratch dir>

Reuses the R51 exporter (tools/r51_text_capture.py): copies this checkout into
<appdata>/proj-<label> (never the repository itself), and in the copy only
sets the main scene to scenes/debug/ContentR52LayoutShowcase.tscn and lets the
Web preset keep scripts/debug and scenes/debug. Imports twice and exports
"Web" with APPDATA/LOCALAPPDATA pointed at <appdata> (the Web export templates
must be at <appdata>/roaming/Godot/export_templates/4.7.2.stable/). Serves it
on 127.0.0.1:<port> (C line: 8159) and runs tools/r52_layout_capture.cjs
(headless Chromium, SwiftShader only). Screenshots and r52-layout-capture.json
go to <out>/. The project copy and the export are deleted afterwards (--keep
keeps them).
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import threading
from functools import partial
from http.server import ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import r51_text_capture as r51  # noqa: E402

SCENE = "res://scenes/debug/ContentR52LayoutShowcase.tscn"


def copy_project(target: Path) -> None:
    r51.copy_project(target, None)
    project = target / "project.godot"
    text = project.read_text(encoding="utf-8")
    text, count = re.subn(r'^run/main_scene=.*$', f'run/main_scene="{SCENE}"', text, flags=re.M)
    if count != 1:
        raise SystemExit("main scene setting not found in the copy")
    project.write_text(text, encoding="utf-8")


def capture(build: Path, port: int, out: Path, playwright: str | None) -> int:
    server = ThreadingHTTPServer(("127.0.0.1", port), partial(r51.Quiet, directory=str(build)))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        node_env = os.environ.copy()
        node_env.setdefault("PLAYWRIGHT_BROWSERS_PATH", str(Path(os.environ.get("LOCALAPPDATA", "")) / "ms-playwright"))
        node_env.update({"R52_URL": f"http://127.0.0.1:{port}/", "R52_OUT": str(out)})
        if playwright:
            node_env["R52_PLAYWRIGHT"] = playwright
        return subprocess.run(["node", str(ROOT / "tools" / "r52_layout_capture.cjs")], cwd=ROOT, env=node_env).returncode
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--appdata", required=True, type=Path, help="scratch folder holding roaming/ and local/")
    parser.add_argument("--label", default="r52c")
    parser.add_argument("--port", type=int, default=8159)
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "content" / "r52" / "c")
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
            copy_project(project)
            r51.export(args.godot, project, build, env, scratch / f"r52-export-{args.label}.log")
        return capture(build, args.port, args.out.resolve(), args.playwright)
    finally:
        if not args.keep:
            for folder in (project, build):
                if folder.exists():
                    shutil.rmtree(folder, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
