# Platform compatibility (Phase 1)

Status as of 2026-11-26, app version 0.1.0, Flutter 3.50.1. The emulator and browser rows were run by the Phase 1 verification session and are recorded here as reported; they were not re-run by the author of this document. "Not tested" means exactly that: no claim is made.

## Matrix

| Target | Build | Run | Result |
|---|---|---|---|
| Android emulator (API 34, x86_64, Impeller/OpenGLES) | `flutter build apk --debug` OK (162 MB) | Launches. Add shape, circle, text and slide, drag, undo and the export dialog work. Export renders the slides, then shows the Phase 2 "gallery" message (native sink is a stub). No logcat errors | Verified on emulator |
| Android physical device, tablet, stylus | n/a | Not tested | Unknown |
| Chrome (production web build, CanvasKit) | `flutter build web --release` OK (about 40 MB; Wasm dry run passed) | Full flow in an in-app Chromium: edit, undo, export, autosave to localStorage. Export downloaded `untitled-carousel-01..03.png` (checked by intercepting the download link, not by a file on disk). No console errors. No horizontal overflow at 375 px. Headless render at 820x1180 and 1440x900 (desktop shows the three-panel layout) | Verified |
| Microsoft Edge | same build | Headless render at 820x1180 and 1440x900 | Render checked only |
| Firefox 160 | same build | Rendered through WebDriver BiDi at 390x844, 820x1180, 1440x900. No horizontal overflow | Render checked only (no full editing flow) |
| Mobile web (phone viewports) | same build | Viewport emulation at 375 and 390 px width only | Layout checked only. Real devices not tested |
| Tablet and desktop viewports | same build | 820x1180 and 1440x900 | Verified (layout) |
| iOS | Not built (needs macOS and Xcode) | Not tested | **Not verified** |
| Safari (macOS and iOS) | n/a | Not tested | **Not verified** |

Not tested anywhere: web file-picker import, drag-and-drop import, mobile-web export, touch pinch on a real device, stylus input, accessibility tooling.

## Automated checks

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | clean |
| `flutter analyze` | no issues |
| `flutter test` (app) | 10 passed (including no-overflow tests at phone, tablet and desktop widths) |
| `dart analyze` and `dart test` in `packages/unframe_core` | clean, 30 passed |
| `flutter build web --release` | OK |
| `flutter build apk --debug` | OK |
| `flutter build apk --release` | not confirmed |
| GitHub Actions CI | configured, not yet run on GitHub |

## Known limitations and blockers

1. Web storage is `localStorage` (small quota), not IndexedDB/OPFS yet. The inspector line "Browser storage: OPFS ready" only means the API exists; the UI owner should reword it.
2. `AssetStore` is memory-only: imported photos disappear after a reload and image layers become placeholders. Backlog A-01.
3. Export is PNG only. No JPEG encoder. Backlog A-10.
4. The native export sink is a stub: Android and iOS exports are not saved anywhere yet. Backlog A-05.
5. `desktop_drop` is pinned below 0.9.0 (resolved 0.8.4) because 0.9+ needs `cross_file ^0.4` while `file_selector` needs `^0.3` (ADR 0008).
6. On the Windows dev machine the Android SDK is reached through the junction `C:\dev\android-sdk`, which points into `tools/android-sdk`. Deleting `tools/` breaks Android builds until the SDK is reinstalled.
7. `applicationId` is provisional (`com.unframe.unframe`) and the app and web icons are still the Flutter template's.
8. `analysis/` still holds raw reverse-engineering evidence files (serializer field dumps, native symbol lists) that earlier automation committed. Review before the repository is made public.

## Phase 2 readiness

Ready to start, with conditions: items 2, 3 and 4 are the first Developer A tasks because they block a usable editor (photos that survive reloads, JPEG, saving exports on phones). Developer B can start in parallel against the fakes. No iOS or Safari claim should be made until real testing happens.
