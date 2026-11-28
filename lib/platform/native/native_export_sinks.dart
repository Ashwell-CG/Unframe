import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Offset, PlatformDispatcher, Rect, Size;

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:unframe_core/unframe_core.dart';

// Native export delivery. Both sinks sit behind a tiny interface so their
// permission, partial-failure and cancellation logic runs in unit tests
// without a device; only the thin Gal*/SharePlus* classes touch plugins.

// ------------------------------------------------------------- gallery

enum GalleryErrorKind { permissionDenied, notEnoughSpace, unsupported, other }

class GalleryError implements Exception {
  const GalleryError(this.kind, [this.detail = '']);
  final GalleryErrorKind kind;
  final String detail;

  /// Human-readable cause, used inside "...failed because `reason`".
  String get reason => switch (kind) {
    GalleryErrorKind.permissionDenied => 'permission was denied',
    GalleryErrorKind.notEnoughSpace => 'the device is out of storage',
    GalleryErrorKind.unsupported => 'the image format is not supported',
    GalleryErrorKind.other =>
      detail.isEmpty ? 'an unexpected error occurred' : detail,
  };
}

abstract interface class GalleryApi {
  Future<bool> hasPermission();
  Future<bool> requestPermission();

  /// [name] includes the extension (`trip-01.png`). Throws [GalleryError].
  Future<void> putImage(Uint8List bytes, {required String name});
}

/// Android: MediaStore (no permission needed on API 29+). iOS: Photos library
/// (add-only access).
class GalGallery implements GalleryApi {
  const GalGallery({this.album});

  /// Gallery album to file the slides under, or null for the default.
  final String? album;

  @override
  Future<bool> hasPermission() => Gal.hasPermission();

  @override
  Future<bool> requestPermission() => Gal.requestPermission();

  @override
  Future<void> putImage(Uint8List bytes, {required String name}) async {
    try {
      // gal appends the extension itself (seen on device: "x.png.png").
      final dot = name.lastIndexOf('.');
      await Gal.putImageBytes(
        bytes,
        album: album,
        name: dot > 0 ? name.substring(0, dot) : name,
      );
    } on GalException catch (e) {
      throw GalleryError(switch (e.type) {
        GalExceptionType.permissionDenied => GalleryErrorKind.permissionDenied,
        GalExceptionType.notEnoughSpace => GalleryErrorKind.notEnoughSpace,
        GalExceptionType.notSupportedFormat => GalleryErrorKind.unsupported,
        GalExceptionType.unexpected => GalleryErrorKind.other,
      }, e.type.message);
    }
  }
}

/// Saves each exported slide to the system gallery, in order. Stops at the
/// first failure rather than hammering a full disk or a revoked permission.
class GalleryExportSink implements ExportSink {
  GalleryExportSink({this._gallery = const GalGallery()});

  final GalleryApi _gallery;

  @override
  Future<void> save(List<ExportedFile> files) async {
    if (!await _gallery.hasPermission() &&
        !await _gallery.requestPermission()) {
      throw const ExportPermissionDenied();
    }
    var saved = 0;
    GalleryError? failure;
    for (final f in files) {
      try {
        await _gallery.putImage(f.bytes, name: f.fileName);
        saved++;
      } on GalleryError catch (e) {
        failure = e;
        break;
      }
    }
    if (failure == null) return;
    if (saved == 0) {
      if (failure.kind == GalleryErrorKind.permissionDenied) {
        throw const ExportPermissionDenied();
      }
      throw ExportDeliveryFailed(
        failure.reason,
        storageFull: failure.kind == GalleryErrorKind.notEnoughSpace,
      );
    }
    throw ExportPartialFailure(
      saved: saved,
      total: files.length,
      reason: failure.reason,
    );
  }
}

// --------------------------------------------------------------- share

enum ShareOutcome { shared, dismissed, unknown }

abstract interface class ShareApi {
  Future<ShareOutcome> shareFiles(List<String> paths, List<String> names);
}

class SharePlusApi implements ShareApi {
  const SharePlusApi();

  @override
  Future<ShareOutcome> shareFiles(
    List<String> paths,
    List<String> names,
  ) async {
    // iPad anchors the share popover to a rectangle; the screen centre is a
    // safe default when the caller has no button to point at.
    final view = PlatformDispatcher.instance.implicitView;
    final screen = view == null
        ? Size.zero
        : view.physicalSize / view.devicePixelRatio;
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          for (var i = 0; i < paths.length; i++)
            XFile(paths[i], mimeType: 'image/png', name: names[i]),
        ],
        fileNameOverrides: names,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(screen.width / 2, screen.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
    return switch (result.status) {
      ShareResultStatus.success => ShareOutcome.shared,
      ShareResultStatus.dismissed => ShareOutcome.dismissed,
      ShareResultStatus.unavailable => ShareOutcome.unknown,
    };
  }
}

/// Opens the native share sheet with every slide. Files are written to a
/// private temp folder that is cleared before each share and right after a
/// dismissed one; a completed share keeps them until the next share so the
/// receiving app can still read them.
class ShareExportSink implements ExportSink {
  ShareExportSink({
    this._api = const SharePlusApi(),
    Future<Directory> Function()? tempRoot,
  }) : _tempRoot = tempRoot ?? _defaultTempRoot;

  final ShareApi _api;
  final Future<Directory> Function() _tempRoot;

  static Future<Directory> _defaultTempRoot() async {
    final temp = await getTemporaryDirectory();
    return Directory('${temp.path}${Platform.pathSeparator}unframe-share');
  }

  @override
  Future<void> save(List<ExportedFile> files) async {
    final dir = await _tempRoot();
    final ShareOutcome outcome;
    try {
      await _clear(dir); // leftovers from the previous share
      await dir.create(recursive: true);
      final paths = <String>[];
      for (final f in files) {
        final path = '${dir.path}${Platform.pathSeparator}${f.fileName}';
        await File(path).writeAsBytes(f.bytes, flush: true);
        paths.add(path);
      }
      outcome = await _api.shareFiles(paths, [
        for (final f in files) f.fileName,
      ]);
    } on FileSystemException catch (e) {
      await _clear(dir);
      final code = e.osError?.errorCode;
      throw ExportDeliveryFailed(
        'the slides could not be prepared for sharing (${e.message})',
        storageFull: code == 28 || code == 112,
      );
    } on Object catch (e) {
      await _clear(dir);
      throw ExportDeliveryFailed('the share sheet failed ($e)');
    }
    if (outcome == ShareOutcome.dismissed) {
      await _clear(dir);
      throw const ExportCancelled();
    }
  }

  Future<void> _clear(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // Best effort: the OS clears the temp folder eventually.
    }
  }
}
