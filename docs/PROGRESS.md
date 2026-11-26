# Development progress

Last updated: 2026-11-26. Branch: `feature/phase-1-foundation`. Update this file at every milestone.

## Phase 1: cross-platform foundation

| # | Task | Status |
|---|---|---|
| 1 | Inspect repository and research docs | Done |
| 2 | Verify Flutter, Dart, Android SDK, Java, browsers | Done. Flutter 3.50.1 and Android SDK installed with approval. Visual Studio not needed |
| 3 | Approval before installing dependencies | Done |
| 4 | Initialise Flutter project (Unframe) | Done (commit `bdb3af7`) |
| 5 | Configure Android, iOS, Web targets | Scaffolded. iOS not buildable on this Windows machine |
| 6 | Feature-based architecture | In progress (`lib/features`, `lib/app`) |
| 7 | Separate shared core from platform adapters | Done: `packages/unframe_core` (pure Dart) + `lib/platform` |
| 8 | Interfaces between document, canvas, render, export, storage, UI | Done in core `ports.dart` |
| 9 | Responsive layouts | In progress |
| 10 | Linting, formatting, tests | Core done (30 tests). App in progress |
| 11 | GitHub Actions | In progress |
| 12 | README, CONTRIBUTING, issue and PR templates | In progress |
| 13 | Branch and commit conventions | Done (CONTRIBUTING.md, CLAUDE.md) |
| 14 | ADRs | In progress |
| 15 | Roadmap | In progress |
| 16 | Two-workstream backlog | In progress |
| 17 | Reproducible setup docs | In progress |
| 18 | Android emulator verification | Upcoming |
| 19 | Web run and production build | Upcoming |
| 20 | Deployment configuration (not deployed) | Upcoming |

## Completed milestones

| Date | Commit | Summary |
|---|---|---|
| 2026-11-26 | `bdb3af7` | Pure-Dart core (document model, canvas math, history, export planning) and Flutter scaffold. Core: analyze clean, 30 tests pass |

## Ongoing

- Responsive application shell and editor vertical slice (Developer B area, started in the original session).
- CI, documentation, ADRs and backlogs.

## Upcoming

See [ROADMAP.md](ROADMAP.md) and the per-developer backlogs in [backlog/](backlog/).

## Not verified yet

iOS builds and Safari behaviour. Nothing in this repository claims they work.
