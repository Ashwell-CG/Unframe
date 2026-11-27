import 'canvas.dart';
import 'geometry.dart';

/// Version of the persisted JSON schema. Bump on breaking changes and add a
/// migration in [UnframeDocument.fromJson].
const int documentSchemaVersion = 1;

double _d(Object? v) => (v! as num).toDouble();
Map<String, Object?> _m(Object? v) => (v! as Map).cast<String, Object?>();

// ---------------------------------------------------------------- transform

/// Placement of a layer in world space (slide-width units).
/// [center] and [size] define an unrotated box, [rotation] is radians about
/// the center, flips mirror about the center before rotation.
class LayerTransform {
  const LayerTransform({
    required this.center,
    required this.size,
    this.rotation = 0,
    this.flipX = false,
    this.flipY = false,
  });

  factory LayerTransform.fromJson(Map<String, Object?> j) => LayerTransform(
    center: Vec2.fromJson(_m(j['center'])),
    size: Vec2.fromJson(_m(j['size'])),
    rotation: _d(j['rotation'] ?? 0),
    flipX: (j['flipX'] ?? false) as bool,
    flipY: (j['flipY'] ?? false) as bool,
  );

  final Vec2 center;
  final Vec2 size;
  final double rotation;
  final bool flipX;
  final bool flipY;

  /// Maps layer-local coordinates (0..size) to world coordinates.
  Affine2 toWorld() => Affine2.translation(center.x, center.y)
      .multiply(Affine2.rotation(rotation))
      .multiply(Affine2.scale(flipX ? -1 : 1, flipY ? -1 : 1))
      .multiply(Affine2.translation(-size.x / 2, -size.y / 2));

  Rect2 get worldBounds => toWorld().applyToRect(Rect2(0, 0, size.x, size.y));

  LayerTransform copyWith({
    Vec2? center,
    Vec2? size,
    double? rotation,
    bool? flipX,
    bool? flipY,
  }) => LayerTransform(
    center: center ?? this.center,
    size: size ?? this.size,
    rotation: rotation ?? this.rotation,
    flipX: flipX ?? this.flipX,
    flipY: flipY ?? this.flipY,
  );

  Map<String, Object?> toJson() => {
    'center': center.toJson(),
    'size': size.toJson(),
    'rotation': rotation,
    'flipX': flipX,
    'flipY': flipY,
  };

  @override
  bool operator ==(Object other) =>
      other is LayerTransform &&
      other.center == center &&
      other.size == size &&
      other.rotation == rotation &&
      other.flipX == flipX &&
      other.flipY == flipY;

  @override
  int get hashCode => Object.hash(center, size, rotation, flipX, flipY);
}

// ----------------------------------------------------------------- layers

enum ImageFit { cover, contain }

enum ShapeKind { rect, roundRect, ellipse }

enum TextAlignment { start, center, end }

/// One non-destructive photo edit step, e.g. {op: 'exposure', params: {value: .2}}.
/// Order in the list is the order of application.
class EditOp {
  const EditOp(this.op, [this.params = const {}]);

  factory EditOp.fromJson(Map<String, Object?> j) => EditOp(
    j['op']! as String,
    {for (final e in _m(j['params'] ?? const {}).entries) e.key: _d(e.value)},
  );

  final String op;
  final Map<String, double> params;

  Map<String, Object?> toJson() => {'op': op, 'params': params};
}

class TextRun {
  const TextRun(
    this.text, {
    this.fontFamily = 'sans',
    this.fontSize = 0.06,
    this.colorArgb = 0xFF111111,
    this.bold = false,
    this.italic = false,
  });

  factory TextRun.fromJson(Map<String, Object?> j) => TextRun(
    j['text']! as String,
    fontFamily: (j['fontFamily'] ?? 'sans') as String,
    fontSize: _d(j['fontSize'] ?? 0.06),
    colorArgb: (j['colorArgb'] ?? 0xFF111111) as int,
    bold: (j['bold'] ?? false) as bool,
    italic: (j['italic'] ?? false) as bool,
  );

  final String text;
  final String fontFamily;

  /// In slide widths (0.06 = 6% of a slide's width).
  final double fontSize;
  final int colorArgb;
  final bool bold;
  final bool italic;

  Map<String, Object?> toJson() => {
    'text': text,
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'colorArgb': colorArgb,
    'bold': bold,
    'italic': italic,
  };
}

/// Base of everything placed on the canvas. Layers are immutable; the list
/// order in [UnframeDocument.layers] is the z-order (first = bottom).
sealed class Layer {
  const Layer({
    required this.id,
    required this.transform,
    this.name = '',
    this.opacity = 1,
    this.visible = true,
    this.locked = false,
  });

