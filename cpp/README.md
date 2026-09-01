# C++ visual features (OpenCV)

Default in this repo is **Python** `opencv-python` in `main.py`. Use this if you want the same features from a **native binary** instead: set `VISUAL_FEATURES_BIN` to the built `visual_features` executable (see project `README.md`).

Builds `visual_features`: reads an image path, prints one JSON line with `contrast`, `edge_density`, quadrant means `bright_q1`..`bright_q4` (top-left, top-right, bottom-left, bottom-right), `saturation`, and `color_warmth` — same semantics as the Python OpenCV path in `main.py`.

## macOS (Homebrew)

```bash
brew install cmake opencv
cd cpp
cmake -B build -S . -DCMAKE_PREFIX_PATH="$(brew --prefix opencv)"
cmake --build build
```

Binary: `cpp/build/visual_features`

Optional: `export VISUAL_FEATURES_BIN=/absolute/path/to/visual_features`

## Linux

Install `libopencv-dev` (Debian/Ubuntu) or your distro’s OpenCV dev package, then:

```bash
cd cpp
cmake -B build -S .
cmake --build build
```
