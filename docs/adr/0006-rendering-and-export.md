# ADR 0006: One painter for screen and export, PNG first

Status: accepted (2026-11-26)

## Context
Export must match what the user sees, including content crossing slide seams. `dart:ui` has no JPEG encoder, and WebGPU is not available everywhere.

## Decision
A single world-space painter draws the document for both the editor canvas and export. The slide renderer records the same drawing with a translate and scale per slide and reads back RGBA. Phase 1 encodes PNG with `dart:ui`. JPEG is a later `ImageEncoder` adapter (canvas `toBlob` on web, a native codec elsewhere). GPU work uses fragment shaders with CPU fallback. WebGPU is optional.

## Consequences
Export is WYSIWYG and seam-continuous by construction. PNG files are large until the JPEG encoder lands (backlog A-10). Export size is bounded by `ExportLimits` to stay inside mobile browser memory.
