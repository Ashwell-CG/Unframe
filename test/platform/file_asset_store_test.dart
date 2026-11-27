import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/platform/asset_ids.dart';
import 'package:unframe/platform/native/file_asset_store.dart';
import 'package:unframe_core/unframe_core.dart';

Uint8List _bytes(int seed, [int n = 64]) =>
    Uint8List.fromList(List.generate(n, (i) => (i * 7 + seed) & 0xff));

void main() {
  late Directory tmp;
  late Directory assets;
  late FileAssetStore store;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('unframe-assets-');
    assets = Directory('${tmp.path}${Platform.pathSeparator}assets');
    store = FileAssetStore(rootProvider: () async => assets);
  });
  tearDown(() => tmp.delete(recursive: true));

  test('round-trips bytes under a SHA-256 content id', () async {
    final b = _bytes(1);
    final id = await store.put(b);
    expect(id, startsWith('sha256-'));
    expect(id, contentAssetId(b));
    expect(await store.get(id), b);
  });

  test(
    'identical bytes are stored once; different bytes get new ids',
    () async {
      final a = await store.put(_bytes(1));
      final b = await store.put(_bytes(1));
      final c = await store.put(_bytes(2));
      expect(a, b);
      expect(a, isNot(c));
      expect(assets.listSync().whereType<File>().length, 2);
    },
  );

  test(
    'a new store on the same folder sees earlier photos (app restart)',
    () async {
      final id = await store.put(_bytes(3));
      final reopened = FileAssetStore(rootProvider: () async => assets);
      expect(await reopened.get(id), _bytes(3));
    },
  );

  test('unknown id returns null', () async {
    expect(await store.get('sha256-${'0' * 64}'), isNull);
  });

  test('ids that could escape the folder are refused', () async {
    File('${tmp.path}${Platform.pathSeparator}secret.bin')
        .writeAsBytesSync([1, 2, 3]);
    for (final bad in ['../secret', '..\\secret', 'a/b', '', 'x' * 200]) {
      expect(isValidAssetId(bad), isFalse, reason: bad);
      expect(await store.get(bad), isNull, reason: bad);
      await store.remove(bad); // must not throw or delete anything
    }
    expect(
      File('${tmp.path}${Platform.pathSeparator}secret.bin').existsSync(),
      isTrue,
    );
  });

  test('remove deletes the photo', () async {
    final id = await store.put(_bytes(4));
    await store.remove(id);
    expect(await store.get(id), isNull);
  });

  test('a damaged (wrong-size) file is rewritten on the next put', () async {
    final b = _bytes(5);
    final id = await store.put(b);
    File('${assets.path}${Platform.pathSeparator}$id.bin')
        .writeAsBytesSync([9, 9]);
    expect(await store.put(b), id);
    expect(await store.get(id), b);
  });

  test('an unwritable location surfaces as StorageFailure', () async {
    final blocker = File('${tmp.path}${Platform.pathSeparator}blocker')
      ..writeAsBytesSync([0]);
    final broken = FileAssetStore(
      rootProvider: () async => Directory('${blocker.path}/assets'),
    );
    await expectLater(broken.put(_bytes(6)), throwsA(isA<StorageFailure>()));
  });
}
