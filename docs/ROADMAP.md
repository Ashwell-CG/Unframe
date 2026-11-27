# Roadmap

Each phase ends with a pull request into `develop` (not auto-merged). Phase boundaries are checkpoints, not deadlines.

| Phase | Goal | Exit criteria |
|---|---|---|
| 1. Foundation | Flutter foundation for Android, iOS, web. Pure-Dart core, adapters, responsive shell, CI, docs | analyze, test, `build apk`, `build web` green. Emulator and browsers checked. Docs and backlogs complete |
| 2. Editor core | Real editing on the continuous canvas | Import photos (picker, drag-and-drop), place/move/scale/rotate layers with handles, snapping to seams, add/remove/reorder slides, undo/redo, autosave and reopen, PNG export on web and native |
| 3. Photo editing | Non-destructive adjustments and filters | Exposure, contrast, saturation, temperature/tint, highlights/shadows, sharpen, original LUT filters. Fragment-shader (Impeller/CanvasKit) pipeline with CPU fallback |
| 4. Templates and grids | Template schema in use | Template browser, placeholder replacement, resizable grids (original designs only) |
| 5. Text and typography | Rich text | Styled runs, fonts (OFL), alignment, backgrounds, text on seams |
| 6. Masks and cut-outs | Clipping and subject removal | Shape masks, rounded corners, manual erase, on-device background removal behind an interface |
| 7. Storage and export hardening | Durable projects and high-res export | Drift on sqlite3.wasm/OPFS for web, `navigator.storage.persist()`, JPEG encoder, 2x/3x export within `ExportLimits`, gallery/MediaStore/Photos, share sheet, zip download |
| 8. Performance | Heavy processing off the UI thread | Rust core with wgpu (native) and WebAssembly (web) behind existing ports. WebGPU optional with fallback |
| 9. Release | Distribution | Signing, store listings, web hosting, privacy and licence review |

## Parallel workstreams

Backlogs with owners and dependencies: [Developer A: core and engine](backlog/dev-a-core.md), [Developer B: UI/UX](backlog/dev-b-ui.md). Work starts from the shared contracts in `packages/unframe_core/lib/src/ports.dart`, so neither developer waits for the other.

## Known blockers and risks

See `PROGRESS.md` and the compatibility matrix `COMPATIBILITY.md` (added after verification).
