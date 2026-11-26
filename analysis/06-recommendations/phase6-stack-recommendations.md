# Phase 6: Independent Engineering Recommendations

Goal: an **independent** app with comparable capability (continuous multi-slide canvas, seamless carousel export, photo editing, templates, text, masks, undo, autosave). The recommendations are informed by what SCRL's architecture shows works, and by where it carries legacy weight. They are not a plan to copy it.

## 1. Lessons from SCRL

| Observation | Implication for a new build |
|---|---|
| One continuous canvas in a fixed logical unit (1080/slide), sliced at export | **Adopt** the concept. Use resolution-independent units (slide-widths) so 1×/2×/3× export is a multiply |
| Editor on Android Views, model serialised **from** the View tree on save | **Avoid.** Make the document model the single source of truth; the renderer is a pure function of it |
| Snapshot undo of the whole project (`LinkedList<SavedProjectData>`) | Simple but memory-heavy for large docs. Prefer command/patch undo with coalescing |
| Two parallel models (legacy UIKit-named JSON + new KMP `Node` graph) | Design one versioned schema from day 1 (Phase 5 §6) |
| WebGPU compute (Dawn) for adjustments, LUTs, blur, JFA outlines | **Adopt** GPU compute, but through a portable layer (Skia shaders or wgpu), not Android-only Jetpack WebGPU (alpha) |
| Heavy ad/analytics SDK footprint (≈ 20 native libs, 5.5 MB extra DEX) | Keep the editor process lean. Ads inflate memory and startup |
| KMP shared module | Confirms the value of sharing domain/model logic across iOS and Android |

## 2. Framework evaluation

Scored 1–5 for this product (canvas-heavy, GPU, pixel-exact export, iOS + Android).

| Option | Canvas/render control | GPU image pipeline | Text quality | Cross-platform | Team velocity | Verdict |
|---|---|---|---|---|---|---|
| **Flutter** (Impeller) | 5: own renderer, `CustomPainter`, `Picture.toImage` gives WYSIWYG export | 4: fragment shaders (`FragmentProgram`, GLSL→SPIR-V). No compute shaders; multi-pass via offscreen images. Native plugin for heavy kernels | 4: SkParagraph. Rich text spans, decent shaping | 5: one codebase, identical pixels on iOS/Android | 5 | **Recommended (primary)** |
| **React Native** + react-native-skia | 4: Skia canvas via JSI is capable | 3: SkSL runtime effects. Complex pipelines become awkward across JS↔native | 4 | 4 | 4 (if team is JS) | Viable, but adds a JS bridge into a hot path |
| **Kotlin** (Android) / **KMP** + Compose Multiplatform | 4: Compose `Canvas`/`graphicsLayer`, or Views like SCRL | 4: AGSL `RuntimeShader` (API 33+), Vulkan or Jetpack WebGPU | 5 (Android) | 3–4: CMP iOS rendering is newer. Share domain via KMP | 4 | Strong if Android-first. Use KMP for model/storage |
| **Swift** (iOS native) | 5: Core Graphics / Metal, `UIGraphicsImageRenderer` | 5: Metal + Core Image (CIFilter, CIColorCube LUTs) | 5: TextKit 2 | 1 (iOS only) | 4 | Best iOS quality. Pair with Kotlin for Android = 2 codebases |
| **Skia** (as engine) | 5: the de-facto 2D engine (Flutter, Chrome, Android HWUI all use it or its descendant) | 4: SkSL runtime effects, GPU backends (Ganesh/Graphite) | 5: SkParagraph + HarfBuzz | 5 (C++ everywhere) | 2 if used directly | Use **indirectly** (via Flutter or RN-Skia), or directly in a C++ core only if you need a shared native renderer |
| **Rust** (core library) | 4: `tiny-skia` (CPU), `vello`/`wgpu` (GPU) | 5: `wgpu` compute shaders (WGSL) run on Metal/Vulkan/DX12/GL, the same model SCRL uses via Dawn | 3: `cosmic-text`/`parley` maturing | 5 via FFI (`flutter_rust_bridge`, UniFFI) | 3 | **Recommended for the image-processing core** (deterministic, testable, shared) |

## 3. Recommended stack

**Primary: Flutter UI + Rust imaging core.** Alternative: KMP (shared model/storage) + Compose on Android + SwiftUI/Metal on iOS, if native feel matters more than one codebase.

