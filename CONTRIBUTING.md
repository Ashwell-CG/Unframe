# Contributing to Unframe

Thanks for helping build Unframe. Two developers collaborate through GitHub, so this page defines how we keep work independent and integration safe. Setup is in [docs/SETUP.md](docs/SETUP.md), the design in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), current status in [docs/PROGRESS.md](docs/PROGRESS.md), and plans in [docs/ROADMAP.md](docs/ROADMAP.md) and [docs/backlog/](docs/backlog/).

## Branches

| Branch | Purpose | Rules |
|---|---|---|
| `main` | Stable production line | Never push directly. Updated from `develop` by an approved pull request |
| `develop` | Shared integration branch | Receives feature branches by pull request after review |
| `feature/<area>-<topic>` | Your work | Cut from `develop`. Areas: `core`, `engine`, `platform`, `ui`, `projects`, `templates`, `ci`, `docs`. Phase work uses `feature/phase-N-<name>` |
| `fix/<topic>`, `chore/<topic>` | Bug fixes, maintenance | Cut from `develop` |

- Each developer works on their own feature branches. Run `git fetch origin` before starting and before opening a pull request, then bring `develop` into your branch.
- Never force-push a shared branch. Never rewrite published history. Never overwrite someone else's commits.
- Delete branches only after their pull request is merged and the owner agrees.

## Pull requests

1. Open a pull request **into `develop`** when a phase or a substantial feature is complete (not into `main`).
2. Fill in the template. Describe what changed and how you checked it.
3. The **other developer reviews**. Changes to shared contracts (`packages/unframe_core/lib/src/ports.dart`, the document JSON schema, `lib/app/providers.dart`) need review from both developers.
4. CI must pass. A human merges. Automation and AI tools do not merge pull requests.
5. Keep pull requests focused and small enough to review.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`.

- Types: `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`.
- Scopes: `core`, `engine`, `platform`, `editor`, `projects`, `templates`, `export`, `ci`, `docs`.
- Imperative summary under 72 characters. The body says what and why, and how it was verified.
- Commit after each meaningful, tested milestone, not in one large batch.
- When Claude (or another AI tool) materially wrote or changed the work, end the commit with one trailer after a blank line: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Do not add it to commits the tool did not touch, and do not rewrite earlier commits to add or remove it. Git author stays the human who owns the change.

## Who works where (to avoid merge conflicts)

| Area | Paths | Primary owner |
|---|---|---|
| Core, engine, platform adapters, storage, export | `packages/unframe_core/**`, `lib/engine/**`, `lib/platform/**` | Developer A |
| UI/UX, responsive layouts, toolbars, projects and template screens | `lib/app/**`, `lib/features/**` | Developer B |
| Shared contracts | `ports.dart`, `document.dart` schema, `lib/app/providers.dart` | Both review |

Developer B builds against fakes (`lib/platform/memory_stores.dart`), so UI work does not wait for the core. Developer A keeps interfaces stable and announces breaking changes. See the backlogs for task lists.

## Checks before every commit and push

Run the same commands as CI:

```text
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
cd packages/unframe_core && dart analyze && dart test
flutter build web                      # when lib/ or dependencies changed
flutter build apk --debug              # when Android code or dependencies changed
```

Then review `git diff --cached --stat` for unintended files.

## Compatibility rules

- No unconditional `dart:io` in shared code. Platform differences go through the ports in `unframe_core` and the adapters in `lib/platform` (conditional exports).
- `packages/unframe_core` stays pure Dart (no Flutter, `dart:ui`, `dart:io`).
- Add a dependency only after confirming Android, iOS and web support and a successful web build (see [ADR 0008](docs/adr/0008-dependency-policy.md)).
- WebGPU must never be required. Provide a fallback.
- Do not claim iOS or Safari support unless it was tested on real iOS/Safari.

## Repository hygiene

Do not commit the reference app's APK/XAPK, decompiled code, extracted assets, proprietary templates or shaders, reverse-engineering tools, emulator images, credentials, keystores or temporary files. Unframe contains original code and independently designed assets only. Never ask an AI tool to reproduce another product's code, assets or templates.

## AI-assisted work

You own every change you submit. Read and understand AI-written code, run the checks yourself, and never paste secrets into an AI tool. Claude Code sessions follow [CLAUDE.md](CLAUDE.md), which holds the same workflow, including the approval to commit and push verified milestones to feature branches (never to `main`, never force-push, never merge pull requests).
