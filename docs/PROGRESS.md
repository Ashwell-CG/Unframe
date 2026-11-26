# Development progress

Last updated: 2026-11-26. Branch: `feature/phase-1-foundation`. Update this file at every milestone.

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

## Completed milestones

| Date | Commit | Summary |
|---|---|---|
| 2026-11-26 | `bdb3af7` | Pure-Dart core and Flutter scaffold |
| 2026-11-26 | `deab8ad` | CLAUDE.md, ADRs, roadmap, backlogs, setup, CI, PR and issue templates |
| 2026-11-26 | `09539fc` | CONTRIBUTING collaboration workflow |
| 2026-11-26 | `0e50845` | Platform adapters and rendering engine |
| 2026-11-26 | `ca8cf38` | Responsive app shell and editor vertical slice |

## Ongoing

- Pull request `feature/phase-1-foundation` into `develop` (review by the second developer, not auto-merged).
- First CI run on GitHub.

## Upcoming

Phase 2 (editor core): see [ROADMAP.md](ROADMAP.md) and the backlogs in [backlog/](backlog/). First tasks: A-01 persistent assets, A-05 and A-10 export (native sink, JPEG), B-02/B-03 editor layouts and interactions.

## Not verified

iOS builds and Safari behaviour, physical Android devices, mobile-web export and import, release APK. Details and blockers: [COMPATIBILITY.md](COMPATIBILITY.md).
