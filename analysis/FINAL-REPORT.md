# SCRL 1.35.2 (Android): Reverse-Engineering Technical Report

**Target**: `com.appostrophe.scrl_1.35.2.xapk` · SHA-256 `8a9899c7…7777` · package `com.appostrophe.scrl` · versionCode 310 · minSdk 32 / targetSdk 36 · arm64-v8a.
**Date**: 2026-11-26 · **Method**: static (JADX 1.5.7, APKTool 3.0.3, REA 6.10.1, custom scanners) + dynamic (Android 14 emulator, free tier, passive observation).
**Purpose**: understand the engineering architecture in order to design an **independent** application. No proprietary code, templates or assets are reproduced.

Classification used throughout: **VERIFIED** (direct artifact/runtime evidence) · **INFERRED** (reasoned from verified facts) · **UNKNOWN**.

| Phase | Document |
|---|---|
| 1 Environment & APK | [01-environment/phase1-environment.md](01-environment/phase1-environment.md) |
| 2 Static RE | [02-static/phase2-static.md](02-static/phase2-static.md) (+ evidence files in `02-static/`) |
| 3 Core engineering | [03-core/phase3-core-engineering.md](03-core/phase3-core-engineering.md) |
| 4 Dynamic | [04-dynamic/phase4-dynamic.md](04-dynamic/phase4-dynamic.md) (+ logs, view trees, exports) |
| 5 Architecture | [05-architecture/architecture.md](05-architecture/architecture.md) |
| 6 Recommendations | [06-recommendations/phase6-stack-recommendations.md](06-recommendations/phase6-stack-recommendations.md) |

---

## 1. Executive summary

1. **Native Kotlin app, not Flutter or React Native.** The app shell, onboarding, home and sheets use Jetpack Compose (1.12, Material3, Navigation3). The **editor canvas is classic Android Views** (`CanvasZoomLayout` › `CanvasContentLayout` › `CanvasView`), with Compose overlays for chrome. A KMP module `com.scrl.shared` holds a newer cross-platform document model, font catalogue and GPU shader-reflection types. VERIFIED.
2. **The "seamless carousel" is one wide canvas.** `CanvasView` is `panels × 1080` by `1080 × aspect` logical px (runtime: 1 slide → 1080×1350, 2 slides → 2160×1350). On export, `ud1` slices it into 1080-wide slide rects; any item intersecting a rect is drawn into that slide. A seam-crossing item therefore appears in both images and lines up exactly. Runtime check: mean colour step across the exported seam = 2.76 vs 16.5 for neighbouring columns inside a slide. VERIFIED.
3. **Export**: per slide `ARGB_8888` bitmap at 1×/2×/3× (1080×1350 / 2160×2700 / 3240×4050), JPEG q=100, inserted into `MediaStore` `Pictures/` as `MyImage-<unixSeconds>-NN.jpg` (zero-padded, so gallery order = post order). Video slides go through FFmpeg filter graphs. VERIFIED.
4. **Photo processing is GPU compute via Jetpack WebGPU (Google Dawn)**: 16 WGSL kernels with reflection JSON (adjustments, LUT filters, rotated directional blur, Jump-Flood outlines, sharpen). Rust libraries provide HEIC/AVIF decode (avif-coder) and Lanczos downscaling (Aire). VERIFIED statically. Runtime NOT exercised.
5. **State**: MVVM (`EditorViewModel` → `StateFlow`). Undo/redo is a **snapshot stack of the entire `SavedProjectData`**, with nested branches for sub-editors (e.g. Slides tool) and step sessions for in-place tools. History is in-memory only. VERIFIED.
6. **Persistence**: Room3 + bundled SQLite. `ProjectData(id, createdAt, modifiedAt, thumbnailUri, projectData JSON)`. Saves come from walking the live View tree (`"save triggered"`) on `onPause` and 22 edit-commit call sites. VERIFIED.
7. **Obfuscation**: R8 repackaged 14,672 classes, but kotlinx.serialization descriptors (195 schemas), data-class `toString` names (707) and Kotlin metadata on kept classes survived. That made most of the domain model recoverable. VERIFIED.

## 2. Findings ledger

