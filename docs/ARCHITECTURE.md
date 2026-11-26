# Architecture

Unframe is a Flutter app with a **pure-Dart shared core** and **thin platform adapters**. The design follows the independent research in `analysis/05-architecture/architecture.md` (resolution-independent document, one renderer for screen and export) without reusing any proprietary code or assets.

## Repository layout

```text
packages/unframe_core/        Developer A. Pure Dart. No Flutter, dart:ui, dart:io.
  lib/src/geometry.dart         Vec2, Rect2, Affine2
  lib/src/canvas.dart           CanvasSpec, AspectRatioSpec, Viewport (coordinate system)
  lib/src/document.dart         UnframeDocument, Layer (image/text/shape), Template, JSON schema v1
  lib/src/history.dart          Command, History (undo/redo, gesture coalescing), EditorSession
  lib/src/export.dart           ExportPlan, ExportLimits, ExportEngine
  lib/src/ports.dart            Interfaces implemented by adapters (see below)
lib/
  main.dart                   Entry point
  app/                        Developer B. App shell, theme, breakpoints, composition root (providers.dart)
  features/                   Developer B. One folder per feature
    editor/  projects/  templates/
  engine/                     Developer A. Flutter-side rendering (shared painter, slide renderer, encoder)
  platform/                   Developer A. Adapters behind conditional exports
    platform.dart               conditional export: native/ or web/
    native/                     Drift/SQLite repository, native export sink
    web/                        localStorage repository, browser download sink, capability detection
    memory_stores.dart          in-memory fallbacks (tests, previews)
    file_selector_image_importer.dart
test/                         App tests. Core tests live in packages/unframe_core/test
docs/                         This documentation (ADRs in docs/adr, backlogs in docs/backlog)
.github/                      CI, issue and PR templates
analysis/                     Reverse-engineering research (read-only reference, not shipped)
```

## Layers and dependency direction

```mermaid
flowchart TB
  UI["features/* (UI, Developer B)"] --> State["Riverpod controllers (app/, features/*)"]
  State --> Core["unframe_core (document, history, export plan)"]
  State --> Ports["ports.dart interfaces"]
  Engine["engine/ (CustomPainter, slide renderer, encoder)"] -. implements .-> Ports
  Platform["platform/ (Drift, localStorage, downloads)"] -. implements .-> Ports
  Core --> Ports
```

Rule: arrows point inward. `unframe_core` imports nothing from the app. `features/*` never import `platform/native` or `platform/web`.

## Interfaces between modules (ports)

| Port | Purpose | Implemented in |
|---|---|---|
| `DocumentRepository` | Persist project documents | `platform/native` (Drift), `platform/web` (localStorage), memory |
| `AssetStore` | Content-addressed media bytes | memory now; Drift/OPFS later |
| `ImageImporter` | File picker, drag-and-drop, camera roll | `file_selector_image_importer.dart` |
| `SlideRenderer` | Draw one slide to pixels | `engine/flutter_slide_renderer.dart` |
| `ImageEncoder` | Pixels to PNG/JPEG | `engine/` (PNG now, JPEG planned) |
| `ExportSink` | Deliver files (download, gallery, share) | `platform/web` download, native pending |
| `DeviceCapabilities` | Feature detection for fallbacks (WebGPU, OPFS, texture limits) | `platform/*` |

## Canvas coordinate system

World space is resolution independent: **1.0 = one slide width**. Slide `i` covers `x in [i, i+1)`, `y in [0, slideHeight)` where `slideHeight = aspect.h / aspect.w`. A layer is a box (`center`, `size`, `rotation`, flips) in world units. Export multiplies by the chosen slide width in pixels (1080 = 1x). A layer crossing a seam is rendered into both neighbouring slides from the same world transform, so slices align exactly.

View space maps world to screen: `view = world * zoom + pan` (`Viewport`).

## Responsive layout

`WindowClass` breakpoints: compact (< 600 dp: phone, bottom toolbar), medium (600-1023 dp: tablet, tool rail), expanded (>= 1024 dp: sidebar tools, central canvas, inspector). Layouts adapt, they are not a stretched mobile UI.

## Working in parallel without conflicts

- Developer A owns `packages/unframe_core`, `lib/engine`, `lib/platform`. Developer B owns `lib/app`, `lib/features`, UI tests.
- **Contracts** (`ports.dart`, `document.dart` JSON schema, `lib/app/providers.dart`) change only through a small PR reviewed by both developers, merged before dependent work.
- B develops against fakes (`memory_stores.dart`, in-memory renderer) so UI work never waits on A.
- Each feature lives in its own folder with its own tests, which keeps diffs disjoint.
