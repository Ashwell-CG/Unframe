import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

/// Scale used to lay out text: glyphs are laid out at fontSize * kTextScale and
/// drawn through canvas.scale(1 / kTextScale), because world units are tiny
/// (one slide width = 1.0) and text layout needs normal-sized numbers.
const double kTextScale = 1000;

/// Paints the document in world space (1.0 = one slide width). The caller sets
/// up the canvas transform, so the same function serves the on-screen editor
/// and the exporter. [only] restricts painting to those layer ids.
void paintDocument(
  Canvas canvas,
  UnframeDocument doc,
  Map<String, ui.Image> images, {
  Set<String>? only,
  FilterQuality quality = FilterQuality.medium,
}) {
  final world = doc.canvas.worldBounds;
  switch (doc.background) {
    case SolidBackground(:final argb):
      canvas.drawRect(
        Rect.fromLTRB(world.left, world.top, world.right, world.bottom),
        Paint()..color = Color(argb),
      );
  }
  for (final layer in doc.layers) {
    if (!layer.visible) continue;
    if (only != null && !only.contains(layer.id)) continue;
    _paintLayer(canvas, layer, images, quality);
  }
}

void _paintLayer(
  Canvas canvas,
  Layer layer,
  Map<String, ui.Image> images,
  FilterQuality quality,
) {
  final t = layer.transform;
  final m = t.toWorld();
  final rect = Rect.fromLTWH(0, 0, t.size.x, t.size.y);
  canvas
    ..save()
    ..transform(
      Float64List.fromList([
        m.a, m.b, 0, 0, //
        m.c, m.d, 0, 0,
        0, 0, 1, 0,
        m.tx, m.ty, 0, 1,
      ]),
    );
  final translucent = layer.opacity < 1;
  if (translucent) {
    canvas.saveLayer(
      rect,
      Paint()..color = Color.fromRGBO(0, 0, 0, layer.opacity),
    );
  }
  switch (layer) {
    case ShapeLayer():
      _paintShape(canvas, layer, rect);
    case ImageLayer():
      _paintImage(canvas, layer, rect, images, quality);
    case TextLayer():
      _paintText(canvas, layer, rect);
  }
  if (translucent) canvas.restore();
  canvas.restore();
}

void _paintShape(Canvas canvas, ShapeLayer s, Rect rect) {
  void draw(Paint p) {
    switch (s.kind) {
      case ShapeKind.rect:
        canvas.drawRect(rect, p);
      case ShapeKind.roundRect:
        canvas.drawRRect(
          RRect.fromRectXY(rect, s.cornerRadius, s.cornerRadius),
          p,
        );
      case ShapeKind.ellipse:
        canvas.drawOval(rect, p);
    }
  }

  draw(Paint()..color = Color(s.fillArgb));
  if (s.strokeWidth > 0) {
    draw(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.strokeWidth
        ..color = Color(s.strokeArgb),
    );
  }
}

void _paintImage(
  Canvas canvas,
  ImageLayer l,
  Rect rect,
  Map<String, ui.Image> images,
  FilterQuality quality,
) {
  final img = l.assetId == null ? null : images[l.assetId];
  if (img == null) {
    // Placeholder frame: template slot or photo still decoding.
    canvas
      ..drawRect(rect, Paint()..color = const Color(0xFFD9D9DD))
      ..drawLine(
        rect.topLeft,
        rect.bottomRight,
        Paint()
          ..color = const Color(0xFFB4B4BA)
          ..strokeWidth = 0.004,
      )
      ..drawLine(
        rect.topRight,
        rect.bottomLeft,
        Paint()
          ..color = const Color(0xFFB4B4BA)
          ..strokeWidth = 0.004,
      );
    return;
  }
  final iw = img.width.toDouble(), ih = img.height.toDouble();
  final fitScale = l.fit == ImageFit.cover
      ? (rect.width / iw > rect.height / ih
            ? rect.width / iw
            : rect.height / ih)
      : (rect.width / iw < rect.height / ih
            ? rect.width / iw
            : rect.height / ih);
  final scale = fitScale * l.contentZoom;
  final src = Rect.fromCenter(
    center: Offset(
      iw / 2 + l.contentOffset.x * iw,
      ih / 2 + l.contentOffset.y * ih,
    ),
    width: rect.width / scale,
    height: rect.height / scale,
  );
  canvas
    ..save()
    ..clipRect(rect)
    ..drawImageRect(img, src, rect, Paint()..filterQuality = quality)
    ..restore();
}

