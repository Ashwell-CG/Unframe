import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unframe/engine/flutter_slide_renderer.dart';
import 'package:unframe_core/unframe_core.dart';

Future<Uint8List> _png(int w, int h) => const FlutterImageEncoder().encode(
  RasterImage(
    width: w,
    height: h,
    rgba: Uint8List.fromList([
      for (var i = 0; i < w * h; i++) ...[10, 120, 200, 255],
    ]),
  ),
  ExportFormat.png,
);

void main() {
  // The web engine has no ImageDescriptor.width, so web uses the codec path.
  // Both paths must give the same result; run each on the VM.
  for (final viaCodec in [false, true]) {
    final label = viaCodec ? 'codec (web) path' : 'descriptor (native) path';

    test(
      '$label caps the longest side and reports the original size',
      () async {
        final photo = await decodePhoto(
          await _png(300, 200),
          maxSide: 100,
          viaCodec: viaCodec,
        );
        expect(photo.originalWidth, 300);
        expect(photo.originalHeight, 200);
        expect(photo.image.width, 100);
        expect(photo.image.height, 67);
        photo.image.dispose();
      },
    );

    test('$label leaves small photos at full size', () async {
      final photo = await decodePhoto(
        await _png(40, 30),
        maxSide: 100,
        viaCodec: viaCodec,
      );
      expect(photo.image.width, 40);
      expect(photo.image.height, 30);
      photo.image.dispose();
    });

    test('$label rejects bytes that are not an image', () async {
      await expectLater(
        decodePhoto(Uint8List.fromList([1, 2, 3]), viaCodec: viaCodec),
        throwsA(anything),
      );
    });
  }
}
