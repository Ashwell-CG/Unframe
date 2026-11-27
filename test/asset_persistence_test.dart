import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/app/providers.dart';
import 'package:unframe/engine/flutter_slide_renderer.dart';
import 'package:unframe/features/editor/editor_controller.dart';
import 'package:unframe/platform/memory_stores.dart';
import 'package:unframe/platform/native/file_asset_store.dart';
import 'package:unframe_core/unframe_core.dart';

Future<Uint8List> _solidPng(int r, int g, int b) =>
    const FlutterImageEncoder().encode(
      RasterImage(
        width: 8,
        height: 8,
        rgba: Uint8List.fromList([
          for (var i = 0; i < 64; i++) ...[r, g, b, 255],
        ]),
      ),
      ExportFormat.png,
    );

List<int> _pixel(RasterImage img, int x, int y) {
  final i = (y * img.width + x) * 4;
  return img.rgba.sublist(i, i + 4);
}

/// Renders slide 0 of [doc] at 100 px wide using the photos currently loaded.
Future<RasterImage> _renderSlide0(ProviderContainer c, UnframeDocument doc) {
  final plan = ExportPlan.build(doc, const ExportOptions(slideWidthPx: 100));
  return FlutterSlideRenderer(images: () => c.read(assetImagesProvider))
      .render(doc, plan.slides.first);
}

class _FullStore implements AssetStore {
  @override
  Future<String> put(Uint8List bytes, {String? mimeType}) async =>
      throw const StorageFailure('disk full', quotaExceeded: true);
  @override
  Future<Uint8List?> get(String id) async => null;
  @override
  Future<void> remove(String id) async {}
}

class _NullSink implements ExportSink {
  @override
  Future<void> save(List<ExportedFile> files) async {}
}

