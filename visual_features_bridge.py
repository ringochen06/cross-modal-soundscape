"""
Call the optional C++ `visual_features` binary. Used when `VISUAL_FEATURES_BIN` is set in `main.py`.
Default feature extraction is Python `opencv-python` (no env var needed).
"""
from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path


def _default_exe_candidates(project_root: Path) -> list[Path]:
    return [
        project_root / "cpp" / "build" / "visual_features",
        project_root / "cpp" / "build" / "Release" / "visual_features.exe",
        project_root / "cpp" / "build" / "visual_features.exe",
    ]


def resolve_visual_features_exe(project_root: Path | None = None) -> Path:
    env = os.environ.get("VISUAL_FEATURES_BIN")
    if env:
        return Path(env)
    root = project_root or Path(__file__).resolve().parent
    for p in _default_exe_candidates(root):
        if p.is_file():
            return p
    return root / "cpp" / "build" / "visual_features"


def extract_visual_features(image_path: Path, project_root: Path | None = None) -> dict[str, float]:
    exe = resolve_visual_features_exe(project_root)
    if not exe.is_file():
        raise SystemExit(
            f"visual_features binary not found at {exe}. "
            "Build cpp/ (see cpp/README.md) or set VISUAL_FEATURES_BIN."
        )
    r = subprocess.run(
        [str(exe), str(image_path)],
        capture_output=True,
        text=True,
        check=False,
    )
    if r.returncode != 0:
        msg = (r.stderr or r.stdout or "").strip()
        raise SystemExit(f"visual_features failed ({r.returncode}): {msg}")
    line = r.stdout.strip()
    if not line:
        raise SystemExit("visual_features produced no output")
    data = json.loads(line)
    return {
        "contrast": float(data["contrast"]),
        "edge_density": float(data["edge_density"]),
        "bright_q1": float(data["bright_q1"]),
        "bright_q2": float(data["bright_q2"]),
        "bright_q3": float(data["bright_q3"]),
        "bright_q4": float(data["bright_q4"]),
        "saturation": float(data.get("saturation", 0.5)),
        "color_warmth": float(data.get("color_warmth", 0.5)),
    }
