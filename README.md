# Cross-Modal Soundscape Generation (Semantic Retrieval + Granular Synthesis)

This project generates ambient soundscapes from images by:

- Using a CLIP model in Python to map images to semantic labels (e.g. `forest`, `ocean`, `city`, `industrial`).
- Selecting an audio sample associated with the best-matching label.
- Sending the selected sample information to SuperCollider via OSC.
- Rendering an evolving granular soundscape in SuperCollider using `GrainBuf` or `TGrains` (A/B toggle in `.scd`).

## Tech stack

- **Python** — CLI, CLIP retrieval, OSC client
- **PyTorch** + **open_clip** — image–text similarity (ViT-B-32)
- **Pillow** — image loading
- **OpenCV (Python)** — `opencv-python`: contrast, edge density, **four-quadrant mean brightness** → pan bias and granular behavior in SuperCollider (default)
- **python-osc** — send selection to SuperCollider
- **SuperCollider** — granular synthesis (`GrainBuf`/`TGrains`), OSC server, reverb (FreeVerb2)

## How to run

1. Install deps: `pip install -r requirements.txt`
2. Create local `audio_mapping.json` in project root (this file is gitignored).
3. In SuperCollider, run `GranularSoundscape.scd` (server config first, then main block).
4. Run Python: `python main.py path/to/image.jpg`

Inside `GranularSoundscape.scd`, you can one-click A/B the granular engine:

```supercollider
~useTGrains = true;   // true => TGrains, false => GrainBuf
```

### Optional: C++ OpenCV instead of `opencv-python`

If you prefer a native `visual_features` binary (same JSON feature output), build `cpp/` (see `cpp/README.md`), then:

```bash
export VISUAL_FEATURES_BIN=/absolute/path/to/visual_features
python main.py path/to/image.jpg
```

When `VISUAL_FEATURES_BIN` is set, `main.py` calls the C++ tool via `visual_features_bridge.py` and skips Python OpenCV for that step.

### GitHub: what to commit under `cpp/`

**Commit:** `visual_features.cpp`, `CMakeLists.txt`, `cpp/README.md`.

**Do not commit:** `cpp/build/`, `cpp/cmake-build-*`, or any compiled binary (these are covered by `.gitignore`). Clone the repo, then run `cmake` locally to produce `visual_features`.
