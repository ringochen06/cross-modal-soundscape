from __future__ import annotations

import argparse
from pathlib import Path

from clip_retrieval import ClipSemanticRetriever
from audio_selector import LabelToAudioMap
from osc_sender import SoundscapeOscSender


def compute_energy(score: float) -> float:
    """
    Map CLIP cosine similarity [-1, 1] to an energy value [0, 1].
    """
    clamped = max(-1.0, min(1.0, score))
    return (clamped + 1.0) * 0.5


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Cross-modal semantic soundscape: image -> label -> granular sound."
    )
    parser.add_argument(
        "image",
        type=str,
        help="Path to input image.",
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

    sample = label_map.choose_sample(label)
    if not sample.path.exists():
        raise SystemExit(f"Audio file not found: {sample.path}")

    sender = SoundscapeOscSender()
    sender.send_selection(
        sample_id=sample.sample_id,
        file_path=str(sample.path.resolve()),
        label=label,
        preset_index=sample.preset_index,
        energy=energy,
    )

    print(f"Image: {image_path}")
    print(f"Selected label: {label} (score={score:.3f}, energy={energy:.2f})")
    print(f"Sample: id={sample.sample_id}, path={sample.path}, preset={sample.preset_index}")
    print("OSC message sent to SuperCollider at /soundscape/select.")


if __name__ == "__main__":
    main()

