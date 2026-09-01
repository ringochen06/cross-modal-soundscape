from __future__ import annotations

import json
import random
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List


@dataclass(frozen=True)
class AudioSample:
    sample_id: str
    path: Path
    preset_index: int


class LabelToAudioMap:
    """Maps semantic labels to audio samples. Loads from audio_mapping.json"""

    def __init__(self, project_root: Path | None = None) -> None:
        self.project_root = project_root or Path(__file__).resolve().parent
        self._label_to_samples: Dict[str, List[AudioSample]] = {}
        self._load_mapping()

    def _config_path(self) -> Path:
        return self.project_root / "audio_mapping.json"

    def _load_mapping(self) -> None:
        path = self._config_path()
        if not path.exists():
            raise FileNotFoundError(
                "audio_mapping.json not found. Create it in the project root."
            )
        raw = json.loads(path.read_text())
        for label, entries in raw.items():
            samples = []
            for e in entries:
                sample = AudioSample(
                    sample_id=e["sample_id"],
                    path=self.project_root / e["path"],
                    preset_index=int(e["preset_index"]),
                )
                if not sample.path.is_file():
                    print(
                        f"audio_mapping.json: skipping '{sample.sample_id}' "
                        f"(label '{label}'): file not found: {sample.path}",
                        file=sys.stderr,
                    )
                    continue
                samples.append(sample)
            if samples:
                self._label_to_samples[label] = samples
            else:
                print(
                    f"audio_mapping.json: label '{label}' has no playable samples; "
                    "it will not be offered to CLIP.",
                    file=sys.stderr,
                )
        if not self._label_to_samples:
            raise FileNotFoundError(
                "audio_mapping.json has no labels with existing audio files."
            )

    def available_labels(self) -> List[str]:
        return list(self._label_to_samples.keys())

    def choose_sample(self, label: str) -> AudioSample:
        if label not in self._label_to_samples:
            if not self._label_to_samples:
                raise KeyError("No audio samples configured.")
            first_label = sorted(self._label_to_samples.keys())[0]
            return random.choice(self._label_to_samples[first_label])
        return random.choice(self._label_to_samples[label])
