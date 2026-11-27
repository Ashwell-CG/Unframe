import 'package:unframe_core/unframe_core.dart';

// Original starter templates authored for Unframe. They exist to exercise the
// template schema (placeholders, seam-crossing layers, text), not as final art.

ImageLayer _slot(String id, double cx, double cy, double w, double h) =>
    ImageLayer(
      id: id,
      name: 'Photo',
      transform: LayerTransform(center: Vec2(cx, cy), size: Vec2(w, h)),
    );

UnframeDocument _doc(
  String id,
  String title,
  int slides,
  int background,
  List<Layer> layers,
) => UnframeDocument(
  id: id,
  title: title,
  canvas: CanvasSpec(slideCount: slides, aspect: AspectRatioSpec.portrait4x5),
  modifiedAt: DateTime.utc(2026),
  background: SolidBackground(background),
  layers: layers,
);

final List<Template> builtInTemplates = [
  Template(
    id: 'panorama-strip',
    name: 'Panorama strip',
    tags: const ['panorama', '3 slides'],
    document: _doc('tpl-panorama', 'Panorama strip', 3, 0xFFF3EEE4, [
      _slot('p1', 1.5, 0.625, 2.8, 1.05),
    ]),
  ),
  Template(
    id: 'grid-trio',
    name: 'Grid trio',
    tags: const ['grid', '3 slides'],
    document: _doc('tpl-trio', 'Grid trio', 3, 0xFFFFFFFF, [
      _slot('t1', 0.5, 0.625, 0.84, 1.05),
      _slot('t2', 1.5, 0.625, 0.84, 1.05),
      _slot('t3', 2.5, 0.625, 0.84, 1.05),
    ]),
  ),
  Template(
    id: 'seam-story',
    name: 'Seam story',
    tags: const ['story', '2 slides'],
    document: _doc('tpl-seam', 'Seam story', 2, 0xFF1F1F23, [
      _slot('s1', 1.0, 0.6, 1.5, 1.0),
      const TextLayer(
        id: 's2',
        name: 'Title',
        transform: LayerTransform(
          center: Vec2(0.5, 1.12),
          size: Vec2(0.8, 0.2),
        ),
        runs: [
          TextRun('Swipe', fontSize: 0.09, colorArgb: 0xFFFFFFFF, bold: true),
        ],
      ),
    ]),
  ),
];
