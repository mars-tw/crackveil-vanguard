"""R20.1 luminance and saturation gate for the true-character atlas.

Only visible pixels participate in the measurement.  Each character owns five
64px rows (idle/walk/attack/hurt/death); unused frame slots remain transparent.
The command exits non-zero when any character leaves either approved band.

R94 A2 ``--runtime``: the default mode still measures the legacy 64px atlas,
which the game no longer draws.  ``--runtime`` measures the atlases the game
really uses (``r35_character_atlas.png`` and ``r38_character_atlas.png``,
128px cells, 16 columns, character order read from
``scripts/animation/true_animation_library.gd``).  Enemies are measured as they
are drawn in battle: the colour maths and outline of
``scripts/shaders/enemy_readability.gdshader`` (defaults read from the shader),
times white and each of the ten stage tints (``stage_catalog.gd`` colours at
``enemy.gd`` ``STAGE_TINT_WEIGHT``).  Every enemy under every tint must pass;
heroes are listed for information only (their atlas art needs a repaint).
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ATLAS = ROOT / "assets" / "sprites" / "true_character_atlas.png"
CELL = 64
COLUMNS = 8
STATE_COUNT = 5
FRAME_COUNTS = (4, 8, 6, 3, 6)
FRAMES_PER_CHARACTER = sum(FRAME_COUNTS)
AVERAGE_MIN = 0.30
AVERAGE_MAX = 0.75
NEAR_BLACK_LUMA = 0.10
NEAR_BLACK_MAX = 0.35
AVERAGE_SATURATION_MIN = 0.32
LOW_SATURATION = 0.15
LOW_SATURATION_MAX = 0.20
CHARACTER_IDS = (
    "hero_captain",
    "hero_rift_sniper",
    "hero_void_weaver",
    "hero_arc_scout",
    "hero_echo_singer",
    "hero_ember_grenadier",
    "hero_line_mender",
    "hero_orbit_guard",
    "hero_pulse_artificer",
    "hero_shepherd",
    "enemy_grunt",
    "enemy_fast",
    "enemy_tank",
    "enemy_elite_field",
    "enemy_elite_split",
    "enemy_elite_swift",
    "enemy_boss",
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--atlas", type=Path, default=DEFAULT_ATLAS)
    parser.add_argument("--json-output", type=Path)
    parser.add_argument("--runtime", action="store_true", help="measure the r35/r38 atlases the game draws; enemies as rendered in battle")
    return parser.parse_args()


def measure(atlas_path: Path) -> tuple[list[dict[str, object]], list[str]]:
    atlas = Image.open(atlas_path).convert("RGBA")
    expected_rows = (len(CHARACTER_IDS) * FRAMES_PER_CHARACTER + COLUMNS - 1) // COLUMNS
    expected_size = (COLUMNS * CELL, expected_rows * CELL)
    failures: list[str] = []
    if atlas.size != expected_size:
        failures.append(f"atlas size {atlas.size} != {expected_size}")

    records: list[dict[str, object]] = []
    for index, character_id in enumerate(CHARACTER_IDS):
        visible_luma: list[float] = []
        visible_saturation: list[float] = []
        for frame_offset in range(FRAMES_PER_CHARACTER):
            atlas_cell = index * FRAMES_PER_CHARACTER + frame_offset
            x0 = (atlas_cell % COLUMNS) * CELL
            y0 = (atlas_cell // COLUMNS) * CELL
            block = atlas.crop((x0, y0, x0 + CELL, y0 + CELL))
            for red, green, blue, alpha in block.get_flattened_data():
                if alpha <= 8:
                    continue
                visible_luma.append((0.2126 * red + 0.7152 * green + 0.0722 * blue) / 255.0)
                maximum = max(red, green, blue)
                minimum = min(red, green, blue)
                visible_saturation.append(0.0 if maximum == 0 else (maximum - minimum) / maximum)
        if not visible_luma:
            failures.append(f"{character_id}: no visible pixels")
            average = 0.0
            near_black = 1.0
            average_saturation = 0.0
            low_saturation = 1.0
        else:
            average = sum(visible_luma) / len(visible_luma)
            near_black = sum(value < NEAR_BLACK_LUMA for value in visible_luma) / len(visible_luma)
            average_saturation = sum(visible_saturation) / len(visible_saturation)
            low_saturation = sum(value < LOW_SATURATION for value in visible_saturation) / len(visible_saturation)
        passed = (
            AVERAGE_MIN <= average <= AVERAGE_MAX
            and near_black < NEAR_BLACK_MAX
            and average_saturation >= AVERAGE_SATURATION_MIN
            and low_saturation < LOW_SATURATION_MAX
        )
        if not passed:
            failures.append(
                f"{character_id}: avg={average:.4f} (required {AVERAGE_MIN:.2f}-{AVERAGE_MAX:.2f}), "
                f"near_black={near_black:.2%} (required <{NEAR_BLACK_MAX:.0%}), "
                f"avg_saturation={average_saturation:.4f} (required >={AVERAGE_SATURATION_MIN:.2f}), "
                f"low_saturation={low_saturation:.2%} (required <{LOW_SATURATION_MAX:.0%})"
            )
        records.append({
            "character": character_id,
            "visible_pixels": len(visible_luma),
            "average_luminance": round(average, 4),
            "near_black_ratio": round(near_black, 4),
            "average_saturation": round(average_saturation, 4),
            "low_saturation_ratio": round(low_saturation, 4),
            "pass": passed,
        })
    return records, failures


# ---- R94 A2: runtime atlases, enemies as rendered ----------------------------
RUNTIME_CELL = 128
RUNTIME_COLUMNS = 16
LIBRARY = ROOT / "scripts" / "animation" / "true_animation_library.gd"
ENEMY_SHADER = ROOT / "scripts" / "shaders" / "enemy_readability.gdshader"
STAGE_CATALOG = ROOT / "scripts" / "services" / "stage_catalog.gd"
ENEMY_SCRIPT = ROOT / "scripts" / "enemies" / "enemy.gd"
VISIBLE_ALPHA = 8 / 255
REC709 = (0.2126, 0.7152, 0.0722)


def _gd_dict(text: str, name: str) -> dict[str, int]:
    block = re.search(name + r" := \{(.*?)\}", text, re.S)
    if block is None:
        raise SystemExit(f"SPRITE_COLOR_FAIL cannot read {name} from {LIBRARY.name}")
    return {key: int(value) for key, value in re.findall(r'"([a-z0-9_]+)":\s*(\d+)', block.group(1))}


def _gd_const(text: str, name: str) -> str:
    match = re.search(r"const " + name + r"\s*:?=\s*\"?([^\"\n]+)\"?", text)
    if match is None:
        raise SystemExit(f"SPRITE_COLOR_FAIL cannot read {name}")
    return match.group(1).strip()


def _shader_params() -> dict[str, object] | None:
    """Uniform defaults of the enemy shader, or None when enemies draw plain."""
    if not ENEMY_SHADER.exists():
        return None
    text = ENEMY_SHADER.read_text(encoding="utf-8")
    params: dict[str, object] = {}
    for kind, name, value in re.findall(r"uniform\s+(vec4|vec3|float)\s+(\w+)\s*=\s*([^;]+);", text):
        if kind == "float":
            params[name] = float(value)
        else:
            params[name] = tuple(float(v) for v in re.findall(r"-?\d+(?:\.\d+)?", value[value.index("(") + 1:]))
    needed = ("edge_color", "edge_texels", "edge_max_texels", "cell_texels", "hostile_hue", "hostile_grade", "grade_sat_low", "grade_sat_high", "tone_gamma")
    missing = [key for key in needed if key not in params]
    if missing:
        raise SystemExit(f"SPRITE_COLOR_FAIL enemy shader lacks defaults for {missing}")
    return params


def _tiers(params: dict[str, object] | None) -> list[tuple[str, dict[str, object] | None]]:
    """R94.1: regular enemies (thin, light edge) and elites/bosses (marked_* edge) are both gated."""
    if params is None:
        return [("plain", None)]
    tiers: list[tuple[str, dict[str, object] | None]] = [("regular", params)]
    if all(f"marked_{key}" in params for key in ("edge_color", "edge_texels", "edge_max_texels")):
        marked = dict(params)
        for key in ("edge_color", "edge_texels", "edge_max_texels"):
            marked[key] = params[f"marked_{key}"]
        tiers.append(("marked", marked))
    return tiers


def _stage_tints() -> list[tuple[str, tuple[float, float, float]]]:
    weight = float(_gd_const(ENEMY_SCRIPT.read_text(encoding="utf-8"), "STAGE_TINT_WEIGHT"))
    tints: list[tuple[str, tuple[float, float, float]]] = [("white", (1.0, 1.0, 1.0))]
    text = STAGE_CATALOG.read_text(encoding="utf-8")
    for stage_id, colour in re.findall(r'"id":\s*"(\w+)".*?"color":\s*Color\("([0-9a-fA-F]{6})"\)', text):
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        tints.append((stage_id, tuple(1.0 + (channel - 1.0) * weight for channel in rgb)))
    if len(tints) != 11:
        raise SystemExit(f"SPRITE_COLOR_FAIL expected 10 stage tints, found {len(tints) - 1}")
    return tints


def _character_cells(atlas: np.ndarray, index: int) -> np.ndarray:
    cells = []
    for frame in range(FRAMES_PER_CHARACTER):
        cell = index * FRAMES_PER_CHARACTER + frame
        x0 = (cell % RUNTIME_COLUMNS) * RUNTIME_CELL
        y0 = (cell // RUNTIME_COLUMNS) * RUNTIME_CELL
        block = atlas[y0:y0 + RUNTIME_CELL, x0:x0 + RUNTIME_CELL]
        if block.shape[:2] != (RUNTIME_CELL, RUNTIME_CELL):
            raise SystemExit(f"SPRITE_COLOR_FAIL atlas too small for cell {cell}")
        if block[..., 3].max() > VISIBLE_ALPHA:
            cells.append(block)
    return np.array(cells)


def _border_margin(cells: np.ndarray) -> int:
    margin = RUNTIME_CELL
    for block in cells:
        ys, xs = np.nonzero(block[..., 3] > VISIBLE_ALPHA)
        margin = min(margin, int(xs.min()), int(ys.min()), RUNTIME_CELL - 1 - int(xs.max()), RUNTIME_CELL - 1 - int(ys.max()))
    return margin


def _enemy_render(cells: np.ndarray, params: dict[str, object] | None, tint: tuple[float, float, float], reach: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    """Every frame drawn the way the battle draws it: (rgb, visible mask).

    ``reach`` is the outline width in texels: the shader uses at least
    ``edge_texels`` and at most ``edge_max_texels`` (small sprites on dense
    screens get more), so the gate runs at both ends.  Taps stay inside the
    frame's own cell (zero padding here, clamping in the shader).
    """
    rgb = cells[..., :3].reshape(-1, 3)
    alpha = cells[..., 3]
    tint_rgb = np.array(tint, dtype=np.float32)
    if params is None:
        return rgb * tint_rgb, alpha.reshape(-1) > VISIBLE_ALPHA
    hue = np.array(params["hostile_hue"], dtype=np.float32)
    high = rgb.max(axis=1)
    low = rgb.min(axis=1)
    sat = np.where(high > 1e-6, (high - low) / np.maximum(high, 1e-6), 0.0)
    low_edge = float(params["grade_sat_low"])
    high_edge = float(params["grade_sat_high"])
    t = np.clip((sat - low_edge) / (high_edge - low_edge), 0.0, 1.0)
    grade = float(params["hostile_grade"]) * (1.0 - t * t * (3.0 - 2.0 * t))
    body = rgb * (1.0 + grade[:, None] * (hue - 1.0))
    luma = np.maximum(body @ np.array(REC709, dtype=np.float32), 1e-4)
    body = np.minimum(body * (np.power(luma, float(params["tone_gamma"])) / luma)[:, None], 1.0) * tint_rgb
    # Outline: neighbour alpha at +-edge_texels on both axes (the shader's four taps),
    # linear between whole texels like the atlas sampler.
    reach = reach if reach > 0.0 else float(params["edge_texels"])
    whole = int(np.floor(reach))
    frac = reach - whole
    pad = whole + 2
    padded = np.pad(alpha, ((0, 0), (pad, pad), (pad, pad)))

    def shifted(dy: int, dx: int) -> np.ndarray:
        return padded[:, pad + dy:pad + dy + RUNTIME_CELL, pad + dx:pad + dx + RUNTIME_CELL]

    neighbour = np.zeros_like(alpha)
    for sign in (1, -1):
        for axis_x in (True, False):
            near = shifted(0, sign * whole) if axis_x else shifted(sign * whole, 0)
            far = shifted(0, sign * (whole + 1)) if axis_x else shifted(sign * (whole + 1), 0)
            neighbour = np.maximum(neighbour, near * (1.0 - frac) + far * frac)
    edge_color = params["edge_color"]
    edge = np.clip(neighbour - alpha, 0.0, 1.0).reshape(-1) * float(edge_color[3])
    flat_alpha = alpha.reshape(-1)
    out = np.array(edge_color[:3], dtype=np.float32) * (1.0 - flat_alpha[:, None]) + body * flat_alpha[:, None]
    return out, np.maximum(flat_alpha, edge) > VISIBLE_ALPHA


def _stats(rgb: np.ndarray) -> dict[str, float]:
    luma = rgb @ np.array(REC709, dtype=np.float32)
    high = rgb.max(axis=1)
    low = rgb.min(axis=1)
    sat = np.where(high > 1e-6, (high - low) / np.maximum(high, 1e-6), 0.0)
    return {
        "average_luminance": float(luma.mean()),
        "near_black_ratio": float((luma < NEAR_BLACK_LUMA).mean()),
        "average_saturation": float(sat.mean()),
        "low_saturation_ratio": float((sat < LOW_SATURATION).mean()),
    }


def _slack(stats: dict[str, float]) -> float:
    return min(
        stats["average_luminance"] - AVERAGE_MIN,
        AVERAGE_MAX - stats["average_luminance"],
        NEAR_BLACK_MAX - stats["near_black_ratio"],
        stats["average_saturation"] - AVERAGE_SATURATION_MIN,
        LOW_SATURATION_MAX - stats["low_saturation_ratio"],
    )


def _line(stats: dict[str, float]) -> str:
    return (
        f"avg_luminance={stats['average_luminance']:.4f} near_black={stats['near_black_ratio']:.2%} "
        f"avg_saturation={stats['average_saturation']:.4f} low_saturation={stats['low_saturation_ratio']:.2%}"
    )


def runtime_main(args: argparse.Namespace) -> None:
    library = LIBRARY.read_text(encoding="utf-8")
    atlases = [
        (ROOT / _gd_const(library, "ATLAS_PATH").replace("res://", ""), _gd_dict(library, "CHARACTER_INDEX")),
        (ROOT / _gd_const(library, "EXTERNAL_ATLAS_PATH").replace("res://", ""), _gd_dict(library, "EXTERNAL_CHARACTER_INDEX")),
    ]
    params = _shader_params()
    tints = _stage_tints()
    print(
        "SPRITE_COLOR_RUNTIME_GATE avg_luminance=0.30-0.75 near_black<35% avg_saturation>=0.32 low_saturation<20% "
        f"enemy_shader={'yes' if params is not None else 'missing'} tints={len(tints)}"
    )
    records: list[dict[str, object]] = []
    failures: list[str] = []
    enemies = 0
    for atlas_path, index in atlases:
        atlas = np.asarray(Image.open(atlas_path).convert("RGBA"), dtype=np.float32) / 255.0
        for character_id, character_index in sorted(index.items(), key=lambda item: item[1]):
            cells = _character_cells(atlas, character_index)
            if len(cells) == 0:
                failures.append(f"{character_id}: no visible pixels in {atlas_path.name}")
                continue
            margin = _border_margin(cells)
            if not character_id.startswith("enemy_"):
                visible = cells[..., 3].reshape(-1) > VISIBLE_ALPHA
                stats = _stats(cells[..., :3].reshape(-1, 3)[visible])
                passed = _slack(stats) >= 0.0
                records.append({"character": character_id, "atlas": atlas_path.name, "render": "atlas", "tint": "white", **{k: round(v, 4) for k, v in stats.items()}, "pass": passed, "gating": False})
                print(f"SPRITE_COLOR_RUNTIME_INFO character={character_id} render=atlas {_line(stats)} pass={passed} gating=no")
                continue
            enemies += 1
            worst: tuple[float, str, dict[str, float]] | None = None
            for tier_name, tier in _tiers(params):
              widths = [0.0] if tier is None else sorted({float(tier["edge_texels"]), float(tier["edge_max_texels"])})
              for width in widths:
                for tint_name, tint in tints:
                    rgb, visible = _enemy_render(cells, tier, tint, width)
                    stats = _stats(rgb[visible])
                    slack = _slack(stats)
                    label = tint_name if tier is None else f"{tier_name}:{tint_name}@{width:g}texel"
                    records.append({"character": character_id, "atlas": atlas_path.name, "render": "battle", "tint": label, **{k: round(v, 4) for k, v in stats.items()}, "pass": slack >= 0.0, "gating": True})
                    if slack < 0.0:
                        failures.append(f"{character_id} tint={label}: {_line(stats)}")
                    if worst is None or slack < worst[0]:
                        worst = (slack, label, stats)
            assert worst is not None
            print(f"SPRITE_COLOR_RUNTIME character={character_id} render=battle worst_tint={worst[1]} {_line(worst[2])} slack={worst[0]:.4f} cell_margin={margin} pass={worst[0] >= 0.0}")
            # The shader clamps its outline taps to one cell of cell_texels; that must be the atlas cell.
            if params is not None and int(float(params["cell_texels"])) != RUNTIME_CELL:
                failures.append(f"{character_id}: shader cell_texels {params['cell_texels']} != atlas cell {RUNTIME_CELL}")
    if args.json_output is not None:
        args.json_output.parent.mkdir(parents=True, exist_ok=True)
        args.json_output.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if failures:
        for failure in failures:
            print("SPRITE_COLOR_FAIL " + failure)
        raise SystemExit(1)
    print(f"SPRITE_COLOR_RUNTIME_PASS enemies={enemies} tints={len(tints)}")


def main() -> None:
    args = parse_args()
    if args.runtime:
        runtime_main(args)
        return
    records, failures = measure(args.atlas)
    print(
        "SPRITE_COLOR_GATE avg_luminance=0.30-0.75 near_black_luma<0.10 "
        "near_black_ratio<35% avg_saturation>=0.32 low_saturation<0.15 ratio<20%"
    )
    for record in records:
        print(
            "SPRITE_COLOR character={character} visible={visible_pixels} "
            "avg_luminance={average_luminance:.4f} near_black={near_black_ratio:.2%} "
            "avg_saturation={average_saturation:.4f} low_saturation={low_saturation_ratio:.2%} "
            "pass={pass}".format(**record)
        )
    for scope, scoped_records in (("heroes", records[:10]), ("atlas", records)):
        visible_total = sum(int(record["visible_pixels"]) for record in scoped_records)
        weighted = {
            key: sum(float(record[key]) * int(record["visible_pixels"]) for record in scoped_records) / visible_total
            for key in ("average_luminance", "near_black_ratio", "average_saturation", "low_saturation_ratio")
        }
        print(
            f"SPRITE_COLOR_SUMMARY scope={scope} characters={len(scoped_records)} visible={visible_total} "
            f"avg_luminance={weighted['average_luminance']:.4f} near_black={weighted['near_black_ratio']:.2%} "
            f"avg_saturation={weighted['average_saturation']:.4f} "
            f"low_saturation={weighted['low_saturation_ratio']:.2%}"
        )
    if args.json_output is not None:
        args.json_output.parent.mkdir(parents=True, exist_ok=True)
        args.json_output.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if failures:
        for failure in failures:
            print("SPRITE_COLOR_FAIL " + failure)
        raise SystemExit(1)
    print(f"SPRITE_COLOR_PASS characters={len(records)}")


if __name__ == "__main__":
    main()
