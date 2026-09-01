from __future__ import annotations

import hashlib
from dataclasses import dataclass
from pathlib import Path
from typing import List, Sequence, Tuple

import numpy as np
import open_clip
import torch
from PIL import Image


_DEVICE = "cpu"


@dataclass
class ClipConfig:
    model_name: str = "ViT-B-32"
    pretrained: str = "openai"
    device: str = _DEVICE
    cache_dir: Path = Path(".clip_cache")


class ClipSemanticRetriever:
    def __init__(self, labels: Sequence[str], config: ClipConfig | None = None) -> None:
        self.config = config or ClipConfig()
        self.labels: List[str] = list(labels)
        self._init_cache_dir()
        self.model, _, self.preprocess = open_clip.create_model_and_transforms(
            self.config.model_name,
            pretrained=self.config.pretrained,
            device=self.config.device,
        )
        self.tokenizer = open_clip.get_tokenizer(self.config.model_name)
        self.text_embeds = self._load_or_compute_text_embeds()

    def _init_cache_dir(self) -> None:
        self.config.cache_dir.mkdir(parents=True, exist_ok=True)

    def _text_cache_path(self) -> Path:
        """
        Cache file is keyed by model, pretrained tag, and the exact label list
        (content + order), so editing audio_mapping.json invalidates it.
        """
        safe_model = self.config.model_name.replace("/", "_")
        safe_pretrained = self.config.pretrained.replace("/", "_")
        label_key = "\n".join(self.labels).encode("utf-8")
        label_hash = hashlib.sha1(label_key).hexdigest()[:12]
        return (
            self.config.cache_dir
            / f"text_embeds_{safe_model}_{safe_pretrained}_{label_hash}.npy"
        )

    def _load_or_compute_text_embeds(self) -> np.ndarray:
        cache_path = self._text_cache_path()
        if cache_path.exists():
            cached = np.load(cache_path)
            if cached.shape[0] == len(self.labels):
                return cached

        with torch.no_grad():
            text_tokens = self.tokenizer(self.labels)
            text_tokens = text_tokens.to(self.config.device)
            text_features = self.model.encode_text(text_tokens)
            text_features /= text_features.norm(dim=-1, keepdim=True)

        embeds = text_features.cpu().numpy()
        np.save(cache_path, embeds)
        return embeds

    def encode_image(self, image_path: str | Path) -> np.ndarray:
        path = Path(image_path)
        img = Image.open(path).convert("RGB")
        image_input = self.preprocess(img).unsqueeze(0)
        image_input = image_input.to(self.config.device)

        with torch.no_grad():
            image_features = self.model.encode_image(image_input)
            image_features /= image_features.norm(dim=-1, keepdim=True)

        return image_features.cpu().numpy()[0]

    def retrieve(
        self, image_emb: np.ndarray, top_k: int = 1
    ) -> List[Tuple[str, float]]:
        """
        Return top_k (label, score) pairs sorted by descending score.
        Score is cosine similarity in [-1, 1].
        """
        img_vec = image_emb / (np.linalg.norm(image_emb) + 1e-8)
        sims = (self.text_embeds @ img_vec).astype(float)

        top_k = max(1, min(top_k, len(self.labels)))
        indices = np.argpartition(-sims, top_k - 1)[:top_k]
        sorted_idx = indices[np.argsort(-sims[indices])]

        return [(self.labels[i], float(sims[i])) for i in sorted_idx]

    def best_label(self, image_path: str | Path) -> Tuple[str, float]:
        emb = self.encode_image(image_path)
        label, score = self.retrieve(emb, top_k=1)[0]
        return label, score


if __name__ == "__main__":
    # Simple manual test helper: python clip_retrieval.py path/to/image.jpg
    import sys

    if len(sys.argv) < 2:
        print("Usage: python clip_retrieval.py path/to/image.jpg")
        raise SystemExit(1)

    default_labels = [
        "forest",
        "ocean",
        "city",
        "industrial",
        "desert",
        "mountain",
        "night",
    ]

    retriever = ClipSemanticRetriever(default_labels)
    img_path = sys.argv[1]
    label, score = retriever.best_label(img_path)
    print(f"Best label: {label} (score={score:.3f})")