| # | Finding | Class | Evidence |
|---|---|---|---|
| F1 | Kotlin/Compose app. No Flutter/RN runtimes | VERIFIED | lib/asset inventory, `kotlin_module`, `composeResources` |
| F2 | Editor = View hierarchy; `CanvasZoomLayout` extends otaliastudios ZoomLayout | VERIFIED | `activity_editor.xml`, `gad.java` imports `com.otaliastudios.zoom.R`, runtime view tree |
| F3 | Canvas = `panels·1080 × 1080·ratio` | VERIFIED | `CanvasView` ratio switch + `qp9.h(...)`; runtime 1080×1350 / 2160×1350 |
| F4 | Slide membership by rect intersection; 3 px video seam nudge | VERIFIED | `ud1.java` ≈2130–2175 |
| F5 | Seam-continuous export | VERIFIED | `export-output/*.jpg` pixel analysis |
| F6 | Export 1×/2×/3× JPEG q100 → MediaStore `Pictures/`, name `MyImage-<s>-NN` | VERIFIED | `h57.java`, `tc1.java`, runtime MediaStore query |
| F7 | Item taxonomy: canvasImage, templateBounding, templateImage, text, video, grid, gridSlot, frame, shape | VERIFIED | `new ue1("…")` per class; New-Layer menu |
| F8 | Masks via `saveLayer` + `PorterDuff DST_IN`, rounded corners via `clipPath`, shape booleans via `Path.Op` | VERIFIED (API use) | `ylb`, `lf1`, `lx9` |
| F9 | Text: EditText/StaticLayout + span ranges + per-line background view. Remote font catalogue | VERIFIED | `CustomEditText`, `TextBackgroundView`, `TextStyleRange`, `ApiFontFamily` |
| F10 | Gestures: custom pan/scale/rotate callbacks, `atan2` rotation detector, `hypot` handle | VERIFIED | `CanvasZoomLayout` metadata, `on9`, `ln9` |
| F11 | Undo = snapshot LinkedList + `BranchEntry` + `Session` | VERIFIED | `ly7`, `ky7`, `gy7`/`hy7` toString |
| F12 | History not persisted | VERIFIED | runtime: reopen → undo disabled |
| F13 | Room3 schema (7 tables), project JSON blob, upsert | VERIFIED | `l50.java`, `hdd.java` |
| F14 | Autosave on pause + edit commits | VERIFIED (call sites, runtime) / INFERRED (edit-commit semantics) | `EditorActivity.p1/q1`, 22 callers |
| F15 | WebGPU/Dawn compute pipeline, 16 WGSL kernels, async pipeline cache | VERIFIED static / UNKNOWN runtime | assets, `v56`, `ta`, `w35` |
| F16 | Background removal = ML Kit Subject Segmentation + manual erase with own undo | VERIFIED static / UNKNOWN runtime | Play Services module, `vw3` |
| F17 | Templates/grids: remote JSON + bundled grid anchors (anchor-quad slot model) | VERIFIED schema / INFERRED fetch path | `repo.template.api.model.*`, `assets/grids` |
| F18 | Legacy item JSON uses UIKit names → shared with iOS app/server | INFERRED | `TemplateItemDataViewModel` fields |
| F19 | KMP `com.scrl.shared` node graph with keyframes/tracks is a next-gen model, little used yet | INFERRED | 6 referencing classes, `Keyframe`, `Track`, `Easing` |
| F20 | Backend: Heroku REST `/api/v1/me…`, `api-web.scrl.com`, `scrl.com/api/v1/get-shared-template`, RevenueCat | VERIFIED (strings) / UNKNOWN (traffic) | string constants. Runtime saw `api.revenuecat.com` only |
| F21 | Memory: `largeHeap`, sampled decode, Lanczos, `onTrimMemory` cache flush, per-slide rendering | VERIFIED | manifest, `kv0`, `q4b`, `l65`, `SCRLApplication` |
| F22 | Editor PSS ≈ 290 MB on emulator (incl. ad SDKs, 2 WebViews) | VERIFIED (emulator only) | `meminfo-editor.txt` |

## 3. Architecture at a glance

```mermaid
flowchart LR
  subgraph Shell[Compose shell]
    Home --> NewProject
    Templates
    Projects
  end
  NewProject --> Editor
  Templates --> Editor
  Projects --> Editor
  subgraph Editor[EditorActivity - Views]
    Zoom[CanvasZoomLayout<br/>viewport + gestures] --> Canvas[CanvasView<br/>N x 1080 world]
    Canvas --> Items[Item views<br/>image/text/grid/frame/shape/video]
  end
  Items -->|photo edits| GPU[WebGPU / Dawn<br/>WGSL compute]
  Editor --> VM[ViewModel + snapshot history]
  Items -->|serialize| JSON[SavedProjectData JSON] --> Room[(Room3 SQLite)]
  Editor --> Export[Slice per 1080 rect<br/>raster x1/x2/x3 → JPEG] --> Gallery[(MediaStore Pictures)]
```