  factory Layer.fromJson(Map<String, Object?> j) => switch (j['type']) {
    'image' => ImageLayer.fromJson(j),
    'text' => TextLayer.fromJson(j),
    'shape' => ShapeLayer.fromJson(j),
    final t => throw FormatException('Unknown layer type: $t'),
  };

  final String id;
  final String name;
  final LayerTransform transform;
  final double opacity;
  final bool visible;
  final bool locked;

  String get type;

  /// Copy with common fields replaced. Subclasses keep their own fields.
  Layer copyWith({
    String? name,
    LayerTransform? transform,
    double? opacity,
    bool? visible,
    bool? locked,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'name': name,
    'transform': transform.toJson(),
    'opacity': opacity,
    'visible': visible,
    'locked': locked,
  };
}

/// Photo layer. A null [assetId] is a template placeholder awaiting a photo.
final class ImageLayer extends Layer {
  const ImageLayer({
    required super.id,
    required super.transform,
    super.name,
    super.opacity,
    super.visible,
    super.locked,
    this.assetId,
    this.fit = ImageFit.cover,
    this.contentOffset = Vec2.zero,
    this.contentZoom = 1,
    this.edits = const [],
  });

  factory ImageLayer.fromJson(Map<String, Object?> j) => ImageLayer(
    id: j['id']! as String,
    name: (j['name'] ?? '') as String,
    transform: LayerTransform.fromJson(_m(j['transform'])),
    opacity: _d(j['opacity'] ?? 1),
    visible: (j['visible'] ?? true) as bool,
    locked: (j['locked'] ?? false) as bool,
    assetId: j['assetId'] as String?,
    fit: ImageFit.values.byName((j['fit'] ?? 'cover') as String),
    contentOffset: j['contentOffset'] == null
        ? Vec2.zero
        : Vec2.fromJson(_m(j['contentOffset'])),
    contentZoom: _d(j['contentZoom'] ?? 1),
    edits: [
      for (final e in (j['edits'] ?? const []) as List) EditOp.fromJson(_m(e)),
    ],
  );

  final String? assetId;
  final ImageFit fit;

  /// Pan/zoom of the photo inside its frame, in frame-relative units.
  final Vec2 contentOffset;
  final double contentZoom;
  final List<EditOp> edits;

  bool get isPlaceholder => assetId == null;

  @override
  String get type => 'image';

  @override
  ImageLayer copyWith({
    String? name,
    LayerTransform? transform,
    double? opacity,
    bool? visible,
    bool? locked,
    String? assetId,
    ImageFit? fit,
    Vec2? contentOffset,
    double? contentZoom,
    List<EditOp>? edits,
  }) => ImageLayer(
    id: id,
    name: name ?? this.name,
    transform: transform ?? this.transform,
    opacity: opacity ?? this.opacity,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    assetId: assetId ?? this.assetId,
    fit: fit ?? this.fit,
    contentOffset: contentOffset ?? this.contentOffset,
    contentZoom: contentZoom ?? this.contentZoom,
    edits: edits ?? this.edits,
  );

  @override
  Map<String, Object?> toJson() => {
    ...super.toJson(),
    'assetId': assetId,
    'fit': fit.name,
    'contentOffset': contentOffset.toJson(),
    'contentZoom': contentZoom,
    'edits': [for (final e in edits) e.toJson()],
  };
}

final class TextLayer extends Layer {
  const TextLayer({
    required super.id,
    required super.transform,
    required this.runs,
    super.name,
    super.opacity,
    super.visible,
    super.locked,
    this.align = TextAlignment.start,
    this.lineHeight = 1.2,
  });

  factory TextLayer.fromJson(Map<String, Object?> j) => TextLayer(
    id: j['id']! as String,
    name: (j['name'] ?? '') as String,
    transform: LayerTransform.fromJson(_m(j['transform'])),
    opacity: _d(j['opacity'] ?? 1),
    visible: (j['visible'] ?? true) as bool,
    locked: (j['locked'] ?? false) as bool,
    runs: [for (final r in j['runs']! as List) TextRun.fromJson(_m(r))],
    align: TextAlignment.values.byName((j['align'] ?? 'start') as String),
    lineHeight: _d(j['lineHeight'] ?? 1.2),
  );

  final List<TextRun> runs;
  final TextAlignment align;
  final double lineHeight;

  @override
  String get type => 'text';

