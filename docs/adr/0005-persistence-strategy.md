# ADR 0005: Persistence strategy

Status: accepted for Phase 1, revisit in Phase 7 (2026-11-26)

## Context
Native needs durable project storage. Browsers add storage quotas and possible eviction, and Drift's web mode needs `sqlite3.wasm` and a worker script as extra binary assets.

## Decision
- Native: Drift on SQLite. A `Projects` table holds the index fields and the document JSON. Media bytes stay out of the table.
- Web, Phase 1: document JSON in `localStorage` (small quota). Quota errors become `StorageFailure(quotaExceeded: true)` so the UI can tell the user to export. Imported media is memory-only in Phase 1.
- Web, Phase 7: move to Drift on `sqlite3.wasm` (IndexedDB/OPFS), store media in OPFS, request `navigator.storage.persist()`.

## Consequences
Phase 1 web projects are small and media does not survive a reload. This is a known, documented limit, tracked as backlog A-01 and A-11. The `DocumentRepository` and `AssetStore` ports hide the difference from the UI.