| Layer | Choice | Why |
|---|---|---|
| UI shell | Flutter 3.x (Impeller), Riverpod or Bloc | Single codebase. Impeller is predictable on both GPUs |
| Editor canvas | Custom `RenderBox`/`CustomPainter` driven by an immutable document. `InteractiveViewer`-style viewport you own | Full control of hit-testing, snapping, and WYSIWYG export with the same painter |
| Photo pipeline | Rust crate on `wgpu` (WGSL compute): exposure, contrast, saturation, temperature/tint matrix, highlights/shadows, vibrance, grain, sharpen, 3D-LUT (`.cube` 33³), separable/directional blur, JFA outlines. Bridge via `flutter_rust_bridge` with texture sharing (Flutter `Texture` widget) | One implementation, unit-testable on desktop, fast on mobile |
| CPU fallback / resampling | Rust `fast_image_resize` (Lanczos3), `image`, `zune-jpeg`. `libheif`/`libavif` for HEIC/AVIF decode | Handles low-end GPUs and decoding |
| Text | Flutter `Paragraph` (SkParagraph) with styled runs. Per-line background boxes from `getBoxesForRange` / line metrics | Rich text + per-line highlight like the observed feature |
| Fonts | Bundled open-licence fonts (Google Fonts OFL) + remote catalogue, cached on disk, loaded via `FontLoader` | Avoid licensing issues |
| Background removal | On-device: Apple Vision `VNGenerateForegroundInstanceMaskRequest` (iOS 17+), ML Kit Subject Segmentation (Android), or an ONNX model you license (e.g. a permissively licensed segmentation model via `onnxruntime`) | Privacy, offline |
| Video (later) | iOS AVFoundation, Android Media3 Transformer, or FFmpeg (LGPL build) | Platform encoders are smaller than FFmpeg |
| Persistence | Files-as-documents (`doc.json` + journal + content-addressed assets) + SQLite index (`drift`) | Portable, crash-safe, shareable (Phase 5 §7) |
| Serialization | JSON with explicit `version` + migrations (`json_serializable`/`freezed`) | Stable schema |
| Export | Offscreen `PictureRecorder` per slide at N× scale → `toImage` → encode JPEG/PNG (Rust `mozjpeg` for quality/size) → `MediaStore`/`PHPhotoLibrary` in slide order | Bounded memory: one slide at a time |
| Sharing | Android `ACTION_SEND_MULTIPLE`. iOS `UIActivityViewController`. Instagram via its documented share intents | No private APIs |
| Monetisation (optional) | RevenueCat or StoreKit 2 / Play Billing | — |

## 4. Architectural patterns

* **Unidirectional data flow**: `Document` (immutable) → `EditorState` (selection, viewport, tool) → render. User intents become `Command`s that produce a new `Document`.
* **Command pattern undo** with inverse patches + coalescing of continuous gestures. Nested transactions for sub-editors (a better-scoped version of SCRL's branch idea).
* **Scene graph with retained layers**: each layer caches its rasterised/processed content keyed by `(assetHash, editsHash, scaleBucket)`. Transforms are applied at composite time, so moving or rotating never reprocesses pixels.
* **Ports and adapters**: `ImageProcessor`, `Segmenter`, `Exporter`, `Storage` interfaces with platform/Rust implementations. Golden-image tests on the Rust core.
* **Renderer reuse**: preview and export share one `paintDocument(canvas, scale, clipRect)` function. Export = clip to slide rect + translate.

## 5. Performance techniques

1. **Proxy images**: decode to screen-size proxies (≈ 2× viewport density) for editing. Load full resolution only for export, one slide at a time.
2. **Sampled decode + Lanczos downscale**, and HEIC/AVIF native decode. Never decode full 48 MP originals on the UI thread.
3. **GPU compute chain with ping-pong textures**. Fuse cheap per-pixel ops (exposure, contrast, saturation, temperature, LUT) into **one** kernel. Keep blur/sharpen/JFA as separate passes.
4. **Dirty-rect and layer caching**: pictures per layer. Re-record only layers whose model changed.
5. **Viewport culling**: skip layers outside the visible world rect (long carousels of 10–20 slides).
6. **Debounced autosave + append-only journal** (no full-JSON rewrite per gesture). Thumbnails rendered on a background isolate.
7. **Memory budget**: LRU cache sized from available memory. Release on `didReceiveMemoryWarning`/`onTrimMemory`.
8. **Pixel-snapping at seams** during export, and world-space gradients/backgrounds so they run continuously across slides.
9. **Keep ad/analytics SDKs out of the editor hot path** (lazy-init after first frame, or a separate process for ads on Android).

## 6. Legal and IP guardrails for the new app

* Do not reuse SCRL's LUT PNGs, grid JSON, templates, fonts, stickers, icons, shaders, names or UI copy. Author new ones, or use permissively licensed sources (OFL fonts, CC0 textures).
* "Seamless carousel" slicing is a generic, widely implemented technique. Implement it from the independent design in Phase 5 §8.
* Open-source components seen in SCRL (Aire, avif-coder, FFmpeg, Dawn, ZoomLayout) have their own licences (Apache-2.0/BSD/LGPL). If you choose any of them, comply with their terms directly. The recommended stack above does not require them.
