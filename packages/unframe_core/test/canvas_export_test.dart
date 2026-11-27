import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:unframe_core/unframe_core.dart';

ShapeLayer _shape(String id, double cx, double w) => ShapeLayer(
  id: id,
  transform: LayerTransform(center: Vec2(cx, 0.6), size: Vec2(w, 0.3)),
);

UnframeDocument _doc({String title = 'My Trip!'}) =>
    UnframeDocument.blank(
      id: 'd1',
      title: title,
      slideCount: 3,
      now: DateTime.utc(2026),
    ).copyWith(
      layers: [
        _shape('inSlide0', 0.5, 0.4), // x 0.3..0.7
        _shape('crossSeam', 1.0, 0.5), // x 0.75..1.25 spans slides 0 and 1
        _shape('inSlide2', 2.5, 0.4),
      ],
    );

class _FakeRenderer implements SlideRenderer {
  final rendered = <int>[];
  @override
  Future<RasterImage> render(UnframeDocument doc, SlidePlan slide) async {
    rendered.add(slide.index);
    return RasterImage(
      width: slide.widthPx,
      height: slide.heightPx,
      rgba: Uint8List(4),
    );
  }
}

class _FakeEncoder implements ImageEncoder {
  @override
  Future<Uint8List> encode(
    RasterImage image,
    ExportFormat format, {
    int quality = 92,
  }) async => Uint8List.fromList([image.width & 0xff]);
}

class _ThrowingSink implements ExportSink {
  _ThrowingSink(this.error);
  final Object error;
  @override
  Future<void> save(List<ExportedFile> files) async => throw error;
}

class _FakeSink implements ExportSink {
  List<ExportedFile> saved = [];
  @override
  Future<void> save(List<ExportedFile> files) async => saved = files;
}

void main() {
  group('CanvasSpec', () {
    const canvas = CanvasSpec(
      slideCount: 3,
      aspect: AspectRatioSpec.portrait4x5,
    );

    test('slide height follows aspect', () {
      expect(canvas.slideHeight, 1.25);
      expect(canvas.worldBounds, const Rect2(0, 0, 3, 1.25));
    });

    test('a rect crossing a seam intersects both neighbours', () {
      expect(canvas.slidesIntersecting(const Rect2(0.75, 0, 1.25, 1)), [0, 1]);
    });

    test('a rect ending exactly on the seam stays in one slide', () {
      expect(canvas.slidesIntersecting(const Rect2(0.5, 0, 1.0, 1)), [0]);
    });

    test('slideOf clamps to the canvas', () {
      expect(canvas.slideOf(const Vec2(-4, 0)), 0);
      expect(canvas.slideOf(const Vec2(99, 0)), 2);
      expect(canvas.slideOf(const Vec2(1.5, 0)), 1);
    });
  });

  group('Viewport', () {
    test('zoomAt keeps the anchor world point fixed', () {
      const vp = Viewport(zoom: 300, pan: Vec2(20, 30));
      const anchor = Vec2(400, 250);
      final before = vp.viewToWorld(anchor);
      final after = vp.zoomAt(anchor, 1.5).viewToWorld(anchor);
      expect(after.x, closeTo(before.x, 1e-9));
      expect(after.y, closeTo(before.y, 1e-9));
    });

    test('zoom is clamped', () {
      expect(const Viewport().zoomAt(Vec2.zero, 1e9).zoom, Viewport.maxZoom);
      expect(const Viewport().zoomAt(Vec2.zero, 1e-9).zoom, Viewport.minZoom);
    });

    test('fit centres the world in the view', () {
      final vp = Viewport.fit(
        const Vec2(1000, 600),
        const Rect2(0, 0, 3, 1.25),
      );
      final topLeft = vp.worldToView(Vec2.zero);
      final bottomRight = vp.worldToView(const Vec2(3, 1.25));
      expect(topLeft.x + bottomRight.x, closeTo(1000, 1e-6));
      expect(topLeft.y + bottomRight.y, closeTo(600, 1e-6));
    });
  });

  group('ExportPlan', () {
    test('sizes, names and seam membership', () {
      final plan = ExportPlan.build(_doc(), const ExportOptions());
      expect(plan.slides.map((s) => s.fileName), [
        'my-trip-01.jpg',
        'my-trip-02.jpg',
        'my-trip-03.jpg',
      ]);
      expect(plan.slides.first.widthPx, 1080);
      expect(plan.slides.first.heightPx, 1350);
      expect(plan.slides[0].layerIds, ['inSlide0', 'crossSeam']);
      expect(plan.slides[1].layerIds, ['crossSeam']);
      expect(plan.slides[2].layerIds, ['inSlide2']);
    });

    test('hidden layers are skipped', () {
      final d = _doc();
      final hidden = d.layers.first.copyWith(visible: false);
      final plan = ExportPlan.build(d.withLayer(hidden), const ExportOptions());
      expect(plan.slides[0].layerIds, ['crossSeam']);
    });

    test('empty title falls back to unframe', () {
      final plan = ExportPlan.build(_doc(title: '???'), const ExportOptions());
      expect(plan.slides.first.fileName, 'unframe-01.jpg');
    });

    test('mobile web limit allows 3x but rejects 4x for 4:5', () {
      const web = ExportLimits.mobileWeb;
      expect(
        () => ExportPlan.build(
          _doc(),
          const ExportOptions(slideWidthPx: 3240),
          limits: web,
        ),
        returnsNormally,
      );
      expect(
        () => ExportPlan.build(
          _doc(),
          const ExportOptions(slideWidthPx: 4320),
          limits: web,
        ),
        throwsA(isA<ExportLimitException>()),
      );
    });
  });

  group('ExportEngine', () {
    test(
      'renders each slide in order, reports progress, delivers once',
      () async {
        final renderer = _FakeRenderer();
        final sink = _FakeSink();
        final progress = <int>[];
        final n =
            await ExportEngine(
              renderer: renderer,
              encoder: _FakeEncoder(),
              sink: sink,
            ).run(
              _doc(),
              const ExportOptions(),
              onProgress: (d, t) => progress.add(d),
            );
        expect(n, 3);
        expect(renderer.rendered, [0, 1, 2]);
        expect(progress, [1, 2, 3]);
        expect(sink.saved.map((f) => f.mimeType).toSet(), {'image/jpeg'});
      },
    );

    test('a sink passed to run replaces the default destination', () async {
      final defaultSink = _FakeSink();
      final shareSink = _FakeSink();
      await ExportEngine(
        renderer: _FakeRenderer(),
        encoder: _FakeEncoder(),
        sink: defaultSink,
      ).run(_doc(), const ExportOptions(), sink: shareSink);
      expect(shareSink.saved.length, 3);
      expect(defaultSink.saved, isEmpty);
    });

    test('a delivery error from the sink propagates unchanged', () async {
      final engine = ExportEngine(
        renderer: _FakeRenderer(),
        encoder: _FakeEncoder(),
        sink: _ThrowingSink(const ExportPermissionDenied()),
      );
      await expectLater(
        engine.run(_doc(), const ExportOptions()),
        throwsA(isA<ExportPermissionDenied>()),
      );
    });
  });
}
