## What and why

<!-- One or two sentences. Link the issue or backlog item (for example A-03, B-02). -->

## Area

- [ ] Core / engine / platform (Developer A)
- [ ] UI / UX (Developer B)
- [ ] Shared contract (`ports.dart`, document schema, `providers.dart`): needs review from **both** developers
- [ ] Docs / CI

## How I checked it

- [ ] `dart format --output=none --set-exit-if-changed .`
- [ ] `flutter analyze` and `dart analyze` in `packages/unframe_core`
- [ ] `flutter test` and `dart test` in `packages/unframe_core`
- [ ] `flutter build web` (and `flutter build apk --debug` if Android or dependencies changed)
- [ ] Tried on: <!-- Chrome / Edge / Firefox / Android emulator / device / viewport sizes -->

## Compatibility

- [ ] No unconditional `dart:io` or native-only package in shared code
- [ ] No horizontal overflow at 360x640, 768x1024, 1440x900 (UI changes)
- [ ] Not claiming iOS or Safari support unless actually tested

## Repository hygiene

- [ ] No credentials, keystores, APK/XAPK, decompiled code, extracted assets, proprietary templates or shaders, tools or emulator files
- [ ] If AI-assisted: I read and understand the change, and the commit trailer follows CONTRIBUTING.md
