import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:unframe_core/unframe_core.dart';

void main() {
  group('Affine2', () {
    test('invert round-trips a point', () {
      final m = Affine2.translation(
        3,
        -2,
      ).multiply(Affine2.rotation(0.7)).multiply(Affine2.scale(2, 0.5));
      const p = Vec2(1.25, 4.5);
      final back = m.invert()!.apply(m.apply(p));
      expect(back.x, closeTo(p.x, 1e-9));
      expect(back.y, closeTo(p.y, 1e-9));
    });

    test('singular matrix has no inverse', () {
      expect(Affine2.scale(0, 1).invert(), isNull);
    });

    test('multiply applies the right operand first', () {
      final m = Affine2.translation(10, 0).multiply(Affine2.scale(2, 2));
      expect(m.apply(const Vec2(1, 1)), const Vec2(12, 2));
    });
  });

  group('Rect2', () {
    test('touching edges do not intersect', () {
      expect(
        const Rect2(0, 0, 1, 1).intersects(const Rect2(1, 0, 2, 1)),
        isFalse,
      );
    });

    test('intersect returns the overlap', () {
      expect(
        const Rect2(0, 0, 2, 2).intersect(const Rect2(1, 1, 3, 3)),
        const Rect2(1, 1, 2, 2),
      );
    });
  });

  group('LayerTransform', () {
    test('unrotated bounds are centre +- size/2', () {
      const t = LayerTransform(center: Vec2(1, 0.5), size: Vec2(0.4, 0.2));
      final b = t.worldBounds;
      expect(b.left, closeTo(0.8, 1e-9));
      expect(b.right, closeTo(1.2, 1e-9));
      expect(b.top, closeTo(0.4, 1e-9));
      expect(b.bottom, closeTo(0.6, 1e-9));
    });

    test('90 degree rotation swaps width and height of the bounds', () {
      const t = LayerTransform(
        center: Vec2(1, 1),
        size: Vec2(0.4, 0.2),
        rotation: math.pi / 2,
      );
      expect(t.worldBounds.width, closeTo(0.2, 1e-9));
      expect(t.worldBounds.height, closeTo(0.4, 1e-9));
    });
  });
}