void main() {
  late Directory tmp;
  setUp(
    () async => tmp = await Directory.systemTemp.createTemp('unframe-e2e-'),
  );
  tearDown(() => tmp.delete(recursive: true));

  ProviderContainer app({
    required DocumentRepository repo,
    required AssetStore store,
    List<Override> extra = const [],
  }) => ProviderContainer(
    overrides: <Override>[
      documentRepositoryProvider.overrideWithValue(repo),
      assetStoreProvider.overrideWithValue(store),
      ...extra,
    ],
  );

  test(
    'an imported photo survives a restart, renders again and exports',
    () async {
      final repo = MemoryDocumentRepository(); // stands in for project storage
      FileAssetStore disk() => FileAssetStore(rootProvider: () async => tmp);
      final png = await _solidPng(0, 170, 0);

      // --- first session: import, then the project is saved.
      final first = app(repo: repo, store: disk());
      final imported = await first.read(editorProvider.notifier).importImages([
        ImportedImage(name: 'green.png', bytes: png),
      ]);
      expect(imported, 1);
      final saved = first.read(editorProvider).document;
      await repo.save(saved);
      final assetId = (saved.layers.single as ImageLayer).assetId!;
      expect(assetId, startsWith('sha256-'));
      first.dispose(); // "app closed": every decoded image is gone

      // --- second session: new providers, same disk and project storage.
      final second = app(repo: repo, store: disk());
      addTearDown(second.dispose);
      expect(second.read(assetImagesProvider), isEmpty);
      final reopened = (await repo.load(saved.id))!;
      await second.read(editorProvider.notifier).open(reopened);

      expect(second.read(assetImagesProvider).keys, contains(assetId));
      expect(second.read(editorProvider).missingAssets, isEmpty);
      // Slide 0, centre of the photo: solid green, not the grey placeholder.
      final withPhoto = await _renderSlide0(second, reopened);
      expect(_pixel(withPhoto, 50, 62), [0, 170, 0, 255]);

      // Same project, but the photo bytes are gone: placeholder, no crash.
      final lost = app(
        repo: repo,
        store: FileAssetStore(
          rootProvider: () async => Directory('${tmp.path}/empty'),
        ),
      );
      addTearDown(lost.dispose);
      await lost.read(editorProvider.notifier).open(reopened);
      expect(lost.read(editorProvider).missingAssets, {assetId});
      final withoutPhoto = await _renderSlide0(lost, reopened);
      // (30, 70) is inside the frame but off the placeholder's cross lines.
      expect(_pixel(withoutPhoto, 30, 70), [217, 217, 221, 255]);
    },
  );

  test('an older project whose photo is missing opens with a notice', () async {
    final doc = UnframeDocument.blank(id: 'old', slideCount: 2).copyWith(
      layers: const [
        ImageLayer(
          id: 'l1',
          transform: LayerTransform(
            center: Vec2(0.5, 0.6),
            size: Vec2(0.6, 0.6),
          ),
          assetId:
              'a1b2c3d4-1234', // Phase 1 style id; its bytes were never stored
        ),
        ImageLayer(
          id: 'l2',
          transform: LayerTransform(
            center: Vec2(1.5, 0.6),
            size: Vec2(0.6, 0.6),
          ),
          assetId: '../../etc/passwd', // hostile id from a tampered project
        ),
        ImageLayer(
          id: 'l3',
          transform: LayerTransform(
            center: Vec2(1.5, 0.6),
            size: Vec2(0.2, 0.2),
          ),
        ), // template placeholder: never loaded, never "missing"
      ],
    );
    final c = app(repo: MemoryDocumentRepository(), store: MemoryAssetStore());
    addTearDown(c.dispose);

    await c.read(editorProvider.notifier).open(doc);

    final s = c.read(editorProvider);
    expect(s.document.layers.length, 3);
    expect(s.missingAssets, {'a1b2c3d4-1234', '../../etc/passwd'});
    expect(s.message, contains('2 photos'));
  });

  test('undecodable stored bytes count as missing, not as a crash', () async {
    final store = MemoryAssetStore();
    final id = await store.put(Uint8List.fromList([1, 2, 3, 4]));
    final doc = UnframeDocument.blank(id: 'bad').copyWith(
      layers: [
        ImageLayer(
          id: 'l1',
          transform: const LayerTransform(
            center: Vec2(0.5, 0.6),
            size: Vec2(0.6, 0.6),
          ),
          assetId: id,
        ),
      ],
    );
    final c = app(repo: MemoryDocumentRepository(), store: store);
    addTearDown(c.dispose);
    await c.read(editorProvider.notifier).open(doc);
    expect(c.read(editorProvider).missingAssets, {id});
  });

  test('a full storage refuses the photo and says so', () async {
    final c = app(repo: MemoryDocumentRepository(), store: _FullStore());
    addTearDown(c.dispose);
    final png = await _solidPng(1, 2, 3);
    final n = await c.read(editorProvider.notifier).importImages([
      ImportedImage(name: 'big.png', bytes: png),
    ]);
    expect(n, 0);
    final s = c.read(editorProvider);
    expect(s.document.layers, isEmpty); // nothing half-added
    expect(s.message, contains('Not enough storage'));
  });

  test('export waits for photos and reports missing ones', () async {
    final doc = UnframeDocument.blank(id: 'exp', slideCount: 1).copyWith(
      layers: const [
        ImageLayer(
          id: 'l1',
          transform: LayerTransform(
            center: Vec2(0.5, 0.6),
            size: Vec2(0.5, 0.5),
          ),
          assetId: 'sha256-0000000000000000000000000000000000000000000000000000000000000000',
        ),
      ],
    );
    final c = app(
      repo: MemoryDocumentRepository(),
      store: MemoryAssetStore(),
      extra: [exportSinkProvider.overrideWithValue(_NullSink())],
    );
    addTearDown(c.dispose);
    final ctl = c.read(editorProvider.notifier);
    unawaited(ctl.open(doc)); // not awaited: export must wait on its own
    final msg = await ctl.exportSlides(1);
    expect(msg, contains('missing photo'));
  });
}
