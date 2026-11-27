import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:unframe_core/unframe_core.dart';

import '../asset_ids.dart';

/// Photo bytes as files in the app's private storage (Android and iOS).
/// One file per content hash, so duplicates cost nothing. Writes go to a temp
/// file first and are renamed, so a crash never leaves a half-written photo.
class FileAssetStore implements AssetStore {
  /// [rootProvider] exists so tests can point the store at a temp directory.
  FileAssetStore({Future<Directory> Function()? rootProvider})
    : _rootProvider = rootProvider ?? _defaultRoot;

  final Future<Directory> Function() _rootProvider;
  Directory? _dir;

  static Future<Directory> _defaultRoot() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}assets');
  }

  Future<Directory> _ensureDir() async {
    final dir = _dir ??= await _rootProvider();
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  File _fileFor(Directory dir, String id) =>
      File('${dir.path}${Platform.pathSeparator}$id.bin');

  @override
  Future<String> put(Uint8List bytes, {String? mimeType}) async {
    final id = contentAssetId(bytes);
    try {
      final file = _fileFor(await _ensureDir(), id);
      if (await file.exists()) {
        if (await file.length() == bytes.length) return id; // already stored
        await file.delete(); // wrong size: a damaged copy, rewrite it
      }
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
      return id;
    } on FileSystemException catch (e) {
      final code = e.osError?.errorCode;
      throw StorageFailure(
        'Could not save the photo: ${e.message}',
        // 28 = ENOSPC (POSIX), 112 = ERROR_DISK_FULL (Windows).
        quotaExceeded: code == 28 || code == 112,
      );
    }
  }

  @override
  Future<Uint8List?> get(String id) async {
    if (!isValidAssetId(id)) return null;
    try {
      final file = _fileFor(await _ensureDir(), id);
      return await file.exists() ? await file.readAsBytes() : null;
    } on FileSystemException {
      return null; // unreadable counts as missing; the editor shows a placeholder
    }
  }

  @override
  Future<void> remove(String id) async {
    if (!isValidAssetId(id)) return;
    try {
      final file = _fileFor(await _ensureDir(), id);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Nothing to clean up.
    }
  }
}
