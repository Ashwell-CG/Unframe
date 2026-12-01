import 'dart:math' as math;

import 'canvas.dart';
import 'document.dart';
import 'geometry.dart';
import 'ports.dart';

enum ExportFormat {
  png('png', 'image/png'),
  jpeg('jpg', 'image/jpeg');

  const ExportFormat(this.extension, this.mimeType);
  final String extension;
  final String mimeType;
}

/// Hard bounds that keep exports inside browser/mobile memory budgets.
class ExportLimits {
  const ExportLimits({this.maxSidePx = 8192, this.maxSlidePixels = 33177600});

  /// Conservative profile for mobile browsers.
  static const mobileWeb = ExportLimits(
    maxSidePx: 4096,
    maxSlidePixels: 16777216,
  );
  static const native = ExportLimits();

  final int maxSidePx;
  final int maxSlidePixels;

  /// Largest slide width in pixels that respects every limit for [canvas].
  int maxSlideWidth(CanvasSpec canvas) {
    final hpw = canvas.aspect.heightPerWidth;
    final bySide = math.min(maxSidePx.toDouble(), maxSidePx / hpw);
    final byArea = math.sqrt(maxSlidePixels / hpw);
    return math.min(bySide, byArea).floor();
  }
}

class ExportOptions {
  const ExportOptions({
    this.slideWidthPx = 1080,
    this.format = ExportFormat.jpeg,
    this.jpegQuality = 92,
  });

  /// 1080 = 1x, 2160 = 2x, 3240 = 3x for the default aspect.
  final int slideWidthPx;
  final ExportFormat format;
  final int jpegQuality;
}

class ExportLimitException implements Exception {
  const ExportLimitException(this.requestedWidthPx, this.maxWidthPx);
  final int requestedWidthPx;
  final int maxWidthPx;
  @override
  String toString() =>
      'Slide width $requestedWidthPx px exceeds this device limit of $maxWidthPx px';
}

/// One output image: which slice of the world, what size, which layers.
class SlidePlan {
  const SlidePlan({
    required this.index,
    required this.widthPx,
    required this.heightPx,
    required this.worldRect,
    required this.layerIds,
    required this.fileName,
  });

  final int index;
  final int widthPx;
  final int heightPx;

  /// Slice of world space (slide-width units) this image shows.
  final Rect2 worldRect;

  /// Visible layers touching this slide, bottom to top. A layer crossing a
  /// seam appears in the plan of both neighbours.
  final List<String> layerIds;
  final String fileName;

  /// World units to pixels.
  double get scale => widthPx / worldRect.width;
}

class ExportPlan {
  const ExportPlan(this.slides, this.options);

  /// Builds the per-slide plan. Rendering each slide as the same world
  /// transform translated by -index guarantees neighbouring images line up.
  factory ExportPlan.build(
    UnframeDocument doc,
    ExportOptions options, {
    ExportLimits limits = ExportLimits.native,
  }) {
    final canvas = doc.canvas;
    final maxW = limits.maxSlideWidth(canvas);
    if (options.slideWidthPx > maxW) {
      throw ExportLimitException(options.slideWidthPx, maxW);
    }
    final widthPx = options.slideWidthPx;
    final heightPx = (widthPx * canvas.slideHeight).round();
    final digits = math.max(2, '${canvas.slideCount}'.length);
    final slug = _slug(doc.title);
    return ExportPlan([
      for (var i = 0; i < canvas.slideCount; i++)
        SlidePlan(
          index: i,
          widthPx: widthPx,
          heightPx: heightPx,
          worldRect: canvas.slideRect(i),
          layerIds: [
            for (final l in doc.layers)
              if (l.visible &&
                  l.transform.worldBounds.intersects(canvas.slideRect(i)))
                l.id,
          ],
          fileName:
              '$slug-${(i + 1).toString().padLeft(digits, '0')}.${options.format.extension}',
        ),
    ], options);
  }

  final List<SlidePlan> slides;
  final ExportOptions options;

  static String _slug(String title) {
    final s = title
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return s.isEmpty ? 'unframe' : s;
  }
}

/// Orchestrates render -> encode -> deliver. One slide in memory at a time so
/// peak memory stays at a single raster, which matters on mobile browsers.
class ExportEngine {
  const ExportEngine({
    required this.renderer,
    required this.encoder,
    required this.sink,
  });

  final SlideRenderer renderer;
  final ImageEncoder encoder;
  final ExportSink sink;

  /// Returns the number of files delivered. [onProgress] gets (done, total).
  /// [sink] overrides the default destination, so one render-and-encode
  /// pipeline serves both saving and sharing.
  Future<int> run(
    UnframeDocument doc,
    ExportOptions options, {
    ExportLimits limits = ExportLimits.native,
    void Function(int done, int total)? onProgress,
    ExportSink? sink,
  }) async {
    final plan = ExportPlan.build(doc, options, limits: limits);
    final files = <ExportedFile>[];
    for (final slide in plan.slides) {
      final raster = await renderer.render(doc, slide);
      final bytes = await encoder.encode(
        raster,
        options.format,
        quality: options.jpegQuality,
      );
      files.add(
        ExportedFile(
          fileName: slide.fileName,
          mimeType: options.format.mimeType,
          bytes: bytes,
        ),
      );
      onProgress?.call(files.length, plan.slides.length);
    }
    await (sink ?? this.sink).save(files);
    return files.length;
  }
}
