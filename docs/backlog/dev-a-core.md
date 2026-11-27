# Backlog: Developer A (core engineering)

Owns `packages/unframe_core`, `lib/engine`, `lib/platform`. Branch names: `feature/core-<topic>`, `feature/engine-<topic>`, `feature/platform-<topic>`.

## Phase 2
- **A-01** Asset pipeline: decode with capped size, hash, `AssetStore` backed by Drift (native) and IndexedDB/OPFS (web). Quota-aware.
- **A-02** Layer transform math: scale/rotate about a pivot, handle hit-testing, snapping to seams, centre and slide edges (pure core, unit tested).
- **A-03** Slide operations: insert, delete, move slide with correct shifting of layers (core commands + tests).
- **A-04** Shared painter: image layers with cover/contain, opacity, clipping; used by screen and export (`engine/`).
- **A-05** PNG export on web and native; `ExportSink` for Android (MediaStore) and iOS (Photos), share sheet.
- **A-06** Autosave pipeline: debounce, journal for crash recovery, `StorageFailure` handling.

## Phase 3-4
- **A-07** Edit-op pipeline: `EditOp` to shader passes, proxy images, cache keyed by (asset, edits, scale).
- **A-08** Fragment-shader filters with CPU fallback and capability detection (`DeviceCapabilities`).
- **A-09** Template schema validation, migrations framework for `schemaVersion`.

## Phase 7-8
- **A-10** JPEG encoder adapter (web canvas.toBlob, native codec).
- **A-11** Drift on sqlite3.wasm for web, `navigator.storage.persist()` request.
- **A-12** Rust core spike: FFI (native) and Wasm (web) behind existing ports. wgpu only after A-07 baseline.

## Always
- Keep `unframe_core` free of Flutter, `dart:ui`, `dart:io`. Add tests with every change. Announce port changes to Developer B before merging.
