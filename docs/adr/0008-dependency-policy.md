# ADR 0008: Dependency policy

Status: accepted (2026-11-26)

## Decision
A package is added only after it resolves with the rest of the workspace and supports Android, iOS and web (pub.dev platform tags plus an actual `flutter build web`). Native-only packages live in `lib/platform/native/`, browser-only ones in `lib/platform/web/`. Exceptions and pins are recorded here.

## Pins and findings (2026-11-26)
- `desktop_drop` is constrained to `>=0.6.0 <0.9.0` (resolves to 0.8.4): 0.9+ needs `cross_file ^0.4`, but every `file_selector` release needs `^0.3`. Revisit when `file_selector` updates.
- `flutter_riverpod` lacks a web platform tag on pub.dev but is pure Dart/Flutter. It is verified by the web build, not by the tag.
- `material_ui` is used because the Flutter 3.50 template ships it in place of the framework Material library.
- `path_provider` is not used in shared code (no web support).

## Consequences
Dependency changes are small, reviewed and reversible.