void _paintText(Canvas canvas, TextLayer l, Rect rect) {
  final painter = TextPainter(
    text: TextSpan(
      children: [
        for (final r in l.runs)
          TextSpan(
            text: r.text,
            style: TextStyle(
              fontSize: r.fontSize * kTextScale,
              color: Color(r.colorArgb),
              fontWeight: r.bold ? FontWeight.w700 : FontWeight.w400,
              fontStyle: r.italic ? FontStyle.italic : FontStyle.normal,
              height: l.lineHeight,
              fontFamily: r.fontFamily == 'sans' ? null : r.fontFamily,
            ),
          ),
      ],
    ),
    textDirection: TextDirection.ltr,
    textAlign: switch (l.align) {
      TextAlignment.start => TextAlign.start,
      TextAlignment.center => TextAlign.center,
      TextAlignment.end => TextAlign.end,
    },
  )..layout(maxWidth: rect.width * kTextScale);
  canvas
    ..save()
    ..clipRect(rect)
    ..scale(1 / kTextScale);
  painter.paint(canvas, Offset.zero);
  canvas.restore();
  painter.dispose();
}

/// On-screen painter: workspace, slide frames, content, seams and selection.
class DocumentPainter extends CustomPainter {
  DocumentPainter({
    required this.document,
    required this.viewport,
    required this.images,
    required this.workspaceColor,
    required this.guideColor,
    required this.accentColor,
    this.selectedId,
  });

  final UnframeDocument document;
  final Viewport viewport;
  final Map<String, ui.Image> images;
  final Color workspaceColor;
  final Color guideColor;
  final Color accentColor;
  final String? selectedId;

  Offset _toView(Vec2 world) {
    final v = viewport.worldToView(world);
    return Offset(v.x, v.y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = workspaceColor);
    final world = document.canvas.worldBounds;
    final tl = _toView(Vec2(world.left, world.top));
    final br = _toView(Vec2(world.right, world.bottom));
    final frame = Rect.fromPoints(tl, br);

    canvas.drawRect(
      frame.shift(const Offset(0, 4)),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    canvas
      ..save()
      ..clipRect(frame)
      ..translate(viewport.pan.x, viewport.pan.y)
      ..scale(viewport.zoom);
    paintDocument(canvas, document, images);
    canvas.restore();

    // Seams between slides and slide numbers.
    final seamPaint = Paint()
      ..color = guideColor
      ..strokeWidth = 1;
    for (var i = 1; i < document.canvas.slideCount; i++) {
      final a = _toView(Vec2(i.toDouble(), world.top));
      final b = _toView(Vec2(i.toDouble(), world.bottom));
      canvas.drawLine(a, b, seamPaint);
    }
    for (var i = 0; i < document.canvas.slideCount; i++) {
      final p = _toView(Vec2(i.toDouble(), world.top)) + const Offset(8, -22);
      final tp = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(color: guideColor, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p);
      tp.dispose();
    }

    final selected = selectedId == null
        ? null
        : document.layerById(selectedId!);
    if (selected != null) {
      final m = selected.transform.toWorld();
      final s = selected.transform.size;
      final pts = [
        _toView(m.apply(const Vec2(0, 0))),
        _toView(m.apply(Vec2(s.x, 0))),
        _toView(m.apply(Vec2(s.x, s.y))),
        _toView(m.apply(Vec2(0, s.y))),
      ];
      canvas.drawPath(
        Path()..addPolygon(pts, true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = accentColor,
      );
      for (final p in pts) {
        canvas.drawRect(
          Rect.fromCenter(center: p, width: 9, height: 9),
          Paint()..color = accentColor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(DocumentPainter old) =>
      !identical(old.document, document) ||
      old.viewport != viewport ||
      !identical(old.images, images) ||
      old.selectedId != selectedId ||
      old.workspaceColor != workspaceColor;
}
