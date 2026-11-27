import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Content-addressed asset id. Identical bytes always map to the same id, so
/// a photo imported twice (or into two projects) is stored once. SHA-256, not a
/// short hash: a collision would silently swap one user's photo for another.
String contentAssetId(Uint8List bytes) => 'sha256-${sha256.convert(bytes)}';

final _validId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Ids come back from stored project JSON, so they are untrusted. Stores must
/// check this before turning an id into a file name or storage key.
bool isValidAssetId(String id) => _validId.hasMatch(id);
