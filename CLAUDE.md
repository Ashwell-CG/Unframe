# Unframe: instructions for Claude Code sessions

Unframe is an independently engineered cross-platform photo editor (continuous canvas, seamless carousels, high-resolution export). Flutter + Dart for Android, iOS and web, Riverpod state, `CustomPainter` rendering. Two developers collaborate through GitHub. Read `CONTRIBUTING.md`, `docs/PROGRESS.md` and `docs/ARCHITECTURE.md` before changing code.

## Git workflow (approved by the repository owner, applies to every phase)

- `main` is stable. **Never push to `main`.** `develop` is the shared integration branch. Work happens on feature branches cut from `develop`. The current phase uses `feature/phase-1-foundation`.
- After every meaningful, **verified** milestone: commit and push to the current feature branch without asking again.
- **Never** force-push, rewrite published history, merge pull requests, delete branches, or change remote repository settings without explicit approval.
- Before integrating, `git fetch origin` and check for remote changes. Never overwrite another developer's work. Rebase or merge `develop` into the feature branch, resolve conflicts by hand.
- Open a pull request **into `develop`** after each phase. Do not merge it. Leave review and merging to the humans.
- Commit messages follow Conventional Commits (`feat(core): ...`). End each commit Claude materially contributed to with exactly one trailer, `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (blank line before it). Skip it on commits Claude did not touch. Do not rewrite earlier commits to add or remove it. Never add other AI trailers or "generated with" lines to commits.
- Keep author attribution as configured in git. Do not change `user.name` / `user.email`.

## Verify before every commit and push

1. `dart format --output=none --set-exit-if-changed .` (run `dart format .` to fix)
2. `flutter analyze` and, in `packages/unframe_core`, `dart analyze`
3. `flutter test` and `dart test` in `packages/unframe_core`
4. For changes touching `lib/`: `flutter build web` (and `flutter build apk --debug` when Android code or dependencies changed) so Android and web compatibility is not broken.
5. Review `git diff --cached --stat` and the names of staged files. Never commit credentials, keystores, `local.properties`, SCRL APK/XAPK files, decompiled code, extracted assets, proprietary templates or shaders, reverse-engineering tools (`tools/`), `analysis/` raw evidence, or emulator images.

If a check cannot run or fails, do not commit as "verified". Say so.

## Architecture rules

- `packages/unframe_core` is **pure Dart**: no Flutter, `dart:ui`, `dart:io`, `dart:html` or native packages. Platform needs go through the ports in `lib/src/ports.dart`.
- Platform adapters live in `lib/platform/` behind the conditional export in `lib/platform/platform.dart` (`native/` and `web/`). Shared code never imports `native/` or `web/` directly and never imports `dart:io` unconditionally.
- Do not add a dependency until it is confirmed to support Android, iOS and web (`flutter pub get` + a web build). Record exceptions in an ADR.
- Keep Developer A (core, engine, platform, export, storage) and Developer B (UI/UX: `lib/features/**`, `lib/app/**`) areas separate. Changes to shared interfaces (`ports.dart`, `lib/app/providers.dart`) need both developers' review.
- Do not start Rust, wgpu or WebGPU work before its roadmap phase. WebGPU must never be required.
- Original work only. Never copy code, assets, templates, shaders or copy text from the reference app.

## Local environment (Windows dev machine)

Flutter 3.50.1 at `C:\dev\flutter`. Android SDK reached through the junction `C:\dev\android-sdk` (the real folder path has spaces, which Flutter rejects). Details in `docs/SETUP.md`.

`.claude/autopush.off` pauses the Stop hook `.claude/hooks/autopush.sh`, which would otherwise commit and push everything on every turn with no verification. Keep it paused: commits go through the workflow above.

## Housekeeping

- Keep `docs/PROGRESS.md` current (done / in progress / next) at every milestone.
- After each milestone report briefly: work completed, test results, branch, commit hash, push status, next task.
- Minimise token use: read only what is needed, avoid repeating long outputs.
