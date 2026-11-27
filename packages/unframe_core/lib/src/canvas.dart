import 'dart:math' as math;

import 'geometry.dart';

/// Hard cap on slides, protects browser memory and keeps export bounded.
const int maxSlides = 20;

/// Slide aspect ratio as integer width:height (e.g. 4:5).
class AspectRatioSpec {
  const AspectRatioSpec(this.w, this.h)
    : assert(w > 0 && h > 0, 'aspect must be positive');

  factory AspectRatioSpec.fromJson(Map<String, Object?> j) =>
      AspectRatioSpec(j['w']! as int, j['h']! as int);

  static const portrait4x5 = AspectRatioSpec(4, 5);
  static const square = AspectRatioSpec(1, 1);
  static const story9x16 = AspectRatioSpec(9, 16);
  static const portrait3x4 = AspectRatioSpec(3, 4);

  final int w;
  final int h;

  /// Slide height expressed in slide widths.
  double get heightPerWidth => h / w;

  Map<String, Object?> toJson() => {'w': w, 'h': h};

  @override
  bool operator ==(Object other) =>
      other is AspectRatioSpec && other.w == w && other.h == h;

  @override
  int get hashCode => Object.hash(w, h);

  @override
  String toString() => '$w:$h';
}

/// Canvas coordinate system.
///
/// World space is resolution independent: 1.0 = one slide width. Slide i
/// covers x in [i, i+1) and y in [0, slideHeight). All layer geometry lives
/// here, so exporting at 1080 px or 2160 px per slide is just a multiply.
class CanvasSpec {
  const CanvasSpec({required this.slideCount, required this.aspect})
    : assert(slideCount >= 1 && slideCount <= maxSlides, 'slideCount range');

  factory CanvasSpec.fromJson(Map<String, Object?> j) => CanvasSpec(
    slideCount: j['slideCount']! as int,
    aspect: AspectRatioSpec.fromJson(
      (j['aspect']! as Map).cast<String, Object?>(),
    ),
  );

  final int slideCount;
  final AspectRatioSpec aspect;

  double get slideHeight => aspect.heightPerWidth;
  Rect2 get worldBounds => Rect2(0, 0, slideCount.toDouble(), slideHeight);
  Rect2 slideRect(int i) => Rect2(i.toDouble(), 0, i + 1.0, slideHeight);

  /// Slides whose rectangle overlaps [r], ascending. A layer spanning a seam
  /// returns both neighbours, which is what makes carousels seamless.
  List<int> slidesIntersecting(Rect2 r) => [
    for (var i = 0; i < slideCount; i++)
      if (slideRect(i).intersects(r)) i,
  ];

  /// Slide index containing [p], clamped to the canvas.
  int slideOf(Vec2 p) => math.min(math.max(p.x.floor(), 0), slideCount - 1);

  CanvasSpec copyWith({int? slideCount, AspectRatioSpec? aspect}) => CanvasSpec(
    slideCount: slideCount ?? this.slideCount,
    aspect: aspect ?? this.aspect,
  );

  Map<String, Object?> toJson() => {
    'slideCount': slideCount,
    'aspect': aspect.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is CanvasSpec &&
      other.slideCount == slideCount &&
      other.aspect == aspect;

  @override
  int get hashCode => Object.hash(slideCount, aspect);
}

/// Mapping between world space and view (screen) pixels.
/// view = world * zoom + pan, where zoom is view pixels per slide width.
class Viewport {
  const Viewport({this.zoom = 300, this.pan = Vec2.zero});

  static const double minZoom = 10;
  static const double maxZoom = 8000;

  final double zoom;
  final Vec2 pan;

  Vec2 worldToView(Vec2 w) => w * zoom + pan;
  Vec2 viewToWorld(Vec2 v) => (v - pan) / zoom;

  Viewport panBy(Vec2 deltaView) => Viewport(zoom: zoom, pan: pan + deltaView);

  /// Zooms by [factor] keeping the world point under [anchorView] fixed.
  Viewport zoomAt(Vec2 anchorView, double factor) {
    final next = math.min(math.max(zoom * factor, minZoom), maxZoom);
    final k = next / zoom;
    return Viewport(zoom: next, pan: anchorView - (anchorView - pan) * k);
  }

  /// Viewport that fits [world] inside [viewSize] with [padding] view pixels.
  static Viewport fit(Vec2 viewSize, Rect2 world, {double padding = 24}) {
    final availW = math.max(viewSize.x - 2 * padding, 1);
    final availH = math.max(viewSize.y - 2 * padding, 1);
    final z = math.min(
      math.max(math.min(availW / world.width, availH / world.height), minZoom),
      maxZoom,
    );
    final pan = Vec2(
      (viewSize.x - world.width * z) / 2 - world.left * z,
      (viewSize.y - world.height * z) / 2 - world.top * z,
    );
    return Viewport(zoom: z, pan: pan);
  }

  @override
  bool operator ==(Object other) =>
      other is Viewport && other.zoom == zoom && other.pan == pan;

  @override
  int get hashCode => Object.hash(zoom, pan);
}
