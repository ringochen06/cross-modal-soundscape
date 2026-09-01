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
- **python-osc** — send selection to SuperCollider (default **UDP** `127.0.0.1:57120`, address **`/soundscape/select`** — see `osc_sender.py`)
- **SuperCollider** — granular synthesis (`GrainBuf`), OSC server, `FreeVerb2` (wet/dry tunable from the GUI)

## Visual features → synthesis mapping

OpenCV (or the optional C++ binary) yields scalars per image: `contrast`, `edge_density`, quadrant means `bright_q1`–`bright_q4`, `saturation`, and `color_warmth`. In `\granularPlayer` (`GranularSoundscape.scd`) they combine with GUI bases like this:

| Feature                       | Source                    | Synthesis effect                                                                                                                                 |
| ----------------------------- | ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `edge_density`                | Canny edge pixel ratio    | **Grain density**: `(dens × (0.65 + edge×0.55)).clip(2, 40)` — feeds `Dust.ar`; busier edges raise grain rate                                    |
| `contrast`                    | Grayscale std-dev / 64    | **Grain duration**: base `(dur × (1 − contrast×0.38)).clip(0.03, 0.90)`, then per-grain `TRand` 0.96–1.04, finally clipped to `[0.06, 0.90]`      |
| `contrast` + `edge_density`   | —                         | **Pan scatter scale**: `(randAmt + contrast×0.18 + edge×0.12).clip(0, 1)` — scales random pan component (with slow `LFNoise1` wander)             |
| `bright_q1–q4` (top − bottom) | Quadrant mean brightness  | **LP cutoff**: `((brightQ1+brightQ2)−(brightQ3+brightQ4))/2` → ±1, then `lpFreq + brightTB×800`, clipped `[80, 12000]` Hz                         |
| `bright_q1–q4` (right − left) | Quadrant mean brightness  | **Stereo bias**: `(((brightQ2+brightQ4)−(brightQ1+brightQ3))/2).clip(−1,1) × 0.55` then `.lag(3.0)` s — right-heavy images bias pan right         |
| `saturation`                  | HSV S-channel mean        | **Pitch spread**: `rSpread = 0.028 + sat×0.06` — three slow `LFNoise1` bands averaged → playback-rate wander around `pitchCenter`                |
| `color_warmth`                | `(R−B+1)/2` clamped [0,1] | **Pitch center**: `pitchCenter = 1.018 + (warmth−0.5)×0.08` — warm/cool tint shifts mean grain rate slightly                                     |
| `energy` (CLIP score)         | Cosine similarity → [0,1] | **Output amp**: `amp × (0.42 + energy×0.58)`; **reverb wet**: `reverbMix × (1 − energy×0.60)` (high match → drier, low match → more diffuse)        |

Other patch details: grains run through `HPF` at 28 Hz (fixed); dry layer is `PlayBuf` scaled by `dryAmp`; grain layer vs dry mix is fixed in the SynthDef (`grains×0.70 + dry×dryAmp` before verb).

GUI sliders set the base values (`~grainBase`); OSC/visual inputs modulate as above. Sliders do **not** push vision scalars back to Python—those refresh only on each `/soundscape/select`. Vision does not remap `reverbRoom`, `reverbDamp`, or the dry-path level beyond the `dryAmp` slider.

## How to run

1. Install deps: `pip install -r requirements.txt`
2. Create local `audio_mapping.json` in project root (gitignored). Keys are **labels** (strings matching what CLIP compares against); each maps to a list of samples with `sample_id`, `path` (relative to project root), and `preset_index` (passed over OSC for SC-side use):

```json
{
  "forest": [
    { "sample_id": "forest_a", "path": "audio/forest_loop.wav", "preset_index": 0 }
  ],
  "ocean": [
    { "sample_id": "ocean_a", "path": "audio/waves.wav", "preset_index": 0 }
  ]
}
```

Add entries for every label you want retrievable. Only labels with at least one existing audio file are offered to CLIP; entries whose file is missing are skipped with a warning on stderr. If the winning CLIP label is somehow missing from the map, `audio_selector.py` falls back to a random sample from the first label (sorted key order).

The CLIP text-embedding cache in `.clip_cache/` is keyed by model and by the exact label list, so editing labels automatically recomputes it.

3. In SuperCollider, open `GranularSoundscape.scd`: adjust the initial `s.options` block for your interface, boot the server, then evaluate the large `(` … `)` block to register the SynthDef and OSCdef. The script’s header includes `s.quit`; remove or comment that line if you want the audio server to stay up after evaluating those setup lines.
4. Run Python: `python main.py path/to/image.jpg`

Optional: `python main.py path/to/image.jpg --dedupe-seconds 0` sends OSC on every run; default `2.0` skips duplicate `sample_id` sends within that window (state in a temp JSON file).

### Live controls

After the patch has booted:

- **GUI**: run `~soundscapeOpenControlGUI.()` — **sliders** adjust only `~grainBase` (dens, dur, randAmt, lpFreq, buffer scan position, reverb mix/room/damp, dry amp, master amp) via `synth.set` on `\granularPlayer`. **OSC fields** (label, energy, contrast, edge_density, bright_q1–q4, saturation, color_warmth) are **read-only** labels that refresh on each `/soundscape/select`.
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

## Future directions

Ideas that build naturally on the current pipeline (CLIP → sample choice → OSC → granular synth + low-level vision cues):

- **Smarter sample selection** — Use full CLIP similarity over labels (or top‑k labels) to pick samples or crossfade weights instead of hard argmax only; optionally embed audio filenames or captions and retrieve in a shared embedding space.
- **Temporal / interactive input** — Extend beyond single images: webcam or video clips with smoothing so grains and buffer swaps do not jitter frame-to-frame; add debounced sample changes when semantics drift slowly.
- **Learned or calibrated mappings** — Replace hand-tuned vision→synth curves with a small MLP or spline fit from user ratings (“match / doesn’t match”) or pairwise preferences; keep SuperCollider as the renderer.

These are suggestions for a roadmap section rather than commitments; pick one thread (e.g. temporal smoothing or learned mappings) if you want bounded next steps.