  @override
  TextLayer copyWith({
    String? name,
    LayerTransform? transform,
    double? opacity,
    bool? visible,
    bool? locked,
    List<TextRun>? runs,
    TextAlignment? align,
    double? lineHeight,
  }) => TextLayer(
    id: id,
    name: name ?? this.name,
    transform: transform ?? this.transform,
    opacity: opacity ?? this.opacity,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    runs: runs ?? this.runs,
    align: align ?? this.align,
    lineHeight: lineHeight ?? this.lineHeight,
  );

  @override
  Map<String, Object?> toJson() => {
    ...super.toJson(),
    'runs': [for (final r in runs) r.toJson()],
    'align': align.name,
    'lineHeight': lineHeight,
  };
}

final class ShapeLayer extends Layer {
  const ShapeLayer({
    required super.id,
    required super.transform,
    super.name,
    super.opacity,
    super.visible,
    super.locked,
    this.kind = ShapeKind.rect,
    this.fillArgb = 0xFFCCCCCC,
    this.cornerRadius = 0,
    this.strokeWidth = 0,
    this.strokeArgb = 0xFF000000,
  });

  factory ShapeLayer.fromJson(Map<String, Object?> j) => ShapeLayer(
    id: j['id']! as String,
    name: (j['name'] ?? '') as String,
    transform: LayerTransform.fromJson(_m(j['transform'])),
    opacity: _d(j['opacity'] ?? 1),
    visible: (j['visible'] ?? true) as bool,
    locked: (j['locked'] ?? false) as bool,
    kind: ShapeKind.values.byName((j['kind'] ?? 'rect') as String),
    fillArgb: (j['fillArgb'] ?? 0xFFCCCCCC) as int,
    cornerRadius: _d(j['cornerRadius'] ?? 0),
    strokeWidth: _d(j['strokeWidth'] ?? 0),
    strokeArgb: (j['strokeArgb'] ?? 0xFF000000) as int,
  );

  final ShapeKind kind;
  final int fillArgb;
  final double cornerRadius;
  final double strokeWidth;
  final int strokeArgb;

  @override
  String get type => 'shape';

  @override
  ShapeLayer copyWith({
    String? name,
    LayerTransform? transform,
    double? opacity,
    bool? visible,
    bool? locked,
    ShapeKind? kind,
    int? fillArgb,
    double? cornerRadius,
    double? strokeWidth,
    int? strokeArgb,
  }) => ShapeLayer(
    id: id,
    name: name ?? this.name,
    transform: transform ?? this.transform,
    opacity: opacity ?? this.opacity,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    kind: kind ?? this.kind,
    fillArgb: fillArgb ?? this.fillArgb,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    strokeArgb: strokeArgb ?? this.strokeArgb,
  );

  @override
  Map<String, Object?> toJson() => {
    ...super.toJson(),
    'kind': kind.name,
    'fillArgb': fillArgb,
    'cornerRadius': cornerRadius,
    'strokeWidth': strokeWidth,
    'strokeArgb': strokeArgb,
  };
}

// --------------------------------------------------------------- document

/// Backdrop painted across the whole canvas in world space, so it continues
/// across slide seams.
sealed class Background {
  const Background();

  factory Background.fromJson(Map<String, Object?> j) => switch (j['type']) {
    'solid' => SolidBackground(j['argb']! as int),
    final t => throw FormatException('Unknown background type: $t'),
  };

  Map<String, Object?> toJson();
}

final class SolidBackground extends Background {
  const SolidBackground(this.argb);
  final int argb;

  @override
  Map<String, Object?> toJson() => {'type': 'solid', 'argb': argb};

  @override
  bool operator ==(Object other) =>
      other is SolidBackground && other.argb == argb;

  @override
  int get hashCode => argb.hashCode;
}

/// Reference to imported media. Bytes live in an AssetStore, never in the doc.
class AssetRef {
  const AssetRef({
    required this.id,
    required this.mimeType,
    required this.width,
    required this.height,
  });

  factory AssetRef.fromJson(Map<String, Object?> j) => AssetRef(
    id: j['id']! as String,
    mimeType: j['mimeType']! as String,
    width: j['width']! as int,
    height: j['height']! as int,
  );

  final String id;
  final String mimeType;
  final int width;
  final int height;

  Map<String, Object?> toJson() => {
    'id': id,
    'mimeType': mimeType,
    'width': width,
    'height': height,
  };
}

/// The persisted, resolution-independent project document.
class UnframeDocument {
  const UnframeDocument({
    required this.id,
    required this.title,
    required this.canvas,
    required this.modifiedAt,
    this.background = const SolidBackground(0xFFFFFFFF),
    this.layers = const [],
    this.assets = const {},
  });

