# ADR 0009: Persistent photo assets

Status: accepted (Phase 2, milestone A-01). Supersedes the "media is memory-only" part of ADR 0005; the project-metadata decisions in ADR 0005 stand.

## Context
Phase 1 kept imported photos in memory, so a reopened project showed placeholders. Imported bytes must survive a restart or reload, on every target, behind the existing `AssetStore` port, without touching project metadata storage.

## Decision
- **Id**: content-addressed, `sha256-<64 hex>` (`lib/platform/asset_ids.dart`). Identical bytes give the same id on every platform and across projects, so duplicates are stored once. The Phase 1 id (32-bit hash + length) could collide; with persistence a collision would be permanent, so it was replaced. Old ids stay readable in documents: they simply resolve to "missing".
- **Native** (`FileAssetStore`): one file per id, `<app support dir>/assets/<id>.bin`. Written to a temp file and renamed so a crash cannot leave a half-written photo. Disk-full maps to `StorageFailure(quotaExceeded: true)`. Uses `path_provider`, imported only from `lib/platform/native/`.
- **Web** (`IndexedDbAssetStore`): database `unframe-assets` v1, object store `assets`, key = id, value = `Uint8Array`. `put` resolves only after the transaction commits. `QuotaExceededError` maps to `StorageFailure(quotaExceeded: true)`.
- **Ids are untrusted input** (they come from stored project JSON). Stores validate them (`^[A-Za-z0-9_-]{1,128}$`) before using them as a file name or key.
- **Reopen**: `EditorController.open()` loads every referenced photo from the store in the background and records ids it cannot provide in `EditorState.missingAssets`. Absent, unreadable or undecodable photos render as placeholders with a notice; the project always opens. Export waits for loading and reports how many photos were exported as placeholders.
- **Import order**: bytes are stored before the layer is added, so a saved project never references bytes that were not stored. If storage is full the photo is refused with a message.
- **Decoding**: `ImageDescriptor.width` is not implemented on web, so web decodes through the codec and downscales on a canvas; native decodes straight to the capped size. Both cap the longest side at 2048 px.
- **Ports unchanged**: `AssetStore` in `unframe_core` is untouched. `createAssetStore()` is a new factory in the platform adapters.

## Consequences
- Photos survive restart and reload (verified on Android and Chrome, see `COMPATIBILITY.md`).
- Exports use the decoded proxy (at most 2048 px on the long side), not the original bytes. Full-resolution export needs the original through the same store (later milestone).
- Deleting a project does not delete its photos. Photos can be shared between projects, so cleanup needs reference counting or a sweep (follow-up).
- Browsers may evict IndexedDB under storage pressure until `navigator.storage.persist()` is requested (backlog A-11). Web project metadata still lives in `localStorage`; moving it is a later milestone.
- Web decode has a larger peak memory than native for very large originals (full decode, then downscale).
- New direct dependencies: `crypto` (pure Dart, all targets) and `path_provider` (native only; the web build never imports it).
