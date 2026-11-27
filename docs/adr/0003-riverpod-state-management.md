# ADR 0003: Riverpod for state management

Status: accepted (2026-11-26)

## Context
The editor needs observable state, dependency injection of adapters, and easy test overrides, on every platform including web.

## Decision
Use `flutter_riverpod` (3.x). Ports are exposed as providers in the composition root (`lib/app/providers.dart`). The editor state is a `Notifier` that wraps the core `EditorSession`. Tests override providers with in-memory fakes.

## Consequences
Platform adapters are swapped without touching UI code. State is immutable and testable. Developers must keep business logic in the core or controllers, not in widgets.
