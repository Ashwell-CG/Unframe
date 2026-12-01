import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:unframe_core/unframe_core.dart';
import 'package:web/web.dart' as web;

import 'indexed_db_asset_store.dart';

DeviceCapabilities detectDeviceCapabilities() {
  final nav = web.window.navigator as JSObject;
  final storage = web.window.navigator.storage as JSObject;
  return DeviceCapabilities(
    isWeb: true,
    hasWebGpu: nav.hasProperty('gpu'.toJS).toDart,
    hasOpfs: storage.hasProperty('getDirectory'.toJS).toDart,
    // Conservative for mobile browsers; see ExportLimits.mobileWeb.
    maxTextureSide: 4096,
  );
}

ExportSink createExportSink() => const DownloadExportSink();

/// No share sink on web: downloads are the delivery path there.
ExportSink? createShareSink() => null;

/// Photos live in IndexedDB (project JSON stays in localStorage for now).
AssetStore createAssetStore() => IndexedDbAssetStore();

DocumentRepository createDocumentRepository() =>
    LocalStorageDocumentRepository();

/// Browser download of each exported file. Multiple files trigger the
/// browser's "allow multiple downloads" prompt; a zip option is on the roadmap.
class DownloadExportSink implements ExportSink {
  const DownloadExportSink();

  @override
  Future<void> save(List<ExportedFile> files) async {
    for (final f in files) {
      final blob = web.Blob(
        [f.bytes.toJS].toJS,
        web.BlobPropertyBag(type: f.mimeType),
      );
      final url = web.URL.createObjectURL(blob);
      final a = web.document.createElement('a') as web.HTMLAnchorElement
        ..href = url
        ..download = f.fileName;
      web.document.body!.append(a);
      a.click();
      a.remove();
      // Revoke late: revoking immediately can cancel the download in some browsers.
      Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  }
}

/// Phase 1 browser persistence: document JSON in localStorage (~5 MB quota).
/// Quota errors surface as [StorageFailure] so the UI can say so instead of
/// silently losing work. Phase 2 replaces this with Drift on sqlite3.wasm
/// (IndexedDB/OPFS) and adds navigator.storage.persist() against eviction.
class LocalStorageDocumentRepository implements DocumentRepository {
  static const _prefix = 'unframe.doc.';

  web.Storage get _s => web.window.localStorage;

  UnframeDocument? _parse(String? raw) {
    if (raw == null) return null;
    try {
      return UnframeDocument.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } on FormatException {
      return null; // corrupt or newer schema: skip rather than crash
    }
  }

  @override
  Future<List<ProjectSummary>> list() async {
    final out = <ProjectSummary>[];
    for (var i = 0; i < _s.length; i++) {
      final key = _s.key(i);
      if (key == null || !key.startsWith(_prefix)) continue;
      final d = _parse(_s.getItem(key));
      if (d == null) continue;
      out.add(
        ProjectSummary(
          id: d.id,
          title: d.title,
          modifiedAt: d.modifiedAt,
          slideCount: d.canvas.slideCount,
        ),
      );
    }
    return out..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
  }

  @override
  Future<UnframeDocument?> load(String id) async =>
      _parse(_s.getItem('$_prefix$id'));

  @override
  Future<void> save(UnframeDocument doc) async {
    try {
      _s.setItem('$_prefix${doc.id}', jsonEncode(doc.toJson()));
    } on Object {
      throw const StorageFailure(
        'Browser storage is full or unavailable. Export your slides to keep your work.',
        quotaExceeded: true,
      );
    }
  }

  @override
  Future<void> delete(String id) async => _s.removeItem('$_prefix$id');
}
