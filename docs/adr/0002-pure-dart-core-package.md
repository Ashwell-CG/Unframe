# ADR 0002: Pure-Dart core in a pub workspace

Status: accepted (2026-11-26)

## Context
Two developers need to work independently, and the future Rust core must be usable from native targets and WebAssembly. Importing Flutter, `dart:ui` or `dart:io` into shared logic would break web builds or tie logic to the UI.

## Decision
Put the document model, coordinate system, transform math, history, export planning and the ports in `packages/unframe_core`, a Dart workspace package with no Flutter or platform imports. The app depends on it. Adapters implement its ports.

## Consequences
Core tests run on the plain Dart VM, fast and without a device. The compiler enforces the boundary. Changing a port affects both developers, so port changes are reviewed by both.
