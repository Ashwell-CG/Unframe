import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

import 'document_painter.dart';

/// Renders one slide to RGBA pixels with the same painter the editor uses.
/// Each slide is the world translated by -slideIndex, so a layer crossing a
/// seam is cut identically in both neighbours and the pieces line up.
class FlutterSlideRenderer implements SlideRenderer {
  FlutterSlideRenderer({required this.images});

  /// Looked up per render so photos decoded after construction are included.
  final Map<String, ui.Image> Function() images;

  @override
  Future<RasterImage> render(UnframeDocument doc, SlidePlan slide) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(slide.scale)
      ..translate(-slide.worldRect.left, -slide.worldRect.top)
      ..clipRect(
        Rect.fromLTRB(
          slide.worldRect.left,
          slide.worldRect.top,
          slide.worldRect.right,
          slide.worldRect.bottom,
        ),
      );
    paintDocument(
      canvas,
      doc,
      images(),
      only: slide.layerIds.toSet(),
      quality: FilterQuality.high,
    );
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(slide.widthPx, slide.heightPx);
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) throw StateError('Renderer returned no pixel data');
      return RasterImage(
        width: slide.widthPx,
        height: slide.heightPx,
        rgba: data.buffer.asUint8List(),
      );
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }
}

/// PNG via dart:ui works on every target. JPEG has no dart:ui encoder; it
/// arrives with the Phase 2 encoder (see docs/adr/0005).
class FlutterImageEncoder implements ImageEncoder {
  const FlutterImageEncoder();

  @override
  Future<Uint8List> encode(
    RasterImage image,
    ExportFormat format, {
    int quality = 92,
  }) async {
    if (format != ExportFormat.png) {
      throw UnsupportedError(
        '${format.name} export is not available yet; use PNG.',
      );
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      image.rgba,
      image.width,
      image.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final decoded = await done.future;
    try {
      final data = await decoded.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNG encoder returned no data');
      return data.buffer.asUint8List();
    } finally {
      decoded.dispose();
    }
  }
}

/// A decoded photo plus its original pixel size.
class DecodedPhoto {
  const DecodedPhoto(this.image, this.originalWidth, this.originalHeight);
  final ui.Image image;
  final int originalWidth;
  final int originalHeight;
}

/// Decodes [bytes] with the longest side capped at [maxSide] pixels.
///
/// Native decodes straight to the capped size, which keeps memory bounded for
/// big photos. The web engine does not implement `ImageDescriptor.width`, so
/// there the photo is decoded once and then downscaled on a canvas (a larger
/// peak for huge originals; header-based sizing is a later optimisation).
/// [viaCodec] forces the web path so tests can exercise it on the VM.
Future<DecodedPhoto> decodePhoto(
  Uint8List bytes, {
  int maxSide = 2048,
  bool? viaCodec,
}) async {
  if (viaCodec ?? kIsWeb) return _decodeViaCodec(bytes, maxSide);
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final w = descriptor.width, h = descriptor.height;
      final longest = w > h ? w : h;
      final k = longest > maxSide ? maxSide / longest : 1.0;
      final codec = await descriptor.instantiateCodec(
        targetWidth: (w * k).round().clamp(1, maxSide),
        targetHeight: (h * k).round().clamp(1, maxSide),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return DecodedPhoto(frame.image, w, h);
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<DecodedPhoto> _decodeViaCodec(Uint8List bytes, int maxSide) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final full = (await codec.getNextFrame()).image;
    final w = full.width, h = full.height;
    final longest = w > h ? w : h;
    if (longest <= maxSide) return DecodedPhoto(full, w, h);
    final k = maxSide / longest;
    final tw = (w * k).round().clamp(1, maxSide);
    final th = (h * k).round().clamp(1, maxSide);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      full,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    try {
      return DecodedPhoto(await picture.toImage(tw, th), w, h);
    } finally {
      picture.dispose();
      full.dispose();
    }
  } finally {
    codec.dispose();
  }
}
