# Platform compatibility

Phase 1 results, 2026-11-26, build from `feature/phase-1-foundation` (Flutter 3.50.1, Dart 3.14.0, Windows 11 host). "Verified" means it was actually run or built; anything else is marked as not tested.

## Matrix

| Target | Build | Runs | Layout checked | Export | Status |
|---|---|---|---|---|---|
| Android (API 34 x86_64 emulator, Impeller/OpenGLES) | debug APK and release APK OK | Yes: add shape/circle/text/slide, drag, undo, export dialog; no logcat errors | Phone portrait | Renders every slide, then shows a Phase 2 message; no gallery or share sheet yet | Verified (emulator only) |
| Chromium (in-app browser, production web build) | `flutter build web --release` OK (CanvasKit) | Yes: full editing flow, no console errors | Phone 375 px, tablet, desktop; no horizontal overflow | 3 PNG downloads observed by intercepting the download click | Verified |
| Chrome (headless screenshot) | same build | Renders | Tablet 820x1180, desktop 1440x900 | Not exercised | Rendering verified only |
| Edge (headless screenshot) | same build | Renders | Tablet 820x1180, desktop 1440x900 | Not exercised | Rendering verified only |
| Firefox 160 (WebDriver BiDi) | same build | Renders | 390x844, 820x1180, 1440x900; `overflowX` false | Not exercised | Rendering verified only |
| iPhone / iPad | iOS project is scaffolded | **Not tested** (no macOS/Xcode here) | Not tested | Not tested | **Unverified** |
| Safari (macOS and iOS) | Same web build | **Not tested** | Not tested | Not tested | **Unverified** |
| Physical Android / iOS devices | n/a | **Not tested** | Not tested | Not tested | **Unverified** |
| Mobile browsers (real devices) | Same web build | **Not tested**; only desktop browsers emulating a phone-size viewport | Viewport only | Not tested | **Unverified** |

## Responsive layouts (width of the editor area)

| Class | Width | Chrome |
|---|---|---|
| Compact | < 600 px | Bottom toolbar, bottom navigation outside the editor |
| Medium | 600 to < 1000 px | Navigation rail plus a tool rail |
| Expanded | >= 1000 px | Tools and layers panel, canvas, inspector panel |

Covered by widget tests at 320, 390, 844x390, 820 and 1440 px wide (no overflow exceptions).

## Capability notes

| Area | Android / iOS | Web |
|---|---|---|
| Rendering | Impeller where supported (verified on Android) | CanvasKit (built and run). Wasm dry run passed; Skwasm build not run |
| Persistence | Drift/SQLite (code compiled, not exercised in a run) | localStorage JSON (~5 MB quota, errors surfaced). IndexedDB/OPFS is not implemented yet |
| Photo originals | App-local files, content-addressed (verified on the Android emulator: survive a force-stop and relaunch) | IndexedDB, content-addressed (verified in Chrome: survive a full reload) |
| Export formats | PNG only | PNG only |
| Export delivery | Stub (Phase 2 message) | One download per slide |
| Photo import | System document picker via `file_selector`: verified on the emulator (one photo) | Drag-and-drop verified in Chrome using a synthetic drop event (not a real OS drag); file picker not exercised |
| WebGPU | Not used | Not required; detected only for the inspector |

## Known limits

- JPEG export is unavailable (no `dart:ui` encoder); planned for Phase 2.
- Multiple downloads trigger a browser prompt; a zip option is on the roadmap.
- `desktop_drop` is pinned below 0.9.0 because 0.9+ needs `cross_file ^0.4` while `file_selector` needs `^0.3`.
- Android SDK is reached through the junction `C:\dev\android-sdk` because the repo path contains spaces.
- Frame timings and memory on real hardware have not been measured.
- The inspector line "Browser storage: OPFS ready" only means the API exists; reword it (UI owner).
- Deleting `tools/` breaks Android builds because the SDK junction points into it.
- `applicationId` is provisional (`com.unframe.unframe`). App and web icons are still the Flutter template's.
- `analysis/` still tracks raw reverse-engineering evidence files from earlier automation (serializer field dumps, native symbol lists). Review before the repository goes public.
- GitHub Actions CI is configured but has not run on GitHub yet.

## Phase 2 readiness

Ready to start, with conditions. First Developer A tasks: persistent assets (A-01), native export sink (A-05) and JPEG encoder (A-10), because they block a usable editor. Developer B can start in parallel against the in-memory fakes. Make no iOS or Safari claim until real testing happens.

## Reproducing

```powershell
flutter analyze; flutter test
cd packages/unframe_core; dart analyze; dart test; cd ../..
flutter build web --release
flutter build apk --debug
```
