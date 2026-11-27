import 'dart:typed_data';

import 'package:unframe_core/unframe_core.dart';

import 'asset_ids.dart';

/// Volatile repository: tests, previews and a safe fallback.
class MemoryDocumentRepository implements DocumentRepository {
  final Map<String, UnframeDocument> _docs = {};

  @override
  Future<List<ProjectSummary>> list() async => [
    for (final d in _docs.values)
      ProjectSummary(
        id: d.id,
        title: d.title,
        modifiedAt: d.modifiedAt,
        slideCount: d.canvas.slideCount,
      ),
  ]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));

  @override
  Future<UnframeDocument?> load(String id) async => _docs[id];

  @override
  Future<void> save(UnframeDocument doc) async => _docs[doc.id] = doc;

  @override
  Future<void> delete(String id) async => _docs.remove(id);
}

/// Content-addressed in-memory asset store. Volatile: used by tests and as a
/// fallback; the real stores are FileAssetStore (native) and
/// IndexedDbAssetStore (web).
class MemoryAssetStore implements AssetStore {
  final Map<String, Uint8List> _bytes = {};

  @override
  Future<String> put(Uint8List bytes, {String? mimeType}) async {
    final id = contentAssetId(bytes);
    _bytes[id] = bytes;
    return id;
  }

  @override
  Future<Uint8List?> get(String id) async => _bytes[id];

  @override
  Future<void> remove(String id) async => _bytes.remove(id);
}
