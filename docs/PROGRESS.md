# Development progress

Last updated: 2026-11-27. Branch: `feature/platform-persistent-assets`. Update this file at every milestone.

## Phase 1: cross-platform foundation

| # | Task | Status |
|---|---|---|
| 1 | Inspect repository and research docs | Done |
| 2 | Verify Flutter, Dart, Android SDK, Java, browsers | Done. Flutter 3.50.1 and Android SDK installed with approval |
| 3 | Approval before installing dependencies | Done |
| 4 | Initialise Flutter project (Unframe) | Done |
| 5 | Configure Android, iOS, Web targets | Done for Android and web. iOS scaffolded but not built (needs macOS) |
| 6 | Feature-based architecture | Done (`lib/app`, `lib/features`, `lib/engine`, `lib/platform`) |
| 7 | Separate shared core from platform adapters | Done: `packages/unframe_core` (pure Dart) + `lib/platform` |
| 8 | Interfaces between document, canvas, render, export, storage, UI | Done in core `ports.dart` |
| 9 | Responsive layouts | Done (phone, tablet, desktop breakpoints) |
| 10 | Linting, formatting, tests | Done. 10 app tests, 30 core tests |
| 11 | GitHub Actions | Configured. Not yet run on GitHub |
| 12 | README, CONTRIBUTING, issue and PR templates | Done |
| 13 | Branch and commit conventions | Done (CONTRIBUTING.md, CLAUDE.md, ADR 0007) |
| 14 | ADRs | Done (0001-0008) |
| 15 | Roadmap | Done |
| 16 | Two-workstream backlog | Done |
| 17 | Reproducible setup docs | Done (docs/SETUP.md) |
| 18 | Android emulator verification | Done on API 34 x86_64 emulator (debug APK). No physical device |
| 19 | Web run and production build | Done. Chrome full flow, Edge and Firefox render checks. See COMPATIBILITY.md |
| 20 | Deployment configuration (not deployed) | Done (docs/DEPLOYMENT.md, manual web-build workflow, no publish step) |

Phase 1 pull request #1 and the `develop` to `main` pull request #2 are merged (reported).

## Phase 2: editor core

| Task | Status |
|---|---|
| A-01 Persistent photo assets | Done, in review (PR into `develop`). IndexedDB on web, app-local files on native, SHA-256 content ids. A photo that is missing opens as a placeholder with a notice. Also fixes web photo import, which never worked in Phase 1 (`ImageDescriptor.width` is unsupported on web) |
| A-02 Layer transform math, handles, seam snapping | Upcoming |
| A-03 Slide operations | Upcoming |
| A-05 Native export sink (MediaStore, Photos, share) | Upcoming |
| A-06 Autosave journal | Upcoming |
| A-10 JPEG encoder | Upcoming |
| B-02 to B-09 Editor layouts, interactions, projects and export UI | Upcoming |

Checks on the A-01 branch (re-run 2026-11-27): `flutter analyze` clean, 29 app tests and 30 core tests pass. GitHub CI (reported by the verification session, not checked here): on `adda131` the push run (45959396013) and the pull_request run (45959400706) passed all three jobs (format/analyze/test, web build, Android debug APK). The earlier run on `afcd92e` (45958572062) was cancelled by the workflow's cancel-in-progress when `adda131` was pushed; that was not a failure. A-01 is PR #3.

## Completed milestones

| Date | Commit | Summary |
|---|---|---|
| 2026-11-26 | `bdb3af7` | Pure-Dart core and Flutter scaffold |
| 2026-11-26 | `deab8ad` | CLAUDE.md, ADRs, roadmap, backlogs, setup, CI, PR and issue templates |
| 2026-11-26 | `09539fc` | CONTRIBUTING collaboration workflow |
| 2026-11-26 | `0e50845` | Platform adapters and rendering engine |
| 2026-11-26 | `ca8cf38` | Responsive app shell and editor vertical slice |
| 2026-11-27 | `afcd92e` | Persistent photo assets (A-01) and web import fix |

## Ongoing

- Pull request for A-01 into `develop` (review by the second developer, not auto-merged).

## Upcoming

Rest of Phase 2 (editor core): see [ROADMAP.md](ROADMAP.md) and the backlogs in [backlog/](backlog/). Next: A-05 and A-10 export (native sink, JPEG), B-02/B-03 editor layouts and interactions.

## Not verified

iOS builds and Safari behaviour, physical Android devices, mobile-web export and import, release APK. Also, for A-01: Android exported PNG (the native export sink is still a stub), Edge and Firefox for the photo flow, web drag-and-drop with a real OS drag (only a synthetic drop was tried), and the browser-only IndexedDB unit tests (the Chrome test harness timed out). Details and blockers: [COMPATIBILITY.md](COMPATIBILITY.md).

## Known limits carried forward

- Deleting a project does not delete its photos.
- Exports use the 2048 px decoded copy, not the original photo.
- IndexedDB can be evicted until `navigator.storage.persist()` is requested (A-11).
- Web project metadata is still in `localStorage`.
