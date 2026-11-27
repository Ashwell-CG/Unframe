import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/app/providers.dart';
import 'package:unframe/features/editor/editor_controller.dart';
import 'package:unframe/platform/memory_stores.dart';
import 'package:unframe_core/unframe_core.dart';

/// Records what it was asked to deliver, optionally failing.
class _Sink implements ExportSink {
  _Sink([this.error]);
  final Object? error;
  List<String> delivered = [];

  @override
  Future<void> save(List<ExportedFile> files) async {
    if (error != null) throw error!;
    delivered = [for (final f in files) f.fileName];
  }
}

ProviderContainer _app({required _Sink save, _Sink? share, bool web = false}) {
  final overrides = <Override>[
    documentRepositoryProvider.overrideWithValue(MemoryDocumentRepository()),
    assetStoreProvider.overrideWithValue(MemoryAssetStore()),
    deviceCapabilitiesProvider.overrideWithValue(
      DeviceCapabilities(isWeb: web),
    ),
    exportSinkProvider.overrideWithValue(save),
    shareSinkProvider.overrideWithValue(share),
  ];
  return ProviderContainer(overrides: overrides);
}

void main() {
  Future<String> exportWith(
    _Sink save, {
    _Sink? share,
    ExportMode mode = ExportMode.save,
    bool web = false,
  }) async {
    final c = _app(save: save, share: share, web: web);
    addTearDown(c.dispose);
    return c.read(editorProvider.notifier).exportSlides(1, mode: mode);
  }

  group('save', () {
    test('native success names the gallery', () async {
      final sink = _Sink();
      expect(await exportWith(sink), 'Saved 3 slides to your gallery.');
      expect(sink.delivered, [
        'untitled-carousel-01.png',
        'untitled-carousel-02.png',
        'untitled-carousel-03.png',
      ]);
    });

    test(
      'web success says downloaded and keeps using the download sink',
      () async {
        final sink = _Sink();
        expect(await exportWith(sink, web: true), 'Downloaded 3 slides.');
        expect(sink.delivered.length, 3);
      },
    );

    test('permission denied tells the user how to fix it', () async {
      final msg = await exportWith(_Sink(const ExportPermissionDenied()));
      expect(msg, contains('permission'));
      expect(msg, contains('Settings'));
    });

    test('partial failure says how many slides were saved and why', () async {
      final msg = await exportWith(
        _Sink(
          const ExportPartialFailure(
            saved: 1,
            total: 3,
            reason: 'the device is out of storage',
          ),
        ),
      );
      expect(
        msg,
        'Only 1 of 3 slides were saved; the rest failed because the device is out of storage.',
      );
    });

    test('a full device gets an actionable message', () async {
      final msg = await exportWith(
        _Sink(const ExportDeliveryFailed('disk full', storageFull: true)),
      );
      expect(msg, startsWith('Not enough storage'));
    });

    test('any other delivery failure keeps its reason', () async {
      final msg = await exportWith(
        _Sink(const ExportDeliveryFailed('the format is not supported')),
      );
      expect(msg, 'Export failed: the format is not supported.');
    });

    test('an unexpected error does not escape', () async {
      final msg = await exportWith(_Sink(StateError('boom')));
      expect(msg, startsWith('Export failed:'));
    });
  });

  group('share', () {
    test('uses the share sink, not the save sink', () async {
      final save = _Sink();
      final share = _Sink();
      final msg = await exportWith(save, share: share, mode: ExportMode.share);
      expect(msg, 'Opened the share sheet with 3 slides.');
      expect(share.delivered.length, 3);
      expect(save.delivered, isEmpty);
    });

    test('a dismissed share sheet reads as a cancellation', () async {
      final msg = await exportWith(
        _Sink(),
        share: _Sink(const ExportCancelled()),
        mode: ExportMode.share,
      );
      expect(msg, 'Share cancelled. Nothing was sent.');
    });

    test('is refused cleanly where no share sink exists (web)', () async {
      final msg = await exportWith(_Sink(), mode: ExportMode.share, web: true);
      expect(msg, 'Sharing is not available on this device.');
    });
  });
}
