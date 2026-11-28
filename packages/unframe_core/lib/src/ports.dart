import 'dart:typed_data';

import 'document.dart';
import 'export.dart';

// Ports: interfaces the shared core depends on. Platform adapters implement
// them (Flutter canvas renderer, browser downloads, Drift/IndexedDB storage,
// later Rust/wgpu). Keep these free of dart:io and dart:ui.

/// Straight (non-premultiplied) RGBA8 pixels, row-major.
class RasterImage {
  const RasterImage({
    required this.width,
    required this.height,
    required this.rgba,
  }) : assert(width > 0 && height > 0, 'empty image');
  final int width;
  final int height;
  final Uint8List rgba;
}

/// A photo chosen by the user, before it becomes an asset.
class ImportedImage {
  const ImportedImage({required this.name, required this.bytes, this.mimeType});
  final String name;
  final Uint8List bytes;
  final String? mimeType;
}

class ExportedFile {
  const ExportedFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });
  final String fileName;
  final String mimeType;
  final Uint8List bytes;
}

class ProjectSummary {
  const ProjectSummary({
    required this.id,
    required this.title,
    required this.modifiedAt,
    required this.slideCount,
  });
  final String id;
  final String title;
  final DateTime modifiedAt;
  final int slideCount;
}

/// What the current device/browser can do. Used for graceful fallbacks.
class DeviceCapabilities {
  const DeviceCapabilities({
    this.isWeb = false,
    this.hasWebGpu = false,
    this.hasOpfs = false,
    this.maxTextureSide = 4096,
  });
  final bool isWeb;
  final bool hasWebGpu;
  final bool hasOpfs;
  final int maxTextureSide;
}

/// Imports photos (file picker, drag-and-drop, camera roll).
abstract interface class ImageImporter {
  Future<List<ImportedImage>> pickImages({bool multiple = true});
}

/// Persists project documents. Native: Drift/SQLite. Web: IndexedDB/OPFS.
/// Implementations must survive storage-quota errors by throwing a
/// [StorageFailure] so the UI can offer export instead of losing work.
abstract interface class DocumentRepository {
  Future<List<ProjectSummary>> list();
  Future<UnframeDocument?> load(String id);
  Future<void> save(UnframeDocument doc);
  Future<void> delete(String id);
}

class StorageFailure implements Exception {
  const StorageFailure(this.message, {this.quotaExceeded = false});
  final String message;
  final bool quotaExceeded;
  @override
  String toString() => 'StorageFailure($message)';
}

/// Content-addressed binary store for imported media.
abstract interface class AssetStore {
  /// Stores [bytes] and returns a stable id (content hash).
  Future<String> put(Uint8List bytes, {String? mimeType});
  Future<Uint8List?> get(String id);
  Future<void> remove(String id);
}

/// Rendering abstraction: draws one slide of a document to pixels.
/// The Flutter implementation reuses the on-screen painter so export is WYSIWYG.
abstract interface class SlideRenderer {
  Future<RasterImage> render(UnframeDocument doc, SlidePlan slide);
}

/// Encodes pixels to a file format. Web may use canvas.toBlob, native may use
/// platform codecs, later a Rust encoder behind the same interface.
abstract interface class ImageEncoder {
  Future<Uint8List> encode(
    RasterImage image,
    ExportFormat format, {
    int quality = 92,
  });
}

/// Delivers exported files: browser download, gallery/MediaStore, share sheet.
///
/// Sinks throw an [ExportDeliveryException] when delivery does not fully
/// succeed, so the UI can say what happened instead of a generic failure.
abstract interface class ExportSink {
  Future<void> save(List<ExportedFile> files);
}

/// Why delivering exported files did not (fully) succeed.
sealed class ExportDeliveryException implements Exception {
  const ExportDeliveryException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The user dismissed the share sheet; nothing was delivered.
final class ExportCancelled extends ExportDeliveryException {
  const ExportCancelled() : super('Export cancelled');
}

/// The OS refused access to the photo library or gallery.
final class ExportPermissionDenied extends ExportDeliveryException {
  const ExportPermissionDenied() : super('Photo library permission denied');
}

/// Some files were delivered and the rest failed ([message] says why).
final class ExportPartialFailure extends ExportDeliveryException {
  const ExportPartialFailure({
    required this.saved,
    required this.total,
    required String reason,
  }) : super(reason);
  final int saved;
  final int total;
}

/// Nothing was delivered. [storageFull] separates "out of space" from other
/// errors because the user can fix it.
final class ExportDeliveryFailed extends ExportDeliveryException {
  const ExportDeliveryFailed(super.message, {this.storageFull = false});
  final bool storageFull;
}
