#!/usr/bin/env python3
"""R51 C line: export the Web build, serve it locally and capture the lesson and formation shapes.

Re-runnable end to end:
  python tools/r51_teach_capture.py --godot <Godot console exe> --appdata <scratch dir>

1. Imports twice and exports the "Web" preset exactly like deploy-web.yml
   (``--export-release "Web"`` then ``finalize_r25_web_export.py``) into
   ``export/r51-teach-web`` (git-ignored, excluded from the pack); the
   finalizer's receipt goes to the scratch folder.
2. Serves it on 127.0.0.1:8155 only and runs ``tools/r51_teach_capture.cjs``
   (headless Chromium, software rendering) for phone 844x390 and desktop
   1280x720: the first-seal lesson on 第八關 from a new save, then the three
   formation shapes on the ground. Screenshots and the JSON land in
   docs/content/r51/c.
3. Crops the squad out of the three formation shots (no HUD in the crop) into
   one comparison image per view, then deletes the export folder
   (``--keep-export`` keeps it).

Godot's APPDATA/LOCALAPPDATA are pointed at ``--appdata`` so editor settings
and user:// saves stay out of the real profile; the Web export template must
be at ``<appdata>/roaming/Godot/export_templates/<version>/``.
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXPORT = ROOT / "export" / "r51-teach-web"
OUT = ROOT / "docs" / "content" / "r51" / "c"


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args):  # keep the console readable
        pass


def run(command: list[str], env: dict[str, str], log: Path) -> None:
    with log.open("a", encoding="utf-8") as stream:
        stream.write("$ " + " ".join(command) + "\n")
        stream.flush()
        result = subprocess.run(command, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
    if result.returncode != 0:
        raise SystemExit(f"command failed ({result.returncode}): {' '.join(command)}; see {log}")


def export(godot: Path, env: dict[str, str], scratch: Path) -> None:
    log = scratch / "r51-export.log"
    log.write_text("", encoding="utf-8")
    for _ in range(2):  # deploy-web.yml imports twice so fonts/themes converge
        with log.open("a", encoding="utf-8") as stream:
            subprocess.run([str(godot), "--headless", "--import", "--path", "."], cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
    if EXPORT.exists():
        shutil.rmtree(EXPORT)
    EXPORT.mkdir(parents=True)
    gdignore = EXPORT.parent / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    run([str(godot), "--headless", "--path", ".", "--export-release", "Web", str(EXPORT / "index.html")], env, log)
    run([sys.executable, "tools/finalize_r25_web_export.py", "--dir", str(EXPORT), "--evidence", str(scratch / "r51-pwa-check.json")], env, log)


def capture(views: list[str], port: int, playwright: str | None, out: Path) -> int:
    server = ThreadingHTTPServer(("127.0.0.1", port), partial(Quiet, directory=str(EXPORT)))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        node_env = os.environ.copy()
        node_env.setdefault("PLAYWRIGHT_BROWSERS_PATH", str(Path(os.environ.get("LOCALAPPDATA", "")) / "ms-playwright"))
        node_env["R51_URL"] = f"http://127.0.0.1:{port}/"
        node_env["R51_OUT"] = str(out)
        if playwright:
            node_env["R48_PLAYWRIGHT"] = playwright
        return subprocess.run(["node", "tools/r51_teach_capture.cjs", *views], cwd=ROOT, env=node_env).returncode
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


def compare(out: Path) -> None:
    """One image per view: the squad crop of each formation, HUD left out."""
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        print("Pillow missing; comparison image skipped")
        return
    report = json.loads((out / "teach-capture.json").read_text(encoding="utf-8"))
    for view, data in report.get("views", {}).items():
        crops = []
        for shot in data.get("shots", []):
            if shot.get("shot") not in ("formation-wedge", "formation-ring", "formation-scatter"):
                continue
            captain = shot.get("crop_center")
            if not captain:
                continue
            image = Image.open(out / shot["file"]).convert("RGB")
            height = image.size[1]
            # Below the top bar and above the bottom buttons, beside the side HUD.
            box = (int(captain[0] - 0.5 * height), int(0.19 * height), int(captain[0] + 0.5 * height), int(0.97 * height))
            crops.append((shot["shot"], image.crop(box).resize((480, 374))))
        if len(crops) != 3:
            continue
        sheet = Image.new("RGB", (480 * 3 + 40, 414), (4, 7, 15))
        draw = ImageDraw.Draw(sheet)
        for index, (name, crop) in enumerate(crops):
            sheet.paste(crop, (10 + index * 490, 30))
            draw.text((14 + index * 490, 8), name, fill=(230, 240, 255))
        target = out / f"{view}-formation-compare.png"
        sheet.save(target)
        data["compare"] = target.name
    (out / "teach-capture.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--appdata", required=True, type=Path, help="scratch folder holding roaming/ and local/")
    parser.add_argument("--views", nargs="*", default=["phone", "desktop"])
    parser.add_argument("--port", type=int, default=8155)
    parser.add_argument("--playwright", default=None, help="node_modules with playwright-core (read only)")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--skip-export", action="store_true")
    parser.add_argument("--keep-export", action="store_true")
    args = parser.parse_args()
    scratch = args.appdata.resolve()
    env = os.environ.copy()
    env["APPDATA"] = str(scratch / "roaming")
    env["LOCALAPPDATA"] = str(scratch / "local")
    for key in ("APPDATA", "LOCALAPPDATA"):
        Path(env[key]).mkdir(parents=True, exist_ok=True)
    args.out.mkdir(parents=True, exist_ok=True)
    try:
        if not args.skip_export:
            export(args.godot, env, scratch)
        code = capture(args.views, args.port, args.playwright, args.out.resolve())
        if (args.out / "teach-capture.json").exists():
            compare(args.out.resolve())
    finally:
        if not args.keep_export and EXPORT.exists():
            shutil.rmtree(EXPORT)
    return code


if __name__ == "__main__":
    raise SystemExit(main())
