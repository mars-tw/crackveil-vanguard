#!/usr/bin/env python3
"""R93：介面字串缺字檢查。

遊戲只有一套字型（NotoSansCJKtc-Regular-UI-Subset.otf，沒有備援字型），字型裡沒有的字在網頁和
手機上都會畫成方塊。這支掃描所有會出貨的介面字串（scripts、scenes、resources 的字串常值，
不含 scripts/debug、scripts/qa 與註解），確認每個字都在字型子集裡；有缺就列出字、碼位與出處，回傳 1。

build_font_subset.py 也用這裡的 ui_string_chars() 把介面用到的非漢字符號一起放進子集。
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "assets" / "fonts" / "NotoSansCJKtc-Regular-UI-Subset.otf"
SOURCE_DIRS = ("scripts", "scenes", "resources")
SOURCE_SUFFIXES = {".gd", ".tscn", ".tres"}
# 不會出貨或不會顯示的資料夾（測試、QA 探針都被匯出預設排除）。
EXCLUDED_PARTS = ({"scripts", "debug"}, {"scripts", "qa"})
# 換行、tab 等控制字與零寬字不會畫出字形。
INVISIBLE = {"\n", "\r", "\t", "​", "‌", "‍", "️", "︎"}
GD_ESCAPES = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "'": "'", "\\": "\\"}


def shipped_sources(root: Path) -> list[Path]:
    files: list[Path] = []
    for folder in SOURCE_DIRS:
        base = root / folder
        if not base.is_dir():
            continue
        for path in sorted(base.rglob("*")):
            if path.suffix not in SOURCE_SUFFIXES or not path.is_file():
                continue
            parts = set(path.relative_to(root).parts)
            if any(excluded <= parts for excluded in EXCLUDED_PARTS):
                continue
            files.append(path)
    return files


def _decode(body: str) -> str:
    out = []
    index = 0
    while index < len(body):
        ch = body[index]
        if ch == "\\" and index + 1 < len(body):
            nxt = body[index + 1]
            if nxt == "u" and index + 5 < len(body) + 1:
                code = body[index + 2:index + 6]
                if re.fullmatch(r"[0-9a-fA-F]{4}", code):
                    out.append(chr(int(code, 16)))
                    index += 6
                    continue
            out.append(GD_ESCAPES.get(nxt, nxt))
            index += 2
            continue
        out.append(ch)
        index += 1
    return "".join(out)


def string_literals(text: str) -> list[tuple[int, str]]:
    """回傳 (行號, 字串內容)；略過 # 之後的註解（字串裡的 # 不算）。"""
    found: list[tuple[int, str]] = []
    index = 0
    line = 1
    length = len(text)
    while index < length:
        ch = text[index]
        if ch == "\n":
            line += 1
            index += 1
            continue
        if ch == "#":
            end = text.find("\n", index)
            index = length if end < 0 else end
            continue
        if ch in "\"'":
            triple = text.startswith(ch * 3, index)
            quote = ch * 3 if triple else ch
            start = index + len(quote)
            cursor = start
            while cursor < length:
                if text[cursor] == "\\":
                    cursor += 2
                    continue
                if text.startswith(quote, cursor):
                    break
                if not triple and text[cursor] == "\n":
                    break
                cursor += 1
            body = text[start:cursor]
            found.append((line, _decode(body)))
            line += body.count("\n")
            index = cursor + len(quote)
            continue
        index += 1
    return found


def ui_string_chars(root: Path) -> dict[str, list[str]]:
    """每個介面字串用到的字 → 出處（最多記 3 處）。"""
    usage: dict[str, list[str]] = {}
    for path in shipped_sources(root):
        text = path.read_text(encoding="utf-8", errors="ignore")
        rel = path.relative_to(root).as_posix()
        for line, literal in string_literals(text):
            if literal.startswith(("res://", "user://", "uid://")):
                continue
            for ch in literal:
                if ch in INVISIBLE or ord(ch) < 0x20:
                    continue
                spots = usage.setdefault(ch, [])
                if len(spots) < 3:
                    spots.append(f"{rel}:{line}")
    return usage


def font_codepoints(font_path: Path) -> set[int]:
    from fontTools.ttLib import TTFont

    font = TTFont(font_path)
    cmap: set[int] = set()
    for table in font["cmap"].tables:
        cmap.update(table.cmap.keys())
    return cmap


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", type=Path, default=ROOT)
    parser.add_argument("--font", type=Path, default=FONT)
    args = parser.parse_args()
    root = args.project_root.resolve()
    usage = ui_string_chars(root)
    covered = font_codepoints(args.font)
    missing = sorted((ch for ch in usage if ord(ch) not in covered), key=ord)
    for ch in missing:
        print(f"UI_GLYPH_MISSING U+{ord(ch):04X} {ch!r} {', '.join(usage[ch])}")
    status = "PASS" if not missing else "FAIL"
    print(f"UI_GLYPHS_{status} chars={len(usage)} missing={len(missing)} font={args.font.name}")
    return 0 if not missing else 1


if __name__ == "__main__":
    sys.exit(main())
