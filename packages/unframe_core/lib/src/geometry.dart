import 'dart:math' as math;

/// 2D vector / point. World units are "slide widths" (see canvas.dart).
class Vec2 {
  const Vec2(this.x, this.y);

  factory Vec2.fromJson(Map<String, Object?> j) =>
      Vec2((j['x']! as num).toDouble(), (j['y']! as num).toDouble());

  static const zero = Vec2(0, 0);

  final double x;
  final double y;

  Vec2 operator +(Vec2 o) => Vec2(x + o.x, y + o.y);
  Vec2 operator -(Vec2 o) => Vec2(x - o.x, y - o.y);
  Vec2 operator *(double s) => Vec2(x * s, y * s);
  Vec2 operator /(double s) => Vec2(x / s, y / s);

  double get length => math.sqrt(x * x + y * y);
  double distanceTo(Vec2 o) => (this - o).length;

  Map<String, Object?> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) =>
      other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec2($x, $y)';
}

/// Axis-aligned rectangle with half-open containment [left,right) x [top,bottom).
class Rect2 {
  const Rect2(this.left, this.top, this.right, this.bottom);
  const Rect2.fromLTWH(double l, double t, double w, double h)
    : this(l, t, l + w, t + h);

  /// Smallest rectangle containing all [points]. [points] must not be empty.
  factory Rect2.bounding(Iterable<Vec2> points) {
    var l = double.infinity, t = double.infinity;
    var r = double.negativeInfinity, b = double.negativeInfinity;
    for (final p in points) {
      l = math.min(l, p.x);
      t = math.min(t, p.y);
      r = math.max(r, p.x);
      b = math.max(b, p.y);
    }
    return Rect2(l, t, r, b);
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  Vec2 get center => Vec2((left + right) / 2, (top + bottom) / 2);

  /// True when the interiors overlap. Touching edges do not intersect, so an
  /// item that ends exactly on a seam belongs only to the slide it fills.
  bool intersects(Rect2 o) =>
      left < o.right && o.left < right && top < o.bottom && o.top < bottom;

  Rect2? intersect(Rect2 o) {
    if (!intersects(o)) return null;
    return Rect2(
      math.max(left, o.left),
      math.max(top, o.top),
      math.min(right, o.right),
      math.min(bottom, o.bottom),
    );
  }

  bool contains(Vec2 p) =>
      p.x >= left && p.x < right && p.y >= top && p.y < bottom;

  Rect2 translate(Vec2 d) =>
      Rect2(left + d.x, top + d.y, right + d.x, bottom + d.y);

  @override
  bool operator ==(Object other) =>
      other is Rect2 &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'Rect2($left, $top, $right, $bottom)';
}

/// 2D affine transform. x' = a*x + c*y + tx, y' = b*x + d*y + ty.
class Affine2 {
  const Affine2(this.a, this.b, this.c, this.d, this.tx, this.ty);

  factory Affine2.translation(double x, double y) => Affine2(1, 0, 0, 1, x, y);
  factory Affine2.scale(double sx, double sy) => Affine2(sx, 0, 0, sy, 0, 0);
  factory Affine2.rotation(double radians) {
    final c = math.cos(radians), s = math.sin(radians);
    return Affine2(c, s, -s, c, 0, 0);
  }

  static const identity = Affine2(1, 0, 0, 1, 0, 0);

  final double a, b, c, d, tx, ty;

  /// Returns this ∘ [o]: [o] is applied first, then this.
  Affine2 multiply(Affine2 o) => Affine2(
    a * o.a + c * o.b,
    b * o.a + d * o.b,
    a * o.c + c * o.d,
    b * o.c + d * o.d,
    a * o.tx + c * o.ty + tx,
    b * o.tx + d * o.ty + ty,
  );

  double get determinant => a * d - b * c;

  /// Inverse transform, or null when singular.
  Affine2? invert() {
    final det = determinant;
    if (det.abs() < 1e-12) return null;
    final ia = d / det, ib = -b / det, ic = -c / det, id = a / det;
    return Affine2(ia, ib, ic, id, -(ia * tx + ic * ty), -(ib * tx + id * ty));
  }

  Vec2 apply(Vec2 p) => Vec2(a * p.x + c * p.y + tx, b * p.x + d * p.y + ty);

  /// Bounding box of the transformed rectangle.
  Rect2 applyToRect(Rect2 r) => Rect2.bounding([
    apply(Vec2(r.left, r.top)),
    apply(Vec2(r.right, r.top)),
    apply(Vec2(r.right, r.bottom)),
    apply(Vec2(r.left, r.bottom)),
  ]);
}
