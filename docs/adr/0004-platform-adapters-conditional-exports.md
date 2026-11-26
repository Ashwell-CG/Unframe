# ADR 0004: Platform adapters behind conditional exports

Status: accepted (2026-11-26)

## Context
Web and native need different implementations of storage, export delivery and capability detection. An unconditional `dart:io` import in shared code breaks the web build, and `package:web` breaks native.

## Decision
`lib/platform/platform.dart` re-exports `native/platform_native.dart`, or `web/platform_web.dart` when `dart.library.js_interop` is available. Shared code imports only `platform.dart`. Native-only packages (Drift) are imported only from `native/`, browser APIs (`package:web`, `dart:js_interop`) only from `web/`.

## Consequences
Both targets compile from one source tree. Every new capability needs both a native and a web implementation (or an explicit "unsupported" behaviour). A web build in CI catches violations.
