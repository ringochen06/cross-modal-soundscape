# Cross-Modal Soundscape Generation (Semantic Retrieval + Granular Synthesis)

This project generates ambient soundscapes from images by:

- Using a CLIP model in Python to map images to semantic labels (e.g. `forest`, `ocean`, `city`, `industrial`).
- Selecting an audio sample associated with the best-matching label.
- Sending the selected sample information to SuperCollider via OSC.
- Rendering an evolving granular soundscape in SuperCollider using `GrainBuf`, with reverb and live-tunable `grainBase` parameters in the GUI.

## Tech stack

- **Python** — CLI, CLIP retrieval, OSC client
- **PyTorch** + **open_clip** — image–text similarity (ViT-B-32)
- **Pillow** — image loading
- **OpenCV (Python)** — `opencv-python`: extracts contrast, edge density, four-quadrant brightness, saturation, and color warmth; see _Visual features → synthesis mapping_ below for how each drives the granular synth
- **python-osc** — send selection to SuperCollider
- **SuperCollider** — granular synthesis (`GrainBuf`), OSC server, `FreeVerb2` (wet/dry tunable from the GUI)

## Visual features → synthesis mapping

OpenCV extracts six features per image; they modulate the granular synth as follows.

| Feature                       | Source                    | Synthesis effect                                                                                                                                         |
| ----------------------------- | ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `edge_density`                | Canny edge pixel ratio    | **Grain density**: `dens × (0.40 + edge×1.10)` — sparse scenes halve the grain count, busy scenes add 50%                                                |
| `contrast`                    | Grayscale std-dev / 64    | **Grain duration**: `dur × (1 − contrast×0.65)` — high contrast shortens grains to 35% of base (granular texture); low contrast keeps them long (smooth) |
| `contrast` + `edge_density`   | —                         | **Scatter randomness**: `randAmt + contrast×0.50 + edge×0.35` — drives stereo spread and position jitter                                                 |
| `bright_q1–q4` (top − bottom) | Quadrant mean brightness  | **LP filter**: `lpFreq ± 800 Hz` — brighter top half opens the filter; darker top half closes it                                                         |
| `bright_q1–q4` (right − left) | Quadrant mean brightness  | **Stereo pan bias**: up to ±0.70 with 1.5 s lag — image weighted right → sound drifts right                                                              |
| `saturation`                  | HSV S-channel mean        | **Pitch spread**: `rSpread = 0.08 + sat×0.32` — desaturated/grey images produce near-monotone grain clouds; vivid images scatter pitches widely                |
| `color_warmth`                | (R − B + 1) / 2 → [0,1]  | **Pitch center**: `1.0 + (warmth−0.5)×0.24` — warm images (sunset, fire) shift the cloud up; cool images (night, ocean) shift it down                        |
| `energy` (CLIP score)         | Cosine similarity → [0,1] | **Amplitude**: `amp × (0.42 + energy×0.58)`; **reverb wet**: `reverbMix × (1 − energy×0.60)`; **buffer scan width**: wider at low energy                     |

GUI sliders set the base values (`~grainBase`); visual features modulate on top. Parameters unaffected by vision: `reverbRoom`, `reverbDamp`, `dryAmp`.

## How to run

1. Install deps: `pip install -r requirements.txt`
2. Create local `audio_mapping.json` in project root (this file is gitignored).
3. In SuperCollider, run `GranularSoundscape.scd` (server config first, then main block).
4. Run Python: `python main.py path/to/image.jpg`

### Live controls

After the patch has booted:

- **GUI**: run `~soundscapeOpenControlGUI.()` — **sliders** adjust only `~grainBase` (dens, dur, randAmt, lpFreq, reverb mix/room/damp, dry amp, master amp) via `synth.set` on `\granularPlayer`. **OSC fields** (label, energy, contrast, edge_density, bright_q1–q4, saturation, color_warmth) are **read-only** labels that refresh on each `/soundscape/select`.
- **Close window**: `~soundscapeCloseControlGUI.()`.

Re-evaluating the main `(` … `)` boot block closes any previous control window so you do not stack duplicate GUIs.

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
