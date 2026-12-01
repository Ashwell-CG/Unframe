import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/platform/native/native_export_sinks.dart';
import 'package:unframe_core/unframe_core.dart';

List<ExportedFile> _files(int n) => [
  for (var i = 0; i < n; i++)
    ExportedFile(
      fileName: 'trip-0${i + 1}.png',
      mimeType: 'image/png',
      bytes: Uint8List.fromList([i, i + 1, i + 2]),
    ),
];

class _FakeGallery implements GalleryApi {
  _FakeGallery({
    this.granted = true,
    this.grantOnRequest = true,
    this.failAt,
    this.failure = const GalleryError(GalleryErrorKind.other, 'boom'),
  });

  bool granted;
  final bool grantOnRequest;
  final int? failAt;
  final GalleryError failure;
  final saved = <String>[];
  var permissionRequests = 0;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted = grantOnRequest;
  }

  @override
  Future<void> putImage(Uint8List bytes, {required String name}) async {
    if (saved.length == failAt) throw failure;
    saved.add(name);
  }
}

class _FakeShare implements ShareApi {
  _FakeShare({this.outcome = ShareOutcome.shared, this.error});

  final ShareOutcome outcome;
  final Object? error;
  List<String> names = [];
  List<bool> existedDuringShare = [];

  @override
  Future<ShareOutcome> shareFiles(
    List<String> paths,
    List<String> names,
  ) async {
    this.names = names;
    existedDuringShare = [for (final p in paths) File(p).existsSync()];
    if (error != null) throw error!;
    return outcome;
  }
}

void main() {
  group('GalleryExportSink', () {
    test('saves every slide in order under its .png name', () async {
      final gallery = _FakeGallery();
      await GalleryExportSink(gallery: gallery).save(_files(3));
      expect(gallery.saved, ['trip-01.png', 'trip-02.png', 'trip-03.png']);
      expect(gallery.permissionRequests, 0); // already granted: no prompt
    });

    test(
      'asks for permission when it is not granted yet, then saves',
      () async {
        final gallery = _FakeGallery(granted: false);
        await GalleryExportSink(gallery: gallery).save(_files(2));
        expect(gallery.permissionRequests, 1);
        expect(gallery.saved.length, 2);
      },
    );

    test('refused permission saves nothing and says so', () async {
      final gallery = _FakeGallery(granted: false, grantOnRequest: false);
      await expectLater(
        GalleryExportSink(gallery: gallery).save(_files(2)),
        throwsA(isA<ExportPermissionDenied>()),
      );
      expect(gallery.saved, isEmpty);
    });

    test(
      'permission revoked before the first save is a permission error',
      () async {
        final gallery = _FakeGallery(
          failAt: 0,
          failure: const GalleryError(GalleryErrorKind.permissionDenied),
        );
        await expectLater(
          GalleryExportSink(gallery: gallery).save(_files(2)),
          throwsA(isA<ExportPermissionDenied>()),
        );
      },
    );

    test(
      'a failure after some slides is reported as partial and stops',
      () async {
        final gallery = _FakeGallery(
          failAt: 1,
          failure: const GalleryError(GalleryErrorKind.notEnoughSpace),
        );
        await expectLater(
          GalleryExportSink(gallery: gallery).save(_files(3)),
          throwsA(
            isA<ExportPartialFailure>()
                .having((e) => e.saved, 'saved', 1)
                .having((e) => e.total, 'total', 3)
                .having(
                  (e) => e.message,
                  'message',
                  'the device is out of storage',
                ),
          ),
        );
        expect(gallery.saved, ['trip-01.png']); // third slide never attempted
      },
    );

    test(
      'out of storage on the first slide is a storage-full failure',
      () async {
        final gallery = _FakeGallery(
          failAt: 0,
          failure: const GalleryError(GalleryErrorKind.notEnoughSpace),
        );
        await expectLater(
          GalleryExportSink(gallery: gallery).save(_files(2)),
          throwsA(
            isA<ExportDeliveryFailed>().having(
              (e) => e.storageFull,
              'storageFull',
              true,
            ),
          ),
        );
      },
    );

    test('an unexpected error on the first slide keeps its detail', () async {
      final gallery = _FakeGallery(failAt: 0);
      await expectLater(
        GalleryExportSink(gallery: gallery).save(_files(1)),
        throwsA(
          isA<ExportDeliveryFailed>()
              .having((e) => e.storageFull, 'storageFull', false)
              .having((e) => e.message, 'message', 'boom'),
        ),
      );
    });
  });

  group('ShareExportSink', () {
    late Directory tmp;
    late Directory root;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('unframe-share-test-');
      root = Directory('${tmp.path}${Platform.pathSeparator}unframe-share');
    });
    tearDown(() => tmp.delete(recursive: true));

    test(
      'writes every slide, shares it, and keeps files for the receiver',
      () async {
        final api = _FakeShare();
        await ShareExportSink(
          api: api,
          tempRoot: () async => root,
        ).save(_files(3));
        expect(api.names, ['trip-01.png', 'trip-02.png', 'trip-03.png']);
        expect(api.existedDuringShare, [true, true, true]);
        expect(root.listSync().length, 3); // a finished share leaves them
      },
    );

    test('a dismissed share sheet is a cancellation and cleans up', () async {
      final api = _FakeShare(outcome: ShareOutcome.dismissed);
      await expectLater(
        ShareExportSink(api: api, tempRoot: () async => root).save(_files(2)),
        throwsA(isA<ExportCancelled>()),
      );
      expect(root.existsSync(), isFalse);
    });

    test('an unknown outcome is treated as success', () async {
      final api = _FakeShare(outcome: ShareOutcome.unknown);
      await ShareExportSink(
        api: api,
        tempRoot: () async => root,
      ).save(_files(1));
    });

    test(
      'files from an earlier share are removed before the next one',
      () async {
        root.createSync(recursive: true);
        File('${root.path}${Platform.pathSeparator}stale.png')
            .writeAsBytesSync([9]);
        final api = _FakeShare();
        await ShareExportSink(
          api: api,
          tempRoot: () async => root,
        ).save(_files(1));
        final names = root
            .listSync()
            .map((e) => e.uri.pathSegments.last)
            .toList();
        expect(names, ['trip-01.png']);
      },
    );

    test('a share sheet error is a failure and leaves no temp files', () async {
      final api = _FakeShare(error: StateError('no activity'));
      await expectLater(
        ShareExportSink(api: api, tempRoot: () async => root).save(_files(2)),
        throwsA(isA<ExportDeliveryFailed>()),
      );
      expect(root.existsSync(), isFalse);
    });

    test('an unwritable temp folder is reported, not thrown raw', () async {
      final blocker = File('${tmp.path}${Platform.pathSeparator}blocker')
        ..writeAsBytesSync([0]);
      final api = _FakeShare();
      await expectLater(
        ShareExportSink(
          api: api,
          tempRoot: () async => Directory('${blocker.path}/share'),
        ).save(_files(1)),
        throwsA(isA<ExportDeliveryFailed>()),
      );
    });
  });
}
