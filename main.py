from __future__ import annotations

import argparse
import json
import os
import tempfile
import time
from pathlib import Path

import cv2
import numpy as np

from audio_selector import LabelToAudioMap
from clip_retrieval import ClipSemanticRetriever
from osc_sender import SoundscapeOscSender


def _osc_dedupe_state_path() -> Path:
    return Path(tempfile.gettempdir()) / "cross_modal_soundscape_last_osc.json"


def should_send_osc(sample_id: str, dedupe_seconds: float) -> bool:
    """
    Skip sending if the same sample was sent very recently.
    Uses a temp-file state so dedupe works across separate CLI runs.
    """
    if dedupe_seconds <= 0:
        return True

    now = time.time()
    state_path = _osc_dedupe_state_path()
    last_sample = None
    last_ts = 0.0

    if state_path.exists():
        try:
            state = json.loads(state_path.read_text())
            last_sample = str(state.get("sample_id", ""))
            last_ts = float(state.get("timestamp", 0.0))
        except Exception:
            # Ignore broken state and continue.
            last_sample = None
            last_ts = 0.0

    should_send = not (last_sample == sample_id and (now - last_ts) < dedupe_seconds)
    if should_send:
        state_path.write_text(json.dumps({"sample_id": sample_id, "timestamp": now}))
    return should_send


def compute_energy(score: float) -> float:
    """
    Map CLIP cosine similarity [-1, 1] to an energy value [0, 1].
    """
    clamped = max(-1.0, min(1.0, score))
    return (clamped + 1.0) * 0.5


def extract_visual_features_python(image_path: Path) -> dict[str, float]:
    img = cv2.imread(str(image_path))
    if img is None:
        raise SystemExit(f"Could not read image for OpenCV features: {image_path}")

    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    h, w = gray.shape
    hw = max(1, w // 2)
    hh = max(1, h // 2)

    # Quadrants (OpenCV y down): Q1 top-left, Q2 top-right, Q3 bottom-left, Q4 bottom-right
    q1 = gray[0:hh, 0:hw]
    q2 = gray[0:hh, hw:w]
    q3 = gray[hh:h, 0:hw]
    q4 = gray[hh:h, hw:w]

    contrast = float(np.std(gray) / 64.0)
    edges = cv2.Canny(gray, 100, 200)
    edge_density = float(np.mean(edges > 0))

    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    saturation = float(np.mean(hsv[:, :, 1]) / 255.0)

    r_mean = float(np.mean(img[:, :, 2]) / 255.0)  # BGR: channel 2 = R
    b_mean = float(np.mean(img[:, :, 0]) / 255.0)  # BGR: channel 0 = B
    color_warmth = max(0.0, min(1.0, (r_mean - b_mean + 1.0) * 0.5))

    def _b(region: np.ndarray) -> float:
        return max(0.0, min(1.0, float(np.mean(region) / 255.0)))

    return {
        "contrast": max(0.0, min(1.0, contrast)),
        "edge_density": max(0.0, min(1.0, edge_density)),
        "bright_q1": _b(q1),
        "bright_q2": _b(q2),
        "bright_q3": _b(q3),
        "bright_q4": _b(q4),
        "saturation": saturation,
        "color_warmth": color_warmth,
    }


def extract_visual_features(image_path: Path) -> dict[str, float]:
    if os.environ.get("VISUAL_FEATURES_BIN"):
        from visual_features_bridge import extract_visual_features as extract_cpp

        return extract_cpp(image_path)
    return extract_visual_features_python(image_path)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Cross-modal semantic soundscape: image -> label -> granular sound."
    )
    parser.add_argument(
        "image",
        type=str,
        help="Path to input image.",
    )
    parser.add_argument(
        "--dedupe-seconds",
        type=float,
        default=2.0,
        help="Skip duplicate OSC sends for same sample_id within this many seconds (default: 2.0).",
    )
    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()

    image_path = Path(args.image)
    if not image_path.is_file():
        raise SystemExit(f"Image not found: {image_path}")

    label_map = LabelToAudioMap()
    labels = label_map.available_labels()

    retriever = ClipSemanticRetriever(labels)
    label, score = retriever.best_label(image_path)
    energy = compute_energy(score)
    features = extract_visual_features(image_path)

    sample = label_map.choose_sample(label)
    if not sample.path.exists():
        raise SystemExit(f"Audio file not found: {sample.path}")

    sent = False
    if should_send_osc(sample.sample_id, args.dedupe_seconds):
        sender = SoundscapeOscSender()
        sender.send_selection(
            sample_id=sample.sample_id,
            file_path=str(sample.path.resolve()),
            label=label,
            preset_index=sample.preset_index,
            energy=energy,
            contrast=features["contrast"],
            edge_density=features["edge_density"],
            bright_q1=features["bright_q1"],
            bright_q2=features["bright_q2"],
            bright_q3=features["bright_q3"],
            bright_q4=features["bright_q4"],
            saturation=features["saturation"],
            color_warmth=features["color_warmth"],
        )
        sent = True

    print(f"Image: {image_path}")
    print(f"Selected label: {label} (score={score:.3f}, energy={energy:.2f})")
    print(
        "Features: "
        f"contrast={features['contrast']:.2f}, "
        f"edge_density={features['edge_density']:.2f}, "
        f"q1={features['bright_q1']:.2f}, q2={features['bright_q2']:.2f}, "
        f"q3={features['bright_q3']:.2f}, q4={features['bright_q4']:.2f}, "
        f"sat={features['saturation']:.2f}, warmth={features['color_warmth']:.2f}"
    )
    print(
        f"Sample: id={sample.sample_id}, path={sample.path}, preset={sample.preset_index}"
    )
    if sent:
        print("OSC message sent to SuperCollider at /soundscape/select.")
    else:
        print(
            f"OSC skipped (duplicate sample '{sample.sample_id}' within "
            f"{args.dedupe_seconds:.2f}s window)."
        )


if __name__ == "__main__":
    main()