Full diagrams (system, dependency graph, rendering pipeline, data flow, coordinate system): `05-architecture/architecture.md` §1–5.

## 4. How the core features work (one paragraph each)

* **Continuous canvas.** One logical world, 1080 units per slide, inside a pan/zoom viewport. Items are child Views positioned with translation/scale/rotation. Seam guides are drawn in `dispatchDraw`. Slide add/remove/reorder shifts item x-positions by ±1080.
* **Carousel segmentation.** For slide *i*, rect `[i·1080, (i+1)·1080)`. Membership is by hit-rect intersection, clipped to the parent mask container. Each slide renders with the canvas translated by `−i·1080`.
* **Transforms/cropping.** View properties on screen and matrix concat for export. Photos sit inside masked containers with their own content offset/zoom (iOS-style `contentOffset`/`zoomScale`). Crop presets 1:1…16:9 + rotate.
* **Masks.** Offscreen layer + `DST_IN` alpha mask, `clipPath` corners, Jump-Flood GPU outlines for cut-outs and stickers.
* **Text.** Platform text layout with styled ranges (size, colour, tracking, font, strike, shadow) and a separate per-line rounded background renderer.
* **Undo/redo.** Push full project snapshots. Undo restores the previous snapshot and rebuilds views. Sub-editors open a branch with its own stack and commit/cancel.
* **GPU.** HWUI (Skia/OpenGL) composites the canvas. WebGPU compute kernels process photos (adjust → LUT → blur → sharpen) with cached pipelines.
* **Export.** Sequential per-slide rasterisation, bounded memory, JPEG q100, ordered filenames, analytics row in `exported_project`.
* **Persistence.** A single JSON blob per project in SQLite plus a thumbnail file. Media referenced by URI. Saved on pause and after edits.

## 5. Independent design for the new app (summary)

* **Schema**: resolution-independent document in slide-width units, explicit z-ordered layers, non-destructive edit op lists, guide/cell grids, styled text runs (`05-architecture/architecture.md` §6).
* **Storage**: document files + append-only journal + content-addressed assets; SQLite as index only (§7).
* **Export algorithm**: render each slide through the same painter as the preview, world-space backgrounds, pixel-snapped seams, one slide in memory at a time (§8).
* **Pseudocode**: gesture routing, seam snapping, GPU pipeline with caching, command undo with coalescing, slide insert/remove/move (§9).
* **Stack**: **Flutter (Impeller) UI + Rust/wgpu imaging core** (recommended), or KMP + native UIs. Evaluation of Flutter, React Native, Kotlin, Swift, Skia and Rust in `06-recommendations` §2.

## 6. Limitations and open questions

| Area | Status | What would close it |
|---|---|---|
| Exact per-item export draw code (coroutine bodies, some methods not decompiled) | partly UNKNOWN | JADX `--fallback`/smali reading of `ud1`/`ug9`, or Frida tracing on a device |
| WebGPU filters and ML Kit segmentation at runtime | UNKNOWN | locate the filter entry in the UI on a physical arm64 device |
| App's own network requests and template payloads | UNKNOWN (no TLS interception by design) | an authorised test build or vendor-provided API docs |
| Native internals (Aire, avif-coder, Dawn) | not deep-dived | these are open-source projects. Read upstream sources rather than disassembling |
| Room DB contents / JSON blob on device | UNKNOWN | debuggable build or rooted test device (not used) |
| Performance numbers | emulator-only, not representative | profile on a physical mid-range device |

## 7. Ethics and IP compliance

* The original XAPK was never modified. All work ran on extracted copies.
* No authentication, subscription, licensing, certificate or integrity control was bypassed. The paywall was dismissed only with the app's own control.
* No proprietary source, LUTs, grid JSON, templates, fonts or other assets are reproduced. Schemas are described structurally. Pseudocode and the schema in Phase 5 are independently written.
* Tools installed with user approval into `tools/`. The Android SDK licence was accepted with explicit user consent.
