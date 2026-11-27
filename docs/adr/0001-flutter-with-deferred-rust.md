# ADR 0001: Flutter and Dart for the app, Rust deferred

Status: accepted (2026-11-26)

## Context
Unframe must ship on Android, iOS, desktop web and mobile web from one codebase, with exact pixel parity between preview and export. Research (`analysis/06-recommendations`) compared Flutter, React Native, Kotlin, Swift, Skia and Rust.

## Decision
Use Flutter and Dart for all UI and the first rendering pipeline (`CustomPainter`, Impeller on native where supported, CanvasKit or Skwasm on web). Reserve Rust, wgpu and WebAssembly for a later performance phase behind the existing ports.

## Consequences
One codebase and identical rendering across targets. Heavy per-pixel work is limited by Dart/Flutter until Phase 8. Ports (`SlideRenderer`, `ImageEncoder`) keep the later Rust swap local. WebGPU is never required.
