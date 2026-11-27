import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:unframe_core/unframe_core.dart';
import 'package:web/web.dart' as web;

import '../asset_ids.dart';

/// Photo bytes in the browser's IndexedDB, keyed by content hash. IndexedDB
/// stores binary data natively and has a far larger quota than localStorage.
/// Quota errors surface as [StorageFailure] so the editor can tell the user
/// instead of keeping a photo that would vanish on reload.
class IndexedDbAssetStore implements AssetStore {
  IndexedDbAssetStore({this.databaseName = 'unframe-assets'});

  final String databaseName;
  static const _store = 'assets';
  Future<web.IDBDatabase>? _db;

  Future<web.IDBDatabase> _open() => _db ??= _openDatabase();

  Future<web.IDBDatabase> _openDatabase() {
    final done = Completer<web.IDBDatabase>();
    void fail(StorageFailure f) {
      _db = null; // allow a later retry
      if (!done.isCompleted) done.completeError(f);
    }

    try {
      final req = web.window.indexedDB.open(databaseName, 1);
      req.onupgradeneeded = ((web.Event _) {
        (req.result! as web.IDBDatabase).createObjectStore(_store);
      }).toJS;
      req.onsuccess = ((web.Event _) {
        if (!done.isCompleted) done.complete(req.result! as web.IDBDatabase);
      }).toJS;
      req.onerror = ((web.Event _) => fail(_failure(req.error, 'open'))).toJS;
    } on Object catch (e) {
      fail(StorageFailure('Browser storage is unavailable: $e'));
    }
    return done.future;
  }

  static StorageFailure _failure(web.DOMException? e, String action) =>
      StorageFailure(
        'Browser storage failed to $action${e == null ? '' : ': ${e.name}'}',
        quotaExceeded: e?.name == 'QuotaExceededError',
      );

  Future<JSAny?> _request(web.IDBRequest req, String action) {
    final done = Completer<JSAny?>();
    req.onsuccess = ((web.Event _) => done.complete(req.result)).toJS;
    req.onerror = ((web.Event _) {
      if (!done.isCompleted) done.completeError(_failure(req.error, action));
    }).toJS;
    return done.future;
  }

  /// Completes when the transaction has committed, so a successful [put] means
  /// the bytes are durable, not just queued.
  Future<void> _committed(web.IDBTransaction tx, String action) {
    final done = Completer<void>();
    void fail(web.Event _) {
      if (!done.isCompleted) done.completeError(_failure(tx.error, action));
    }

    tx.oncomplete = ((web.Event _) {
      if (!done.isCompleted) done.complete();
    }).toJS;
    tx.onerror = fail.toJS;
    tx.onabort = fail.toJS;
    return done.future;
  }

  Future<bool> _exists(web.IDBDatabase db, String id) async {
    final tx = db.transaction(_store.toJS, 'readonly');
    final count = await _request(
      tx.objectStore(_store).count(id.toJS),
      'check',
    );
    return count != null && (count as JSNumber).toDartInt > 0;
  }

  @override
  Future<String> put(Uint8List bytes, {String? mimeType}) async {
    final id = contentAssetId(bytes);
    try {
      final db = await _open();
      if (await _exists(db, id)) return id;
      final tx = db.transaction(_store.toJS, 'readwrite');
      tx.objectStore(_store).put(bytes.toJS, id.toJS);
      await _committed(tx, 'save a photo');
      return id;
    } on StorageFailure {
      rethrow;
    } on Object catch (e) {
      throw StorageFailure('Browser storage failed to save a photo: $e');
    }
  }

  @override
  Future<Uint8List?> get(String id) async {
    if (!isValidAssetId(id)) return null;
    try {
      final db = await _open();
      final tx = db.transaction(_store.toJS, 'readonly');
      final value = await _request(tx.objectStore(_store).get(id.toJS), 'read');
      if (value.isUndefinedOrNull) return null;
      return (value! as JSUint8Array).toDart;
    } on Object {
      return null; // unreadable counts as missing; the editor shows a placeholder
    }
  }

  @override
  Future<void> remove(String id) async {
    if (!isValidAssetId(id)) return;
    try {
      final db = await _open();
      final tx = db.transaction(_store.toJS, 'readwrite');
      tx.objectStore(_store).delete(id.toJS);
      await _committed(tx, 'remove a photo');
    } on Object {
      // Nothing to clean up.
    }
  }
}
