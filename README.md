# Unframe

**Create beyond boundaries.**

A mobile photo editor designed for continuous canvas editing, seamless carousel creation, intuitive image manipulation and high-resolution export.

![Status](https://img.shields.io/badge/status-research%20%26%20design-lightgrey)
![Platform](https://img.shields.io/badge/platform-Android%20(planned)-3DDC84?logo=android&logoColor=white)
![Docs](https://img.shields.io/badge/docs-Markdown%20%2B%20Mermaid-informational)

Category: Mobile Photo Editing & Creative Design

---

## Overview

Unframe is an independently engineered mobile editor for building multi-slide posts on a single continuous canvas. Images, text and shapes can sit across slide boundaries. On export, the canvas is cut into individually sized images that line up seamlessly when swiped.

The project is in its **research and design phase**. This repository holds the engineering groundwork: platform research, an architecture design, a document schema and export algorithms. **No application code has been written yet.**

## Problem and motivation

Carousel posts are usually designed one slide at a time, so layouts that flow across slides need manual alignment and cropping. Unframe treats the whole carousel as one canvas:

- Content that crosses a seam is drawn once and split precisely at export, with no manual slicing.
- Backgrounds and gradients are defined in world space, so they continue across slides.
- One document format describes both templates and user projects.
- Export renders each slide at full resolution, independently of screen size.

## Feature status

### Completed (in this repository)

| Area | Deliverable |
|---|---|
| Platform research | Static and runtime study of how a shipped Android carousel editor implements canvas, segmentation, GPU filters, undo and persistence ([analysis/](analysis/)) |
| Architecture design | Component, rendering-pipeline and data-flow design for Unframe ([analysis/05-architecture/architecture.md](analysis/05-architecture/architecture.md)) |
| Document schema | Draft resolution-independent JSON schema for projects and templates (same file, section 6) |
| Export algorithm | Per-slide offscreen render and encode design (same file, section 8) |
| Core pseudocode | Gesture routing, seam snapping, GPU photo pipeline, undo/redo, slide add/remove (same file, section 9) |
| Tooling | Small Python helpers used during research ([analysis/scripts/](analysis/scripts/)) |

### Planned (not implemented)

- Continuous multi-slide canvas with pan, zoom and per-layer transforms
- Seamless carousel export at configurable resolution
- Image layers with crop, flip, rounded and shaped clipping, and masks
- Text layers with rich styling and per-line backgrounds
- Non-destructive adjustments (exposure, contrast, saturation, LUT filters, blur) on the GPU
- Undo/redo
- Project persistence with autosave
- Templates built on the same document format

## Technology

### Used in this repository

| Purpose | Tool |
|---|---|
| Documentation | Markdown, Mermaid |
| Research tooling | JADX 1.5.7, Apktool 3.0.3, Android SDK emulator |
| Helper scripts | Python 3 (standard library only) |

### Application stack

Not chosen yet. The candidate evaluation (Kotlin, Flutter, React Native, Swift, Skia, Rust) is in progress and will be published in `analysis/06-recommendations/`. The architecture design assumes a GPU-backed 2D renderer and an embedded SQLite store, but neither is final.

## Architecture (design)

The diagrams below describe the planned design, not running code.

### System overview

```mermaid
flowchart LR
    UI[Editor UI] --> VM[Editor state]
    VM --> DOC[(Document model<br/>JSON, versioned)]
    VM --> HIST[Undo / redo history]
    DOC --> R[Canvas renderer]
    R --> GPU[GPU photo pipeline]
    DOC --> STORE[(Project store<br/>SQLite + asset files)]
    DOC --> EXP[Carousel exporter]
    EXP --> R
    EXP --> OUT[Slide images<br/>01..N]
```

### Coordinate model

All geometry is stored in units of one slide width. Slide `i` covers the world rectangle `[i, i + 1) × [0, h/w)`. This keeps documents resolution-independent: the same file renders on screen at any zoom and exports at any target width.

### Export pipeline

```mermaid
flowchart TD
    A[Document] --> B[Resolve assets at export scale]
    B --> C{For each slide i}
    C --> D[Allocate offscreen surface<br/>slideWidthPx × slideHeightPx]
    D --> E[Scale world→px, translate by −i]
    E --> F[Draw background in world space]
    F --> G[Draw layers intersecting slide i, in z-order]
    G --> H[Encode JPEG/PNG, zero-padded name]
    H --> I[Release surface]
    I --> C
    C -->|done| J[Write files in order to the gallery]
```

Export reuses the on-screen renderer, so what you see is what you export. Only one slide surface is held in memory at a time.

### Rendering and image processing

Photo adjustments are designed as a non-destructive list of operations stored on each image layer. The list is evaluated on the GPU with cached intermediate results and re-run only from the first changed step. See [architecture.md, section 9.3](analysis/05-architecture/architecture.md).

## Repository structure

```text
.
├── README.md
├── analysis/
│   ├── 01-environment/      # research environment and target inspection
│   ├── 02-static/           # static-analysis findings (dependency, native-library and schema notes)
│   ├── 03-core/             # core engineering study: canvas, export, undo, GPU, persistence
│   ├── 04-dynamic/          # runtime observations from an emulator
│   ├── 05-architecture/     # Unframe architecture, schema, export design, pseudocode
│   ├── 06-recommendations/  # technology stack evaluation (in progress)
│   └── scripts/             # Python research helpers
└── .claude/                 # local automation (repository sync hook)
```

## Setup

There is no application to build yet. To read the documentation:

```bash
git clone https://github.com/Ashwell-CG/Unframe.git
cd Unframe
```

The helper scripts need Python 3 and nothing else:

```bash
# Print printable strings matching a regex from binary files
python -I analysis/scripts/strs.py '<regex>' <file> [<file> ...]

# Extract serializer field names from decompiled sources (file list on stdin)
grep -rlE '<pattern>' <sources-dir> | python -I analysis/scripts/serfields.py <sources-dir> <out.json>
```

## Development status

| Phase | State |
|---|---|
| Research | Done |
| Architecture and schema design | Draft complete |
| Technology stack decision | In progress |
| Prototype: canvas and export | Not started |
| Editing features | Not started |
| Public release | Not started |

## Roadmap

1. Finalise the technology stack and the rendering backend.
2. Build a prototype with a continuous canvas, image layers and seamless export.
3. Add document persistence with autosave and undo/redo.
4. Add the GPU adjustment pipeline and LUT filters.
5. Add text layers and typography.
6. Add masks, shapes and templates.

## Known limitations

- No application code exists yet. Every feature listed under "Planned" is unimplemented.
- The architecture and schema are drafts and will change during prototyping.
- Research findings come from static analysis of obfuscated code and a single emulator session, so parts of them are inferred rather than confirmed. Findings in the phase 1–3 documents are labelled VERIFIED, INFERRED or UNKNOWN.
- No performance numbers have been measured for Unframe.

## Author

Ashwell. GitHub: [Ashwell-CG](https://github.com/Ashwell-CG)
