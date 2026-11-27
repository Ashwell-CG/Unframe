import 'package:unframe_core/unframe_core.dart';

import 'app_database.dart';
import 'drift_document_repository.dart';
import 'file_asset_store.dart';

DeviceCapabilities detectDeviceCapabilities() =>
    const DeviceCapabilities(maxTextureSide: 8192);

ExportSink createExportSink() => const UnsupportedExportSink();

/// Photos live as files in the app's private storage.
AssetStore createAssetStore() => FileAssetStore();

/// Native projects persist to SQLite through Drift.
DocumentRepository createDocumentRepository() =>
    DriftDocumentRepository(AppDatabase());

/// Placeholder until Phase 2 adds the gallery (MediaStore / Photos) and the
/// share sheet. Failing loudly beats pretending an export succeeded.
class UnsupportedExportSink implements ExportSink {
  const UnsupportedExportSink();

  @override
  Future<void> save(List<ExportedFile> files) => Future.error(
    UnsupportedError(
      'Saving exports on this platform arrives in Phase 2 '
      '(gallery + share sheet).',
    ),
  );
}
