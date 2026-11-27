// Browser-only: IndexedDB does not exist on the Dart VM, so CI's plain
// `flutter test` skips this file. Run it with:
//   flutter test --platform chrome test/platform/indexed_db_asset_store_test.dart
@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/platform/asset_ids.dart';
import 'package:unframe/platform/web/indexed_db_asset_store.dart';

Uint8List _bytes(int seed, [int n = 4096]) =>
    Uint8List.fromList(List.generate(n, (i) => (i * 7 + seed) & 0xff));

void main() {
  // A fresh database per test keeps tests independent.
  IndexedDbAssetStore fresh() => IndexedDbAssetStore(
    databaseName: 'unframe-test-${DateTime.now().microsecondsSinceEpoch}',
  );

  test('round-trips bytes under a SHA-256 content id', () async {
    final store = fresh();
    final b = _bytes(1);
    final id = await store.put(b);
    expect(id, contentAssetId(b));
    expect(await store.get(id), b);
  });

  test('same bytes are stored once and keep the same id', () async {
    final store = fresh();
    expect(await store.put(_bytes(2)), await store.put(_bytes(2)));
  });

  test(
    'a second store object on the same database sees the photo (reload)',
    () async {
      const name = 'unframe-test-reload';
      final first = IndexedDbAssetStore(databaseName: name);
      final id = await first.put(_bytes(3));
      final second = IndexedDbAssetStore(databaseName: name);
      expect(await second.get(id), _bytes(3));
      await second.remove(id);
    },
  );

  test('unknown and invalid ids return null', () async {
    final store = fresh();
    expect(await store.get('sha256-${'0' * 64}'), isNull);
    expect(await store.get('../x'), isNull);
  });

  test('remove deletes the photo', () async {
    final store = fresh();
    final id = await store.put(_bytes(4));
    await store.remove(id);
    expect(await store.get(id), isNull);
  });
}
