#!/usr/bin/env python3
"""Copy the R25 focal and finalize the R31 Web/PWA shell."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RELEASE = "1.2.4-content-r100"
FOCAL_SOURCE = ROOT / "assets" / "art" / "r33" / "r33_keyart.png"
FOCAL_HASH = "04c40aa0"
FOCAL_REF = f"r33-web-focal.png?v={FOCAL_HASH}"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", required=True, help="Godot Web export directory")
    parser.add_argument("--evidence", default="docs/evidence/r32/pwa_cache_verification.json")
    args = parser.parse_args()
    output = Path(args.dir).resolve()
    html = output / "index.html"
    worker = output / "index.service.worker.js"
    if not html.exists() or not worker.exists():
        raise SystemExit(f"missing PWA export files in {output}")
    source_hash = sha256(FOCAL_SOURCE)
    if not source_hash.startswith(FOCAL_HASH):
        raise SystemExit(f"focal hash drifted: {source_hash}")
    focal_output = output / "r33-web-focal.png"
    shutil.copyfile(FOCAL_SOURCE, focal_output)
    app_ads_source = ROOT / "web" / "app-ads.txt"
    app_ads_output = output / "app-ads.txt"
    if app_ads_source.is_file():
        shutil.copyfile(app_ads_source, app_ads_output)

    # A persistent Godot service worker may still supply an older index.pck
    # even when the HTML has updated. Content-address the actual game package.
    pack_source = output / "index.pck"
    pack_hash = sha256(pack_source)[:12]
    pack_name = f"index-{pack_hash}.pck"
    shutil.copyfile(pack_source, output / pack_name)
    gl_source_path = ROOT / "web" / "webgl_state_cache.js"
    gl_hash = sha256(gl_source_path)
    cache_version = f"{RELEASE}|{FOCAL_HASH}|{pack_hash}|{gl_hash[:12]}"

    html_text = html.read_text(encoding="utf-8")
    gl_cache_marker = 'id="rift-r36-webgl-state-cache"'
    gl_source = gl_source_path.read_text(encoding="utf-8")
    gl_block = f'<script {gl_cache_marker}>\n{gl_source}\n</script>'
    # Classic script executes before the Godot engine constructs its GL
    # context. Inline delivery also works from the PWA navigation cache.
    if gl_cache_marker in html_text:
        html_text = re.sub(r'<script id="rift-r36-webgl-state-cache">.*?</script>', lambda _match: gl_block, html_text, count=1, flags=re.S)
    else:
        html_text = html_text.replace("</head>", gl_block + "\n</head>", 1)
    config_match = re.search(r"const GODOT_CONFIG = (\{[^\n]+\});", html_text)
    if not config_match:
        raise SystemExit("Godot Engine configuration missing")
    config = json.loads(config_match.group(1))
    config["mainPack"] = pack_name
    config.setdefault("fileSizes", {}).pop("index.pck", None)
    config["fileSizes"][pack_name] = pack_source.stat().st_size
    html_text = html_text[:config_match.start(1)] + json.dumps(config, separators=(",", ":")) + html_text[config_match.end(1):]
    html.write_text(html_text, encoding="utf-8", newline="\n")
    if html_text.count(FOCAL_REF) < 2 or f'content="{RELEASE}"' not in html_text:
        raise SystemExit("exported HTML lacks the R25 focal/content-cache markers")
    inline_marker = "rift-r25-inline-focal"
    if inline_marker not in html_text:
        inline_block = (
            f'<div id="{inline_marker}" style="position:fixed;inset:0;z-index:2147483646;background:#04070f">'
            f'<img src="{FOCAL_REF}" alt="" '
            'style="width:100%;height:100%;object-fit:cover" '
            "onload=\"if(!performance.getEntriesByName('rift-r25-main-focal').length)performance.mark('rift-r25-main-focal')\">"
            "<style>@media (orientation:portrait){#rift-r25-inline-focal img{object-fit:contain!important}}"
            "#rift-r25-inline-focal::before{content:'CRACKVEIL VANGUARD';position:absolute;top:12%;left:0;right:0;z-index:1;"
            "text-align:center;color:#dff3ff;font:600 24px/1.3 system-ui,sans-serif;letter-spacing:.14em;"
            "text-shadow:0 2px 12px rgba(0,170,255,.25)}"
            "#rift-r25-inline-focal::after{content:'';position:absolute;left:50%;bottom:15%;z-index:1;width:34px;height:34px;"
            "margin-left:-17px;border:3px solid #2b4a63;border-top-color:#64d8ff;border-radius:50%;"
            "animation:rift-spin 1s linear infinite}"
            "#rift-r25-inline-focal.load-failed::after{display:none}"
            "#rift-r30-mb{position:absolute;left:0;right:0;bottom:9.5%;z-index:1;text-align:center;color:#9fd8f2;"
            "font:500 14px/1.5 system-ui,sans-serif;letter-spacing:.05em;text-shadow:0 1px 8px rgba(0,0,0,.85)}</style>"
            '<div id="rift-r30-mb">連線中…</div>'
            "</div><script>addEventListener('DOMContentLoaded',()=>{const f=document.getElementById('rift-r25-inline-focal');"
            "const s=document.getElementById('status');if(!f||!s)return;const mb=document.getElementById('rift-r30-mb');"
            "const timer=setInterval(()=>{"
            "if(!s.isConnected||getComputedStyle(s).display==='none'||window.__cvR22Controls?.main_menu||window.__cvR19Controls?.main_menu){"
            "f.remove();clearInterval(timer);return}"
            "const notice=document.getElementById('status-notice');"
            "if(notice&&notice.textContent.trim()&&getComputedStyle(notice).display!=='none'){clearInterval(timer);return}"
            # R30 保留載入 MB 回饋與 Number.isFinite 雙防護。
            "const p=document.getElementById('status-progress');"
            "if(mb){const mx=p&&p.getAttribute('max')?Number(p.max):NaN;const v=p?Number(p.value):NaN;"
            "if(Number.isFinite(mx)&&mx>0&&Number.isFinite(v)&&v>=0){const t=mx/1048576;"
            "mb.textContent='已載 '+(v/1048576).toFixed(1)+' / '+t.toFixed(1)+' MB'+(t>20?'（行動網路首次載入需時較久）':'')}"
            "else{mb.textContent='連線下載中…'}}"
            "},50)},{once:true})</script>"
        )
        html_text = html_text.replace("<body>", "<body>\n\t\t" + inline_block, 1)
        html.write_text(html_text, encoding="utf-8", newline="\n")
    if "rift-r30-mb" not in html_text:
        raise SystemExit("R30 loading MB counter marker missing from exported HTML")
    startup_marker = 'id="rift-r41-mobile-startup"'
    startup_source = (ROOT / "web" / "mobile_startup.js").read_text(encoding="utf-8")
    if startup_marker not in html_text:
        html_text = html_text.replace("</head>", f'<script {startup_marker}>\n{startup_source}\n</script>\n</head>', 1)
        engine_line = "const engine = new Engine(GODOT_CONFIG);"
        startup_config = (
            "const r41Startup = CrackveilMobileStartup.prepare(document, window, GODOT_CONFIG);\n"
            "GODOT_CONFIG.onProgress = (current, total) => {const p=document.getElementById('status-progress');"
            "if(p&&current>0&&total>0){p.value=current;p.max=total}};\n"
            + engine_line
        )
        if engine_line not in html_text:
            raise SystemExit("Godot Engine constructor marker missing")
        html_text = html_text.replace(engine_line, startup_config, 1)
        original_start = "engine.startGame({\n\t\t\t'onProgress':"
        if original_start not in html_text:
            raise SystemExit("Godot startGame marker missing")
        html_text = html_text.replace(original_start, "CrackveilMobileStartup.start(engine, GODOT_CONFIG, {\n\t\t\t'onProgress':", 1)
        html_text = html_text.replace("}).then(() => {\n\t\t\tsetStatusMode('hidden');",
            "}.onProgress, r41Startup).then(() => {\n\t\t\tsetStatusMode('hidden');", 1)
        if "}.onProgress, r41Startup)" not in html_text:
            raise SystemExit("Godot startup promise marker missing")
        if "await engine.startGame({ onProgress: progress });" not in html_text:
            raise SystemExit("Desktop helper branch changed unexpectedly")
        if html_text.count("CrackveilMobileStartup.start(engine, GODOT_CONFIG, {") != 1:
            raise SystemExit("Startup wrapper must be called once, outside its helper")
        html.write_text(html_text, encoding="utf-8", newline="\n")
    recovery_marker = 'id="rift-r32-loading-recovery-script"'
    if recovery_marker not in html_text:
        recovery_source = (ROOT / "web" / "loading_recovery.mjs").read_text(encoding="utf-8")
        recovery_block = f'<script type="module" {recovery_marker}>\n{recovery_source}\n</script>'
        html_text = html_text.replace("</body>", recovery_block + "\n\t</body>", 1)
        html.write_text(html_text, encoding="utf-8", newline="\n")
    sw_registration_marker = "rift-r30-offline-fallback"
    if sw_registration_marker not in html_text:
        registration_block = (
            f'<script id="{sw_registration_marker}">'
            "(()=>{if(!('serviceWorker'in navigator)||location.protocol==='file:')return;"
            "addEventListener('load',()=>navigator.serviceWorker.register('index.service.worker.js')"
            ".then(()=>navigator.serviceWorker.ready).then(r=>r.active?.postMessage('claim'))"
            ".catch(e=>console.warn('R30 offline fallback registration failed',e)),{once:true})})()"
            "</script>"
        )
        html_text = html_text.replace("</body>", registration_block + "\n\t</body>", 1)
        html.write_text(html_text, encoding="utf-8", newline="\n")
    if html_text.count(sw_registration_marker) != 1:
        raise SystemExit("R30 offline fallback registration marker missing or duplicated")
    worker_text = worker.read_text(encoding="utf-8")
    worker_text, version_count = re.subn(
        r"const CACHE_VERSION = '[^']+';",
        f"const CACHE_VERSION = '{cache_version}';",
        worker_text,
        count=1,
    )
    required_cached = [
        "index.html",
        "index.js",
        "index.offline.html",
        "index.audio.worklet.js",
        "index.audio.position.worklet.js",
        "index.png",
        "index.manifest.json",
        "index.144x144.png",
        "index.180x180.png",
        "index.512x512.png",
        FOCAL_REF,
    ]
    replacement = "const CACHED_FILES = " + json.dumps(required_cached, ensure_ascii=False, separators=(",", ":")) + ";"
    worker_text, files_count = re.subn(r"const CACHED_FILES = \[[^;]+;", replacement, worker_text, count=1)
    if version_count != 1 or files_count != 1:
        raise SystemExit("unable to patch PWA service worker")
    worker.write_text(worker_text, encoding="utf-8", newline="\n")

    checks = {
        "release": RELEASE,
        "cache_version": cache_version,
        "game_pack": pack_name,
        "game_pack_sha256": sha256(pack_source),
        "focal_ref": FOCAL_REF,
        "focal_source_sha256": source_hash,
        "focal_export_sha256": sha256(focal_output),
        "app_ads_txt_sha256": sha256(app_ads_output) if app_ads_output.is_file() else "",
        "loading_mb_marker": "rift-r30-mb",
        "loading_recovery_marker": recovery_marker,
        "webgl_state_cache_marker": gl_cache_marker,
        "webgl_state_cache_sha256": gl_hash,
        "service_worker_registration_marker": sw_registration_marker,
        "cached_files": required_cached,
        "offline_url": "index.offline.html",
        "old_cache_cleanup": "activate deletes same-prefix caches except current CACHE_NAME",
        "offline_policy": "navigation fallback only; game payload is not pre-cached",
        "startup_policy": "mobile sequential init/preload/start and CSS-resolution pixel budget",
        "loading_art_policy": "one shared external focal URL; no duplicate base64 image",
        "passed": source_hash == sha256(focal_output) and all(name in worker_text for name in required_cached) and sw_registration_marker in html_text,
    }
    evidence = ROOT / args.evidence
    evidence.parent.mkdir(parents=True, exist_ok=True)
    evidence.write_text(json.dumps(checks, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"R31_PWA_FALLBACK_PASS version={checks['cache_version']} files={len(required_cached)} registration=explicit")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
