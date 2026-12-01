import 'dart:io' show Platform;

import 'package:unframe_core/unframe_core.dart';

import 'app_database.dart';
import 'drift_document_repository.dart';
import 'file_asset_store.dart';
import 'native_export_sinks.dart';

DeviceCapabilities detectDeviceCapabilities() =>
    const DeviceCapabilities(maxTextureSide: 8192);

/// Saves slides to the gallery: MediaStore on Android (under Pictures/Unframe),
/// the Photos library on iOS (add-only access, no album).
ExportSink createExportSink() => GalleryExportSink(
  gallery: GalGallery(album: Platform.isAndroid ? 'Unframe' : null),
);

/// Native share sheet.
ExportSink? createShareSink() => ShareExportSink();

/// Photos live as files in the app's private storage.
AssetStore createAssetStore() => FileAssetStore();

/// Native projects persist to SQLite through Drift.
DocumentRepository createDocumentRepository() =>
    DriftDocumentRepository(AppDatabase());