  factory UnframeDocument.blank({
    required String id,
    String title = 'Untitled',
    int slideCount = 3,
    AspectRatioSpec aspect = AspectRatioSpec.portrait4x5,
    DateTime? now,
  }) => UnframeDocument(
    id: id,
    title: title,
    canvas: CanvasSpec(slideCount: slideCount, aspect: aspect),
    modifiedAt: now ?? DateTime.now().toUtc(),
  );

  factory UnframeDocument.fromJson(Map<String, Object?> j) {
    final version = (j['schemaVersion'] ?? 0) as int;
    if (version > documentSchemaVersion) {
      throw FormatException(
        'Document schema $version is newer than supported $documentSchemaVersion',
      );
    }
    // Migrations for older versions go here (none yet: v1 is the first).
    return UnframeDocument(
      id: j['id']! as String,
      title: (j['title'] ?? 'Untitled') as String,
      canvas: CanvasSpec.fromJson(_m(j['canvas'])),
      modifiedAt: DateTime.parse(j['modifiedAt']! as String),
      background: Background.fromJson(_m(j['background'])),
      layers: [for (final l in j['layers']! as List) Layer.fromJson(_m(l))],
      assets: {
        for (final e in _m(j['assets'] ?? const {}).entries)
          e.key: AssetRef.fromJson(_m(e.value)),
      },
    );
  }

  final String id;
  final String title;
  final CanvasSpec canvas;
  final DateTime modifiedAt;
  final Background background;

  /// Bottom to top.
  final List<Layer> layers;
  final Map<String, AssetRef> assets;

  Layer? layerById(String layerId) {
    for (final l in layers) {
      if (l.id == layerId) return l;
    }
    return null;
  }

  UnframeDocument copyWith({
    String? title,
    CanvasSpec? canvas,
    DateTime? modifiedAt,
    Background? background,
    List<Layer>? layers,
    Map<String, AssetRef>? assets,
  }) => UnframeDocument(
    id: id,
    title: title ?? this.title,
    canvas: canvas ?? this.canvas,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    background: background ?? this.background,
    layers: layers ?? this.layers,
    assets: assets ?? this.assets,
  );

  /// Topmost visible, unlocked layer under [world], tested against its
  /// rotated box (not just the bounding rectangle).
  Layer? hitTest(Vec2 world) {
    for (var i = layers.length - 1; i >= 0; i--) {
      final l = layers[i];
      if (!l.visible || l.locked) continue;
      final inv = l.transform.toWorld().invert();
      if (inv == null) continue;
      final p = inv.apply(world);
      final s = l.transform.size;
      if (p.x >= 0 && p.x <= s.x && p.y >= 0 && p.y <= s.y) return l;
    }
    return null;
  }

  /// Replaces the layer with the same id (no-op if absent).
  UnframeDocument withLayer(Layer layer) =>
      copyWith(layers: [for (final l in layers) l.id == layer.id ? layer : l]);

  Map<String, Object?> toJson() => {
    'schemaVersion': documentSchemaVersion,
    'id': id,
    'title': title,
    'canvas': canvas.toJson(),
    'modifiedAt': modifiedAt.toUtc().toIso8601String(),
    'background': background.toJson(),
    'layers': [for (final l in layers) l.toJson()],
    'assets': {for (final e in assets.entries) e.key: e.value.toJson()},
  };
}

// --------------------------------------------------------------- template

/// A template is a document whose image layers may be placeholders
/// (see [ImageLayer.isPlaceholder]) plus catalogue metadata.
class Template {
  const Template({
    required this.id,
    required this.name,
    required this.document,
    this.tags = const [],
  });

  factory Template.fromJson(Map<String, Object?> j) => Template(
    id: j['id']! as String,
    name: j['name']! as String,
    tags: [for (final t in (j['tags'] ?? const []) as List) t as String],
    document: UnframeDocument.fromJson(_m(j['document'])),
  );

  final String id;
  final String name;
  final List<String> tags;
  final UnframeDocument document;

  List<String> get placeholderLayerIds => [
    for (final l in document.layers)
      if (l is ImageLayer && l.isPlaceholder) l.id,
  ];

  /// New project document seeded from this template.
  UnframeDocument instantiate(String newDocumentId, {DateTime? now}) =>
      UnframeDocument(
        id: newDocumentId,
        title: name,
        canvas: document.canvas,
        modifiedAt: now ?? DateTime.now().toUtc(),
        background: document.background,
        layers: document.layers,
        assets: document.assets,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'tags': tags,
    'document': document.toJson(),
  };
}
