import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe/app/app.dart';
import 'package:unframe/app/providers.dart';
import 'package:unframe/engine/flutter_slide_renderer.dart';
import 'package:unframe/features/editor/editor_controller.dart';
import 'package:unframe/platform/memory_stores.dart';
import 'package:unframe_core/unframe_core.dart';

/// Overrides every platform adapter so tests never touch Drift, the browser
/// or the file system.
List<Override> _overrides() => [
  documentRepositoryProvider.overrideWithValue(MemoryDocumentRepository()),
];

Future<void> _pumpAt(
  WidgetTester tester,
  Size size, {
  List<Override> extra = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [..._overrides(), ...extra],
      child: const UnframeApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group('responsive editor shell (no overflow, adapted chrome)', () {
    testWidgets('phone portrait: bottom toolbar, no side panels', (
      tester,
    ) async {
      await _pumpAt(tester, const Size(390, 844));
      expect(tester.takeException(), isNull);
      expect(find.text('Untitled carousel'), findsOneWidget);
      expect(find.text('Photo'), findsOneWidget); // bottom toolbar
      expect(find.text('LAYERS'), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
    });

    testWidgets('phone landscape still lays out', (tester) async {
      await _pumpAt(tester, const Size(844, 390));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tablet: navigation rail and tool rail', (tester) async {
      await _pumpAt(tester, const Size(820, 1180));
      expect(tester.takeException(), isNull);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byTooltip('Photo'), findsOneWidget);
      expect(find.text('LAYERS'), findsNothing);
    });

    testWidgets('desktop: tools, layers and inspector side by side', (
      tester,
    ) async {
      await _pumpAt(tester, const Size(1440, 900));
      expect(tester.takeException(), isNull);
      expect(find.text('LAYERS'), findsOneWidget);
      expect(find.text('Save to gallery'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Selection'), findsOneWidget);
    });

    testWidgets('without a share sink (web) there is no Share button', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        const Size(1440, 900),
        extra: [
          deviceCapabilitiesProvider.overrideWithValue(
            const DeviceCapabilities(isWeb: true),
          ),
          shareSinkProvider.overrideWithValue(null),
        ],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Download slides'), findsOneWidget);
      expect(find.text('Share'), findsNothing);
      expect(find.text('Save to gallery'), findsNothing);
    });

    testWidgets('narrow phone (320 px) does not overflow', (tester) async {
      await _pumpAt(tester, const Size(320, 568));
      expect(tester.takeException(), isNull);
    });
  });

  group('EditorController', () {
    ProviderContainer container() {
      final c = ProviderContainer(overrides: _overrides());
      addTearDown(c.dispose);
      return c;
    }

    test('add slide then undo and redo', () {
      final c = container();
      final ctl = c.read(editorProvider.notifier);
      expect(c.read(editorProvider).document.canvas.slideCount, 3);
      ctl.addSlide();
      expect(c.read(editorProvider).document.canvas.slideCount, 4);
      expect(c.read(editorProvider).canUndo, isTrue);
      ctl.undo();
      expect(c.read(editorProvider).document.canvas.slideCount, 3);
      ctl.redo();
      expect(c.read(editorProvider).document.canvas.slideCount, 4);
    });

    test('dragging a layer is one undo step', () {
      final c = container();
      final ctl = c.read(editorProvider.notifier)..addShape(ShapeKind.rect);
      final id = c.read(editorProvider).selectedId!;
      final start = c
          .read(editorProvider)
          .document
          .layerById(id)!
          .transform
          .center;
      for (var i = 0; i < 5; i++) {
        ctl.moveSelectedBy(const Vec2(0.01, 0));
      }
      ctl.endGesture();
      final moved = c
          .read(editorProvider)
          .document
          .layerById(id)!
          .transform
          .center;
      expect(moved.x, closeTo(start.x + 0.05, 1e-9));
      ctl.undo(); // undoes the whole drag, not the add
      expect(
        c.read(editorProvider).document.layerById(id)!.transform.center,
        start,
      );
    });

    test('view fit centres the canvas once the view size is known', () {
      final c = container();
      c.read(editorProvider.notifier).setViewSize(const Vec2(1000, 600));
      final s = c.read(editorProvider);
      final tl = s.viewport.worldToView(Vec2.zero);
      final br = s.viewport.worldToView(Vec2(3, s.document.canvas.slideHeight));
      expect(tl.x + br.x, closeTo(1000, 1e-6));
    });
  });

  group('rendering', () {
    testWidgets(
      'a layer crossing the seam renders continuously in both slides',
      (tester) async {
        final doc =
            UnframeDocument.blank(
              id: 'd',
              slideCount: 2,
              now: DateTime.utc(2026),
            ).copyWith(
              layers: const [
                ShapeLayer(
                  id: 'bar',
                  transform: LayerTransform(
                    center: Vec2(1, 0.6),
                    size: Vec2(0.5, 0.3),
                  ),
                  fillArgb: 0xFFFF0000,
                ),
              ],
            );
        final plan = ExportPlan.build(
          doc,
          const ExportOptions(slideWidthPx: 100),
        );
        final renderer = FlutterSlideRenderer(images: () => const {});

        await tester.runAsync(() async {
          final s0 = await renderer.render(doc, plan.slides[0]);
          final s1 = await renderer.render(doc, plan.slides[1]);
          expect(s0.width, 100);
          expect(s0.height, 125);

          List<int> px(RasterImage r, int x, int y) {
            final i = (y * r.width + x) * 4;
            return r.rgba.sublist(i, i + 4);
          }

          expect(px(s0, 99, 60), [255, 0, 0, 255]); // right edge of slide 1
          expect(px(s1, 0, 60), [255, 0, 0, 255]); // left edge of slide 2
          expect(px(s0, 10, 60), [255, 255, 255, 255]); // untouched background

          final png = await const FlutterImageEncoder().encode(
            s0,
            ExportFormat.png,
          );
          expect(png.sublist(1, 4), [0x50, 0x4E, 0x47]); // 'PNG' signature
        });
      },
    );

    testWidgets('JPEG is reported as unsupported until the Phase 2 encoder', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final img = RasterImage(
          width: 1,
          height: 1,
          rgba: Uint8List.fromList([0, 0, 0, 255]),
        );
        await expectLater(
          const FlutterImageEncoder().encode(img, ExportFormat.jpeg),
          throwsUnsupportedError,
        );
      });
    });
  });
}
