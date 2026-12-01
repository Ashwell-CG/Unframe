import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unframe_core/unframe_core.dart';

import '../engine/flutter_slide_renderer.dart';
import '../platform/file_selector_image_importer.dart';
import '../platform/platform.dart';

// Composition root: the only place that binds core ports to adapters. Tests
// and future platforms swap implementations with ProviderScope overrides.

final deviceCapabilitiesProvider = Provider<DeviceCapabilities>(
  (_) => detectDeviceCapabilities(),
);

/// Default delivery: gallery on native, download on web.
final exportSinkProvider = Provider<ExportSink>((_) => createExportSink());

/// Native share sheet; null where sharing is not offered (web).
final shareSinkProvider = Provider<ExportSink?>((_) => createShareSink());

final imageImporterProvider = Provider<ImageImporter>(
  (_) => const FileSelectorImageImporter(),
);

final documentRepositoryProvider = Provider<DocumentRepository>(
  (_) => createDocumentRepository(),
);

final assetStoreProvider = Provider<AssetStore>((_) => createAssetStore());

/// Decoded (size-capped) photos for painting, keyed by asset id.
class AssetImages extends Notifier<Map<String, ui.Image>> {
  @override
  Map<String, ui.Image> build() => {};

  void put(String id, ui.Image image) => state = {...state, id: image};
}

final assetImagesProvider =
    NotifierProvider<AssetImages, Map<String, ui.Image>>(AssetImages.new);

final exportEngineProvider = Provider<ExportEngine>(
  (ref) => ExportEngine(
    renderer: FlutterSlideRenderer(images: () => ref.read(assetImagesProvider)),
    encoder: const FlutterImageEncoder(),
    sink: ref.watch(exportSinkProvider),
  ),
);

final projectsProvider = FutureProvider.autoDispose<List<ProjectSummary>>(
  (ref) => ref.watch(documentRepositoryProvider).list(),
);
