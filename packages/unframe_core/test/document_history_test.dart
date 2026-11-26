import 'dart:convert';

import 'package:test/test.dart';
import 'package:unframe_core/unframe_core.dart';

const _t = LayerTransform(center: Vec2(0.5, 0.6), size: Vec2(0.4, 0.3));

UnframeDocument _doc() =>
    UnframeDocument.blank(id: 'd', slideCount: 2, now: DateTime.utc(2026));

void main() {
  group('UnframeDocument JSON', () {
    test('round-trips every layer type', () {
      final doc = _doc().copyWith(
        layers: [
          const ImageLayer(
            id: 'i',
            transform: _t,
            assetId: 'a1',
            edits: [
              EditOp('exposure', {'value': 0.2}),
            ],
          ),
          const TextLayer(
            id: 't',
            transform: _t,
            runs: [TextRun('Hello', bold: true)],
          ),
          const ShapeLayer(id: 's', transform: _t, kind: ShapeKind.ellipse),
        ],
        assets: {
          'a1': const AssetRef(
            id: 'a1',
            mimeType: 'image/jpeg',
            width: 4000,
            height: 3000,
          ),
        },
      );
      final json = jsonDecode(jsonEncode(doc.toJson())) as Map<String, Object?>;
      final back = UnframeDocument.fromJson(json);
      expect(jsonEncode(back.toJson()), jsonEncode(doc.toJson()));
      expect(back.layers.map((l) => l.type), ['image', 'text', 'shape']);
    });

    test('rejects a schema newer than supported', () {
      final json = _doc().toJson()
        ..['schemaVersion'] = documentSchemaVersion + 1;
      expect(() => UnframeDocument.fromJson(json), throwsFormatException);
    });

    test('rejects an unknown layer type', () {
      expect(() => Layer.fromJson({'type': 'hologram'}), throwsFormatException);
    });
  });

  group('hitTest', () {
    test('picks the topmost layer and respects rotation', () {
      const low = ShapeLayer(id: 'low', transform: _t);
      final rotated = ShapeLayer(
        id: 'top',
        transform: const LayerTransform(
          center: Vec2(0.5, 0.6),
          size: Vec2(0.4, 0.05),
          rotation: 1.5707963267948966,
        ),
      );
      final doc = _doc().copyWith(layers: [low, rotated]);
      expect(
        doc.hitTest(const Vec2(0.5, 0.7))!.id,
        'top',
      ); // inside rotated bar
      expect(doc.hitTest(const Vec2(0.65, 0.6))!.id, 'low'); // outside thin bar
      expect(doc.hitTest(const Vec2(1.9, 1.2)), isNull);
    });
  });

  group('Template', () {
    test('placeholders are image layers without an asset', () {
      final tpl = Template(
        id: 'tpl',
        name: 'Duo',
        document: _doc().copyWith(
          layers: [
            const ImageLayer(id: 'p1', transform: _t),
            const ImageLayer(id: 'filled', transform: _t, assetId: 'x'),
          ],
        ),
      );
      expect(tpl.placeholderLayerIds, ['p1']);
      final doc = tpl.instantiate('new-id');
      expect(doc.id, 'new-id');
      expect(doc.title, 'Duo');
    });
  });

  group('History', () {
    const layerA = ShapeLayer(id: 'a', transform: _t);
    const layerB = ShapeLayer(id: 'b', transform: _t);

    test('undo and redo restore documents', () {
      final s = EditorSession(_doc())
        ..execute(const AddLayerCommand(layerA))
        ..execute(const AddLayerCommand(layerB));
      expect(s.document.layers.map((l) => l.id), ['a', 'b']);
      s.undo();
      expect(s.document.layers.map((l) => l.id), ['a']);
      s.redo();
      expect(s.document.layers.map((l) => l.id), ['a', 'b']);
      expect(s.canRedo, isFalse);
    });

    test('a new command clears redo', () {
      final s = EditorSession(_doc())
        ..execute(const AddLayerCommand(layerA))
        ..undo()
        ..execute(const AddLayerCommand(layerB));
      expect(s.canRedo, isFalse);
    });

    test('delete undo restores the original z-index', () {
      final base = _doc().copyWith(layers: [layerA, layerB]);
      final s = EditorSession(base)..execute(RemoveLayerCommand.of(base, 'a'));
      expect(s.document.layers.map((l) => l.id), ['b']);
      s.undo();
      expect(s.document.layers.map((l) => l.id), ['a', 'b']);
    });

    test('drag updates coalesce until the gesture is sealed', () {
      final base = _doc().copyWith(layers: [layerA]);
      final s = EditorSession(base);
      var cur = layerA;
      for (var x = 1; x <= 5; x++) {
        final next = cur.copyWith(
          transform: cur.transform.copyWith(center: Vec2(x / 10, 0.6)),
        );
        s.execute(UpdateLayerCommand(cur, next, gestureKey: 'move'));
        cur = next;
      }
      expect(s.document.layerById('a')!.transform.center.x, 0.5);
      s.undo(); // one step undoes the whole drag
      expect(s.document.layerById('a')!.transform.center.x, 0.5);
      expect(s.canUndo, isFalse);
    });

    test('sealing starts a new undo step', () {
      final base = _doc().copyWith(layers: [layerA]);
      final s = EditorSession(base);
      final moved = layerA.copyWith(
        transform: layerA.transform.copyWith(center: const Vec2(0.7, 0.6)),
      );
      final moved2 = moved.copyWith(
        transform: moved.transform.copyWith(center: const Vec2(0.9, 0.6)),
      );
      s.execute(UpdateLayerCommand(layerA, moved, gestureKey: 'move'));
      s.history.sealCoalescing();
      s.execute(UpdateLayerCommand(moved, moved2, gestureKey: 'move'));
      s.undo();
      expect(s.document.layerById('a')!.transform.center.x, 0.7);
      s.undo();
      expect(s.document.layerById('a')!.transform.center.x, 0.5);
    });

    test('slide count is capped', () {
      var s = EditorSession(
        UnframeDocument.blank(id: 'x', slideCount: maxSlides),
      );
      s.execute(const AddSlideCommand());
      expect(s.document.canvas.slideCount, maxSlides);
      expect(s.canUndo, isFalse);
      s = EditorSession(_doc())..execute(const AddSlideCommand());
      expect(s.document.canvas.slideCount, 3);
    });
  });
}
