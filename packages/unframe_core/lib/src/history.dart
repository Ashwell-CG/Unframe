import 'canvas.dart';
import 'document.dart';

/// An undoable edit. Commands are small inverse-pair patches, not snapshots.
abstract class Command {
  const Command();

  String get label;

  UnframeDocument apply(UnframeDocument doc);
  UnframeDocument revert(UnframeDocument doc);

  /// Commands with equal non-null keys may be merged while the user is still
  /// in one continuous gesture (drag, slider). See [History.sealCoalescing].
  String? get coalesceKey => null;

  /// Returns a single command equal to this followed by [next], or null.
  Command? mergeWith(Command next) => null;
}

class AddSlideCommand extends Command {
  const AddSlideCommand();

  @override
  String get label => 'Add slide';

  @override
  UnframeDocument apply(UnframeDocument doc) => doc.copyWith(
    canvas: doc.canvas.copyWith(slideCount: doc.canvas.slideCount + 1),
  );

  @override
  UnframeDocument revert(UnframeDocument doc) => doc.copyWith(
    canvas: doc.canvas.copyWith(slideCount: doc.canvas.slideCount - 1),
  );
}

class AddLayerCommand extends Command {
  const AddLayerCommand(this.layer);
  final Layer layer;

  @override
  String get label => 'Add ${layer.type}';

  @override
  UnframeDocument apply(UnframeDocument doc) =>
      doc.copyWith(layers: [...doc.layers, layer]);

  @override
  UnframeDocument revert(UnframeDocument doc) => doc.copyWith(
    layers: [
      for (final l in doc.layers)
        if (l.id != layer.id) l,
    ],
  );
}

class RemoveLayerCommand extends Command {
  const RemoveLayerCommand(this.layer, this.index);

  /// Captures the layer and its z-index so undo restores the exact position.
  factory RemoveLayerCommand.of(UnframeDocument doc, String layerId) {
    final i = doc.layers.indexWhere((l) => l.id == layerId);
    if (i < 0) throw ArgumentError('No layer $layerId');
    return RemoveLayerCommand(doc.layers[i], i);
  }

  final Layer layer;
  final int index;

  @override
  String get label => 'Delete ${layer.type}';

  @override
  UnframeDocument apply(UnframeDocument doc) => doc.copyWith(
    layers: [
      for (final l in doc.layers)
        if (l.id != layer.id) l,
    ],
  );

  @override
  UnframeDocument revert(UnframeDocument doc) {
    final list = [...doc.layers]
      ..insert(index.clamp(0, doc.layers.length), layer);
    return doc.copyWith(layers: list);
  }
}

/// Replaces a layer. Pass a [gestureKey] (e.g. 'move') for drags so repeated
/// updates collapse into one undo step.
class UpdateLayerCommand extends Command {
  const UpdateLayerCommand(this.before, this.after, {this.gestureKey});
  final Layer before;
  final Layer after;
  final String? gestureKey;

  @override
  String get label => 'Edit ${after.type}';

  @override
  String? get coalesceKey =>
      gestureKey == null ? null : '$gestureKey:${after.id}';

  @override
  Command? mergeWith(Command next) {
    if (next is UpdateLayerCommand && next.coalesceKey == coalesceKey) {
      return UpdateLayerCommand(before, next.after, gestureKey: gestureKey);
    }
    return null;
  }

  @override
  UnframeDocument apply(UnframeDocument doc) => doc.withLayer(after);

  @override
  UnframeDocument revert(UnframeDocument doc) => doc.withLayer(before);
}

class SetBackgroundCommand extends Command {
  const SetBackgroundCommand(this.before, this.after);
  final Background before;
  final Background after;

  @override
  String get label => 'Change background';

  @override
  UnframeDocument apply(UnframeDocument doc) => doc.copyWith(background: after);

  @override
  UnframeDocument revert(UnframeDocument doc) =>
      doc.copyWith(background: before);
}

/// Linear undo/redo stack with optional gesture coalescing.
class History {
  History({this.limit = 200});

  final int limit;
  final List<Command> _undo = [];
  final List<Command> _redo = [];
  bool _mergeable = false;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Ends the current gesture: the next command starts a new undo step.
  void sealCoalescing() => _mergeable = false;

  UnframeDocument execute(Command c, UnframeDocument doc) {
    final next = c.apply(doc);
    if (_mergeable && _undo.isNotEmpty && c.coalesceKey != null) {
      final merged = _undo.last.coalesceKey == c.coalesceKey
          ? _undo.last.mergeWith(c)
          : null;
      if (merged != null) {
        _undo[_undo.length - 1] = merged;
        _redo.clear();
        return next;
      }
    }
    _undo.add(c);
    _redo.clear();
    if (_undo.length > limit) _undo.removeAt(0);
    _mergeable = c.coalesceKey != null;
    return next;
  }

  UnframeDocument undo(UnframeDocument doc) {
    if (!canUndo) return doc;
    final c = _undo.removeLast();
    _redo.add(c);
    _mergeable = false;
    return c.revert(doc);
  }

  UnframeDocument redo(UnframeDocument doc) {
    if (!canRedo) return doc;
    final c = _redo.removeLast();
    _undo.add(c);
    _mergeable = false;
    return c.apply(doc);
  }
}

/// A document plus its history. The Flutter layer wraps this in Riverpod.
class EditorSession {
  EditorSession(this.document, {History? history})
    : history = history ?? History();

  UnframeDocument document;
  final History history;

  bool get canUndo => history.canUndo;
  bool get canRedo => history.canRedo;

  void execute(Command c) {
    if (c is AddSlideCommand && document.canvas.slideCount >= maxSlides) return;
    document = history.execute(c, document);
  }

  void undo() => document = history.undo(document);
  void redo() => document = history.redo(document);
}
