# Cross-Modal Soundscape Generation (Semantic Retrieval + Granular Synthesis)

This project generates ambient soundscapes from images by:

- Using a CLIP model in Python to map images to semantic labels (e.g. `forest`, `ocean`, `city`, `industrial`).
- Selecting an audio sample associated with the best-matching label.
- Sending the selected sample information to SuperCollider via OSC.
- Rendering an evolving granular soundscape in SuperCollider using `TGrains`.

## Tech stack

- **Python** — CLI, CLIP retrieval, OSC client
- **PyTorch** + **open_clip** — image–text similarity (ViT-B-32)
- **Pillow** — image loading
- **python-osc** — send selection to SuperCollider
- **SuperCollider** — granular synthesis (TGrains), OSC server, reverb (FreeVerb2)

